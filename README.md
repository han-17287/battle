# Stonecourt 웹 빌드

Godot 4.7.2로 만든 한국어 3D 검술 대련입니다. 시작 화면에서 검·방패, 대검, 창을 고를 수 있습니다. 브라우저 버전에서는 F9의 **방 만들기**으로 방을 열고, 상대가 **방 참가**에서 여섯 자리 코드를 입력합니다. 모든 무기는 전투 규칙에서 지원하는 최고 등급인 +5로 시작합니다. 매치가 끝나면 3초 뒤 두 플레이어가 시작 화면으로 돌아갑니다.

## 구성

| 경로 | 내용 |
|---|---|
| `game/` | Godot 프로젝트 |
| `dist/` | 실행 가능한 싱글 스레드 웹 빌드 |
| `deploy/` | Godot 전투 서버와 WebSocket을 노출하는 웹 프록시 |
| `render.yaml` | Render Docker 서비스 설정 |

## 실행

Render는 GitHub 저장소의 `web-online` 브랜치와 `render.yaml`을 사용합니다. 웹 빌드와 대전 서버는 같은 Render 주소에서 실행됩니다. HTTP 상태 확인 경로는 `/healthz`입니다.

로컬 컨테이너 실행은 다음과 같습니다.

```sh
docker build -t stonecourt-web .
docker run --rm -p 10000:10000 stonecourt-web
```

프로젝트 편집은 Godot 4.7.2에서 `game/project.godot`을 엽니다. 웹 출력은 Web 프리셋으로 `dist/index.html`에 내보낸 뒤 `python3 web/package_wasm.py`로 WebAssembly를 압축합니다.
