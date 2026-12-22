#!/usr/bin/env python3
"""Pack and restore Psalm's custom encrypted schema.buf container.

The format is intentionally independent from ZIP/7z:
PSALMBUF\x01 | uint32(header length) | JSON header | AES-256-GCM ciphertext
The plaintext payload is a length-prefixed file table compressed with zlib,
then authenticated and encrypted with AES-256-GCM.
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import json
import os
import struct
import sys
import zlib
from datetime import datetime, timezone
from pathlib import Path, PurePosixPath

from cryptography.hazmat.primitives.ciphers.aead import AESGCM

MAGIC = b"PSALMBUF\x01"
HEADER = struct.Struct("<I")
ENTRY = struct.Struct("<IQ32s")
KEY_BYTES = 32
NONCE_BYTES = 12


def load_key(path: Path) -> bytes:
    raw = path.read_text(encoding="ascii").strip()
    try:
        key = base64.b64decode(raw, validate=True)
    except Exception as exc:
        raise SystemExit(f"invalid key file: {path}: {exc}")
    if len(key) != KEY_BYTES:
        raise SystemExit(f"key must decode to {KEY_BYTES} bytes")
    return key


def files_under(root: Path):
    for path in sorted(root.rglob("*")):
        if path.is_file():
            relative = path.relative_to(root).as_posix()
            if relative.startswith(".") or ".." in PurePosixPath(relative).parts:
                raise SystemExit(f"unsafe schema path: {relative}")
            yield relative, path.read_bytes()


def build_payload(entries):
    payload = bytearray()
    for relative, data in entries:
        encoded = relative.encode("utf-8")
        if len(encoded) > 0xFFFFFFFF:
            raise SystemExit(f"path is too long: {relative}")
        payload += ENTRY.pack(len(encoded), len(data), hashlib.sha256(data).digest())
        payload += encoded
        payload += data
    return bytes(payload)


def pack(root: Path, output: Path, key_path: Path):
    if not root.is_dir():
        raise SystemExit(f"schema directory does not exist: {root}")
    if key_path.exists():
        key = load_key(key_path)
    else:
        key = os.urandom(KEY_BYTES)
        key_path.write_text(base64.b64encode(key).decode("ascii") + "\n", encoding="ascii")
        try:
            os.chmod(key_path, 0o600)
        except OSError:
            pass

    entries = list(files_under(root))
    plain = build_payload(entries)
    compressed = zlib.compress(plain, level=9)
    nonce = os.urandom(NONCE_BYTES)
    metadata = {
        "format": "psalm-schema-buffer",
        "version": 1,
        "root": "gamemode/schema",
        "created_utc": datetime.now(timezone.utc).isoformat(),
        "files": len(entries),
        "plain_bytes": len(plain),
        "compressed_bytes": len(compressed),
        "cipher": "AES-256-GCM",
        "compression": "zlib",
        "nonce": base64.b64encode(nonce).decode("ascii"),
    }
    header = json.dumps(metadata, ensure_ascii=True, separators=(",", ":")).encode("utf-8")
    aad = MAGIC + HEADER.pack(len(header)) + header
    encrypted = AESGCM(key).encrypt(nonce, compressed, aad)
    output.write_bytes(aad + encrypted)
    print(json.dumps({"output": str(output), "key": str(key_path), "files": len(entries), "plain_bytes": len(plain), "compressed_bytes": len(compressed), "container_bytes": output.stat().st_size}, indent=2))


def unpack(source: Path, destination: Path, key_path: Path):
    data = source.read_bytes()
    if not data.startswith(MAGIC):
        raise SystemExit("not a PSALMBUF container")
    offset = len(MAGIC)
    if len(data) < offset + HEADER.size:
        raise SystemExit("truncated container header")
    header_len = HEADER.unpack_from(data, offset)[0]
    offset += HEADER.size
    header_end = offset + header_len
    if header_end > len(data):
        raise SystemExit("truncated container metadata")
    header_bytes = data[offset:header_end]
    metadata = json.loads(header_bytes.decode("utf-8"))
    nonce = base64.b64decode(metadata["nonce"], validate=True)
    compressed = AESGCM(load_key(key_path)).decrypt(nonce, data[header_end:], MAGIC + HEADER.pack(header_len) + header_bytes)
    plain = zlib.decompress(compressed)
    cursor = 0
    restored = 0
    destination.mkdir(parents=True, exist_ok=True)
    while cursor < len(plain):
        if cursor + ENTRY.size > len(plain):
            raise SystemExit("truncated entry header")
        path_len, data_len, digest = ENTRY.unpack_from(plain, cursor)
        cursor += ENTRY.size
        path_end = cursor + path_len
        data_end = path_end + data_len
        if data_end > len(plain):
            raise SystemExit("truncated entry data")
        relative = plain[cursor:path_end].decode("utf-8")
        safe = PurePosixPath(relative)
        if safe.is_absolute() or ".." in safe.parts:
            raise SystemExit(f"unsafe restore path: {relative}")
        content = plain[path_end:data_end]
        if hashlib.sha256(content).digest() != digest:
            raise SystemExit(f"checksum mismatch: {relative}")
        target = destination.joinpath(*safe.parts)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(content)
        restored += 1
        cursor = data_end
    if restored != metadata["files"]:
        raise SystemExit("file count mismatch")
    print(json.dumps({"destination": str(destination), "files": restored}, indent=2))


def main():
    parser = argparse.ArgumentParser(description="Psalm custom encrypted schema.buf packer")
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("pack")
    p.add_argument("root", type=Path)
    p.add_argument("output", type=Path)
    p.add_argument("key", type=Path)
    u = sub.add_parser("unpack")
    u.add_argument("source", type=Path)
    u.add_argument("destination", type=Path)
    u.add_argument("key", type=Path)
    args = parser.parse_args()
    if args.command == "pack": pack(args.root, args.output, args.key)
    else: unpack(args.source, args.destination, args.key)


if __name__ == "__main__":
    main()
