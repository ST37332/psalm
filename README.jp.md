[中文](./README.cn.md) | [English](./README.md) | **日本語** | [한국어](./README.kr.md) | [Русский](./README.ru.md)

# Psalm

Garry's Mod 用の Lua ゲームモードフレームワーク。ベースモードは `sandbox`。

## インストール

1. リポジトリを `garrysmod/gamemodes/psalm/` にクローンします。
2. `gamemode/schema/config/` を設定します。`sv_db.lua` に MySQL のサンプルがあります。認証情報を入力してアダプタを選択するか、`sqlite` を選んでください。実際のパスワードはコミットしないでください。
3. サーバーを起動します: `+gamemode psalm +map gm_construct`。

> 新しいバージョンは上書きではなく、まるごと入れ替えてください。古い Lua ファイルが残っているとエンジンに読み込まれる可能性があります。

## 構成

```text
gamemode/
  init.lua, cl_init.lua, shared.lua   エントリポイント
  framework/
    bootstrap/                       ローダーと明示的マニフェスト
    core/                            色、JSON、ネットワーク、ログ、クラス
    runtime/                         モジュール・アドオンマネージャ
    libraries/                       職業、インベントリ、権限、DB、ユーティリティ
    meta/                            メタテーブル拡張
    modules/                         animation, chat, option, player, sync, tree
    ui/                              VGUI コントロール、フォント、メニュー
    vendor/                          database, fonts, render, serialization, text
    hooks/                           エンジンフックへの接続
  schema/
    config/                          設定、職業、スキル、DB 認証情報
    addons/                          ゲームアドオン: base と squad
docs/                                静的ドキュメントサイト
```

- サーバー設定はコアではなく `schema/` に置きます。
- 公開名 `Psalm.*` と `DATA` パス (例: `psalm/chatbox.json`) は変更されていません。
- コアの読み込み順は `framework/bootstrap/sh_manifest.lua`、モジュールの順序は各 `module.lua` で定義されます。依存関係は `deps` で宣言します。

## ドキュメント

`docs/index.html` を開くか、ローカルサーバーを起動します:

```powershell
python -m http.server 8080 --bind 127.0.0.1
```

URL: **http://127.0.0.1:8080/docs/**。サイトは静的で、npm 依存も CDN も不要です。

## テスト

`*.spec.lua` は対象サブシステムの隣に配置され、ランタイムローダーから除外されます。Lua 5.1、Python 3、Node.js が必要です:

```powershell
& "$repo\gamemode\framework\bootstrap\verify.ps1" `
  -Lua    'C:\Program Files (x86)\Lua\5.1\lua.exe' `
  -Python 'C:\Python314\python.exe' `
  -Node   'C:\Program Files\nodejs\node.exe'
```

テストは Garry's Mod API のモックを使用しており、GMod での実機実行の代わりにはなりません。デプロイ前に、インベントリ、モデル・職業の変更、チャット、HUD、解像度変更を手動で確認してください。

## 旧構成からの移行

旧バージョンからアップグレードする場合、自前の `include` と `Psalm.Loader:Include` を新しいパスに更新してください:

| 旧 | 新 |
| --- | --- |
| `gamemode/psalm/boot/` | `gamemode/framework/bootstrap/` |
| `psalm/sh_auto.lua` | `framework/bootstrap/sh_manifest.lua` |
| `psalm/sh_meta.lua` | `framework/core/sh_class.lua` |
| `psalm/engine/base/` | `framework/core/` |
| `psalm/engine/libraries/` | `framework/libraries/` |
| `engine/external/`, `libraries/thirdparty/` | `framework/vendor/` |
| `engine/gui/`, `engine/ui/` | `framework/ui/` |
| `psalm/modules/` | `framework/modules/` |
| `psalm/config/`, `addons/` | `schema/config/`, `schema/addons/` |
