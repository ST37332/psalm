"""Offline layout/path/syntax audit. GLua translation is for parsing only."""
from __future__ import annotations

import argparse
from pathlib import Path
import re
import subprocess
import tempfile


def translate(source: str) -> str:
    out: list[str] = []
    i = 0
    while i < len(source):
        pair = source[i:i + 2]
        start = i + 2 if pair == '--' else i
        block = re.match(r'\[(=*)\[', source[start:])
        if block:
            closing = ']' + block[1] + ']'
            finish = source.find(closing, start + len(block[0]))
            if finish < 0:
                raise AssertionError('Unterminated Lua long string/comment')
            finish += len(closing)
            out.append(source[i:finish]); i = finish
        elif pair in ('--', '//'):
            finish = source.find('\n', i)
            if finish < 0:
                finish = len(source)
            out.append('--' + source[i + 2:finish]); i = finish
        elif pair == '/*':
            finish = source.find('*/', i + 2)
            if finish < 0:
                raise AssertionError('Unterminated GLua comment')
            out.append('\n' * source[i:finish + 2].count('\n')); i = finish + 2
        elif source[i] in ('"', "'"):
            quote, finish = source[i], i + 1
            while finish < len(source):
                if source[finish] == '\\':
                    finish += 2
                elif source[finish] == quote:
                    finish += 1; break
                else:
                    finish += 1
            out.append(source[i:finish]); i = finish
        elif pair in ('!=', '&&', '||'):
            out.append({'!=': '~=', '&&': ' and ', '||': ' or '}[pair]); i += 2
        elif source[i] == '!':
            out.append(' not '); i += 1
        elif source[i].isascii() and (source[i].isalpha() or source[i] == '_'):
            word = re.match(r'[A-Za-z_][A-Za-z_0-9]*', source[i:])[0]
            out.append('break' if word == 'continue' else word); i += len(word)
        else:
            out.append(source[i]); i += 1
    return ''.join(out)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('repository', type=Path)
    parser.add_argument('--lua', default='lua')
    args = parser.parse_args()
    root = args.repository.resolve()
    gm = root / 'gamemode'
    assert (gm / 'framework/bootstrap/sh_manifest.lua').is_file()
    assert (gm / 'schema/config/sh_config.lua').is_file()
    for stale in ('tests', 'gamemode/psalm', 'gamemode/addons'):
        assert not (root / stale).exists(), f'Legacy tree still exists: {stale}'
    paths = sorted(gm.rglob('*.lua'))
    assert paths, 'No Lua files found'
    for path in paths:
        if path.name.endswith('.spec.lua'):
            continue
        source = path.read_text(encoding='utf-8-sig')
        for match in re.finditer(r'(?:include|Include|AddCSLuaFile)\(\s*[\'"]([^\'"\n]+)[\'"]', source):
            target = match[1]
            if target.startswith(('framework/', 'schema/')) or target in ('shared.lua', 'cl_init.lua'):
                assert (gm / target).is_file(), f'{path}: missing include {target}'
            assert not target.startswith(('psalm/', 'engine/', 'addons/')), f'{path}: stale runtime include {target}'
    print(f'PASS structure and literal runtime paths: {len(paths)} Lua files, no legacy trees')

    with tempfile.TemporaryDirectory(prefix='psalm-lua-syntax-') as directory:
        temp = Path(directory)
        for index, path in enumerate(paths):
            (temp / f'{index}.lua').write_text(translate(path.read_text(encoding='utf-8-sig')), encoding='utf-8')
        harness = temp / 'compile.lua'
        harness.write_text(
            "local directory, count = arg[1], tonumber(arg[2])\n"
            "for i = 0, count - 1 do\n"
            " local chunk, err = loadfile(directory .. '/' .. i .. '.lua')\n"
            " if not chunk then io.stderr:write(i .. ': ' .. tostring(err) .. '\\n'); os.exit(1) end\n"
            "end\n", encoding='utf-8')
        result = subprocess.run([args.lua, str(harness), str(temp), str(len(paths))], capture_output=True, text=True)
        if result.returncode:
            print(result.stderr)
            match = re.search(r'^(\d+):', result.stderr)
            if match:
                print('Source:', paths[int(match[1])])
            raise SystemExit(result.returncode)
    print(f'PASS syntax of all {len(paths)} Lua files (GLua translated; continue -> break for parsing ONLY)')


if __name__ == '__main__':
    main()