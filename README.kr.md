[中文](./README.cn.md) | [English](./README.md) | [日本語](./README.jp.md) | **한국어** | [Русский](./README.ru.md)

# Psalm

Garry's Mod용 Lua 게임모드 프레임워크. 기본 모드는 `sandbox`입니다.

## 설치

1. 저장소를 `garrysmod/gamemodes/psalm/`에 클론합니다.
2. `gamemode/schema/config/`를 설정합니다. `sv_db.lua`에 MySQL 예시가 있습니다. 인증 정보를 입력하고 어댑터를 선택하거나 `sqlite`를 사용하세요. 실제 비밀번호는 커밋하지 마세요.
3. 서버를 시작합니다: `+gamemode psalm +map gm_construct`.

> 새 버전은 덮어쓰지 말고 통째로 설치하세요. 남아 있는 이전 Lua 파일이 엔진에 로드될 수 있습니다.

## 구조

```text
gamemode/
  init.lua, cl_init.lua, shared.lua  진입점
  framework/
    bootstrap/                       로더 및 명시적 매니페스트
    core/                            색상, JSON, 네트워크, 로깅, 클래스
    runtime/                         모듈 및 애드온 매니저
    libraries/                       직업, 인벤토리, 권한, DB, 유틸리티
    meta/                            메타테이블 확장
    modules/                         animation, chat, option, player, sync, tree
    ui/                              VGUI 컨트롤, 폰트, 메뉴
    vendor/                          database, fonts, render, serialization, text
    hooks/                           엔진 훅 바인딩
  schema/
    config/                          설정, 직업, 스킬, DB 인증 정보
    addons/                          게임 애드온: base 및 squad
docs/                                정적 문서 사이트
```

- 서버 설정은 코어가 아닌 `schema/`에 위치합니다.
- 공개 이름 `Psalm.*`과 `DATA` 경로(예: `psalm/chatbox.json`)는 변경되지 않았습니다.
- 코어 로드 순서는 `framework/bootstrap/sh_manifest.lua`, 모듈 순서는 각 `module.lua`에서 정의합니다. 의존성은 `deps`로 선언합니다.

## 문서

`docs/index.html`을 열거나 로컬 서버를 실행합니다:

```powershell
python -m http.server 8080 --bind 127.0.0.1
```

주소: **http://127.0.0.1:8080/docs/**。 사이트는 정적이며 npm 의존성이나 CDN이 필요 없습니다.

## 테스트

`*.spec.lua` 파일은 해당 서브시스템 옆에 위치하며 런타임 로더에서 제외됩니다. Lua 5.1, Python 3, Node.js가 필요합니다:

```powershell
& "$repo\gamemode\framework\bootstrap\verify.ps1" `
  -Lua    'C:\Program Files (x86)\Lua\5.1\lua.exe' `
  -Python 'C:\Python314\python.exe' `
  -Node   'C:\Program Files\nodejs\node.exe'
```

테스트는 Garry's Mod API의 mock을 사용하며 GMod에서의 실제 실행을 대체하지 않습니다. 배포 전에 인벤토리, 모델 및 직업 변경, 채팅, HUD, 해상도 변경을 수동으로 확인하세요.

## 이전 구조에서 마이그레이션

이전 버전에서 업그레이드하는 경우, 직접 작성한 `include`와 `Psalm.Loader:Include`를 새 경로로 갱신하세요:

| 이전 | 이후 |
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
