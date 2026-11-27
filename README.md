# Stonecourt

Godot 4.7.2용 중세 결투 게임과 두 프레젠테이션 실험실의 실행 안내입니다.

## 다운로드

- [Windows x64 실행 파일 ZIP](https://raw.githubusercontent.com/han-17287/battle/32b65bd4c389a93b710e70946a1c0798399a63ad/Stonecourt-Windows-x64.zip)
- [Linux x64 실행 파일 ZIP](https://raw.githubusercontent.com/han-17287/battle/32b65bd4c389a93b710e70946a1c0798399a63ad/Stonecourt-Linux-x64.zip)
- [Godot 전체 프로젝트 ZIP](https://raw.githubusercontent.com/han-17287/battle/32b65bd4c389a93b710e70946a1c0798399a63ad/Stonecourt-character-vfx-project.zip)
- [단계별 스크린샷 ZIP](https://raw.githubusercontent.com/han-17287/battle/32b65bd4c389a93b710e70946a1c0798399a63ad/Stonecourt-stage-screenshots.zip)

## 실행

- **Windows x64**. 압축을 풀고 `Stonecourt.exe`를 엽니다.
- **Linux x64**. 압축을 풀고 `./Stonecourt.x86_64`를 실행합니다. 압축 도구가 실행 권한을 제거한 경우 `chmod +x Stonecourt.x86_64`를 실행합니다.
- **편집**. 프로젝트 ZIP을 풀고 Godot 4.7.2에서 `Stonecourt/project.godot`을 가져옵니다. F5는 결투장, 각 Lab 씬을 선택하고 F6은 해당 Lab입니다.

## 실험실

연습 중 **F9**에서 **Character Lab** 또는 **VFX Lab**을 누릅니다. 실행 시 `-- --character-lab` 또는 `-- --vfx-lab`를 넘겨도 됩니다.

| 조작 | 기능 |
|---|---|
| 마우스 오른쪽 드래그 / 휠 | 궤도 회전 / 줌 |
| Space / P / 마침표 | 재생 / 일시정지 / 60Hz 한 프레임 |
| 속도 슬라이더 | 0.1–1.0배 |
| F12 또는 Save screenshot | `user://screenshots/`에 PNG 저장 |
| Esc | 결투장 |
| VFX Lab의 B / G | 배경 전환 / 품질 전환 |
| VFX Lab의 [ / ] | 이전 / 다음 효과 |

Godot 편집기의 **Project → Open User Data Folder**에서 `screenshots`를 열 수 있습니다. VFXLab의 파티클 수는 활성 이미터에 배정한 수이며 화면의 개별 GPU 입자 수와 차이가 날 수 있습니다.

| 캡처 접두사 | 확인 대상 |
|---|---|
| 01 | 두 Lab과 촬영 |
| 02 | 검·방패, 대검, 창과 두 팀 문장 |
| 03 | 셀 셰이딩·금속, 강화 및 인챈트 |
| 04 | 기본 베기, 쓸어베기, 찌르기 포즈 |
| 05 | 베기 및 점프 베기 리본과 타격 |
| 06 | 빛 차지와 어둠 대검 |
| 07 | 캐릭터 옵션과 밝은 배경의 간소화 |

## 연습 및 온라인

WASD/마우스로 이동·시점, Q 락온, J 탭/유지로 기본·차지, Space 점프, K 회피, F 가드, R 패링입니다. 대검의 U/I/O/P는 해금 가능한 고유 기술입니다. 연습에서 Y는 더미 공격, T는 초기화, F1/F2는 강화·인챈트, F3/F4는 내 무기와 상대 무기, F6은 디버그입니다.

같은 PC에서 동일한 빌드를 두 번 켭니다. F9에서 같은 여섯 자리 방 코드로 한쪽은 **Host**, 다른 쪽은 **Join**을 누릅니다. 호스트의 기본 바인드는 127.0.0.1입니다. 키보드 입력은 포커스가 있는 창으로 들어갑니다.

단계별 변경, Resource 경로와 회귀 체크리스트는 프로젝트의 `AGENTS.md`에서 확인할 수 있습니다. 원본 게임 아트는 절차적으로 생성됩니다.
