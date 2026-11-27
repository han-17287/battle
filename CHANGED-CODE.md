# Stonecourt 캐릭터 · VFX 업데이트 전체 코드

이전 대검 릴리스 프로젝트 ZIP을 기준으로 변경·신규 파일 47개의 전체 내용을 수록했습니다.

## `AGENTS.md`

````markdown
# Stonecourt 프로젝트 지침

Godot 4.7.2 stable과 GDScript로 만드는 중세 성 안뜰의 3D 온라인 1대1 결투다. HP가 0이면 해당 라운드에서 패하며, 2개 라운드를 먼저 이기면 매치에서 승리한다. 6자리 방 코드로 호스트하거나 참가한다. 매치 전 로비에서 무기를 고르고 테스트용 강화 단계를 설정한다.

## 작업 규칙

- 아래 개발 단계를 순서대로 진행한다. 매 단계가 끝날 때 이 문서의 현재 단계와 검증 기록을 갱신하고 실행 방법, 테스트 방법, 다음 단계를 전달한다.
- Godot 4.7.2의 API를 사용한다. 검증이 남은 API는 `확인 필요`로 표시한다.
- 이동 수치, 대미지, 프레임, 입력 창, 스태미나, 확률, 스턴 시간과 같은 밸런스 값은 형식이 지정된 Resource의 `.tres`에 둔다. 씬 좌표, 모델 치수와 실루엣, Input Map 열거형 값은 각 씬·외형·프로젝트 설정에 둘 수 있다.
- 무기, 누적 강화, 인챈트는 식별자와 Resource를 조합해 정의한다. 공용 동작을 사용하는 새 항목은 데이터와 에셋으로 추가할 수 있게 한다.
- 기본 도형과 프로시저럴 모델을 우선 사용한다. 외부 에셋은 CC0 또는 배포를 허용하는 무료 라이선스만 사용하며 출처와 라이선스를 기록한다. 상용 게임에서는 분위기만 참고하고 디자인과 에셋은 직접 만든다.
- 불·얼음·전기·바람 속성, 속성 스킬, 화상·빙결·감전은 범위에서 제외한다.

## 구조와 개발 순서

| 단계 | 범위 |
|---|---|
| 1 | `arena/` 안뜰과 스폰, `player/` 이동·카메라·락온과 더미, `ui/` 락온 HUD, `weapons/visuals/` 0강 검 외형 |
| 2 | `combat/` 공통 전투 상태 머신, 콤보, 회피, 러쉬 공격, 가드, 패링·스턴, HP·스태미나, 히트박스 |
| 3 | `weapons/` 무기 Resource, 0강 검&방패·대검·창, 차지·점프 공격과 무기별 러쉬 |
| 4 | `network/` ENet, 방 코드, 서버 권위 판정, 동기화, 예측·보정·보간, 핑과 연결 끊김 |
| 5 | 무기별 누적 강화 1~4강 |
| 6 | 5강 빛·어둠 인챈트와 공통 확률 효과 |
| 7 | 무기 외형 성장과 동화풍 전투 이펙트 |
| 8 | 5강 인챈트 발광 외형과 연출 |
| 9 | 밸런스 조정, 렉 보정, 버그 수정 |

## 전투

- 상태는 Idle, Move, LightAttack, ChargeAttack, JumpAttack, Dodge, RushAttack, Guard, Parry, Stun, Hitstun, GuardBreak, Dead다.
- 기본 공격은 입력 창으로 콤보를 잇는다. 차지는 누르는 동안 이동이 느려지고 버튼을 떼면 발동한다. 점프 베기는 착지 경직이 있다.
- 회피는 스태미나를 쓰며 짧은 무적 구간을 갖는다. 회피 직후 입력 창 안에 공격하면 상대 방향으로 돌진하는 RushAttack을 시작한다. 러쉬의 소모량, 돌진 속도·거리, 사거리, 가드당했을 때의 후딜을 데이터로 조정한다.
- 공격을 패링 창 안에 받아치면 방어자에게 대미지와 방패 내구도 소모가 없고 공격자가 Stun에 걸린다. 스턴 시간은 데이터로 조정한다. 대검 3강의 패링 반격 피해는 무기 전용 예외다. 패링 실패에는 후딜이 있고 상대 공격이 그대로 적중한다. 입력 순간부터 성공 0.50초, 실패 0.80초 동안 패링을 잠근다. 서버는 차단된 패링 입력을 폐기하고 버튼 해제를 확인한다. 가드와 회피 입력은 독립 처리한다.
- 가드는 정면 공격을 막아 스태미나와 방패가 있다면 내구도를 소모한다. 적용되는 자원이 소진되면 GuardBreak로 전환한다. 스태미나는 시간에 따라 회복한다.
- Area3D 공격 히트박스는 공격 활성 구간에만 켠다. 공격 한 번에 같은 대상은 한 번만 맞는다. 연타 기술은 개별 공격 구간을 데이터로 표현한다.
- 락온 중에는 대상을 보며 스트레이프하고 해제하면 자유 카메라를 사용한다.

## 무기와 누적 강화

| 단계 | 검&방패 | 대검 | 창 |
|---|---|---|---|
| 0강 | 균형형. 내구도 있는 방패로 가드·패링 | 느린 이동·공속과 강한 한 방. 차지를 방패로 막아도 GuardBreak. 가드·패링은 3강에서 해금 | 긴 사거리와 연속 콤보. 차지는 짧게 돌진해 강하게 한 번 찌르기 |
| 0강 러쉬 | 빠른 돌진 베기 | 느리고 묵직한 돌진 내려치기 | 긴 사거리의 돌진 찌르기 |
| 1강 | 대미지·방패 내구도 증가 | 대미지 증가, 기본 콤보 추가 | 대미지·이동 속도 증가 |
| 2강 전방 | 차지 후 한 바퀴 회전 강베기 | 강력한 세로 베기 | 강한 찌르기 |
| 2강 후방 | 회전 도중 위로 틀어 수직으로 내려베기 | 상대로 점프해 수직으로 내려베며 착지 | 찌르기, 연속 찌르기, 회전 베기 |
| 3강 | 가드 상태에서 차지 가능 | 대검 가드·패링, 성공 패링 시 소량의 반격 대미지 | 기본 공격과 콤보 강화 |
| 4강 | 대미지 증가 | 대미지 증가 | 대미지 증가 |

2강 차지 변형은 이동 입력의 전·후 방향으로 고른다. 무기 기본 데이터에 1강부터 현재 강화까지의 효과를 순서대로 적용한다.

- **5강 빛**은 실제로 입힌 대미지의 40%만큼 회복한다.
- **5강 어둠**은 자신의 HP가 최대 HP의 50% 이하일 때 대미지 1.5배를 적용한다.
- **5강 공통 확률 효과**는 10% 확률로 대미지 2배, 1% 확률로 대미지 10배다. 확률·배율·HP 문턱·흡혈 비율은 각각 `.tres`에서 조정한다.

## 온라인

- Godot 하이레벨 멀티플레이어와 ENet을 사용한다. 클라이언트는 전투 입력을 전송한다. 호스트는 적중, 패링, 스턴, 대미지, 난수와 확률 배율, 흡혈, 승패를 결정한다.
- 양쪽 원격 위치에는 호스트 스냅샷 보간을 사용한다. 클라이언트 예측 및 보정은 후속 단계다. 동기화 코드에 HP, 스태미나, 방패 내구도, 스턴, 무기·강화·인챈트 식별자와 연출 이벤트를 어느 경로로 전달하는지 적는다.
- 핑과 연결 끊김을 처리한다. 한 PC에서 호스트와 참가자 두 개 인스턴스로 검증한다. 각성·흡혈·2배/10배 연출은 서버 결과 이벤트를 받아 클라이언트에서 재생한다.

## 무기 외형과 공통 연출

- 따뜻하고 선명한 로우폴리 안뜰, 하늘 그라데이션, 안개, 부드러운 그림자, 약한 비네팅과 Glow를 사용한다. 돌바닥, 성벽, 횃불 조명, 흔들리는 깃발을 배치한다.
- 완성형 검&방패는 넓고 곧은 중앙 홈의 날, 금색 가드와 파란 보석, 가죽 자루, 단순한 문장의 둥근 방패가 특징이다. 대검은 넓고 긴 날과 묵직한 가드, 둥근 폼멜이 특징이다. 창은 나뭇잎 형태의 창날, 금속 슬리브, 천 술로 구분한다.
- 0강은 거친 무장식 철제다. 1~2강은 광택 있는 강철, 얇은 문양과 가죽·금속 장식을 더한다. 3~4강은 금 장식, 은은한 보석 발광, 날렵한 날과 방패 테두리 장식을 더한다. 5강은 인챈트 최종 외형을 사용한다.
- `WeaponVisualTier` Resource에 메시 구성, 머티리얼, 셰이더 파라미터, 파티클, 무기 궤적 색·굵기를 둔다. 부품은 프로시저럴로 조립하고 강화 시 번쩍이며 전환한다. 로비에서 회전 미리보기를 제공하고 온라인에서는 복제된 강화·인챈트 값으로 외형을 렌더링한다.
- 기본 궤적은 흰색과 연한 하늘색의 초승달 리본이다. 끝이 부드럽게 사라지고 강화에 따라 길이·굵기·광택이 증가한다. 회전 베기는 둥근 링과 잔잔한 반짝임을 쓴다.
- 일반 적중은 4갈래 별 스파크, 선형 불꽃, 0.05~0.1초의 히트스톱과 약한 카메라 흔들림을 넣는다. 차지는 칼끝에 모이는 소용돌이 입자, 커지는 발광, 맑은 종소리를 쓴다.
- 가드는 금속 소리와 별 스파크, 패링은 화이트 플래시·퍼지는 링·별 스파크를 쓴다. Stun 동안에는 머리 위 작은 별이 회전한다.
- 회피·러쉬는 먼지, 속도선, 짧은 잔상을 쓴다. 러쉬는 뻗어 나가는 궤적과 멈출 때 작은 충격파, 점프 베기는 착지 링과 먼지를 쓴다.
- 불투명 영역을 제한하고 발광에는 Additive 파티클·셰이더를 사용한다. 양쪽 플레이어 시점에서 공격 예고와 판정 범위를 확인한다.

## 5강 인챈트 비주얼

- 공통 발광은 WorldEnvironment의 낮은 HDR Threshold와 높은 Glow Intensity, 1.0 이상의 무기 Emission Energy, 주변을 물들이는 OmniLight3D를 사용한다. HDR과 투명 효과의 조합은 8단계에서 Godot 4.7.2의 Forward+로 확인한다.
- **빛 · 성스러운 태양의 검**. 순백에서 금색으로 이어지는 발광 날과 중심선, 흐르는 룬, 회전 후광과 광선, 상승하는 빛 입자와 바닥의 룬 서클. 공격에는 긴 금백색 리본, 적중에는 십자 스파크를 사용한다. 흡혈 시 금빛 구슬이 상대에게서 시전자에게 모이고 몸이 잠깐 빛난다. 패링은 큰 광륜 충격파를 낸다.
- **어둠 · 심연의 마검**. 칠흑 날의 보라·자홍 균열이 맥박치고 어둠 연기와 보라 불꽃, 바닥의 그림자 웅덩이가 생긴다. 공격은 보라·검정 리본과 잔상을 남긴다. HP 50% 이하 각성 시 짧은 연출 슬로모, 어두운 비네팅과 붉은 맥박이 나오고 각성 중 보라 오라가 유지된다.
- **공통 확률 연출**. 2배는 큰 스파크·짧은 히트스톱·카메라 흔들림을 사용한다. 10배는 플래시·줌·약 0.15초 히트스톱·충격파 링을 사용한다. 연출 시간은 서버의 전투 시간을 유지한다.
- `EnchantVisual` Resource에 팔레트, 무기 공용 셰이더 파라미터, GPUParticles3D 프리셋, 라이트와 연출 설정을 둔다. 상·중·하 품질별로 파티클·라이트 수 상한을 적용한다. 이펙트 간소화는 후광·연기·잔상 등을 줄이고 핵심 발광과 판정 알림을 유지한다.

## 현재 빌드

- 메인 씬 `arena/arena.tscn`은 성 안뜰, 연습 상대, 전투 HUD, 이펙트 및 ENet 세션을 연다. 검&방패·대검·창의 기본 프로필을 선택할 수 있다. 대검 버프와 기술 4종을 구현했다.
- `combat/`에 입력 단계와 공격 판정, 대미지 계산, Resource 튜닝을 추가했다. `network/`의 호스트만 전투 상태와 난수를 전진시킨다. 게스트는 HP, 스태미나, 방패, 상태, 쿨타임, 점수, 처리한 입력 번호와 연출 이벤트를 받아 표시한다.
- 비교 기준. 최초 소스에는 이동·락온과 정적 더미만 있었다. 공격 입력, 차지 타이머, 공격 상태 머신, 애니메이션 판정, 전투 Area3D, 네트워크와 이펙트가 존재하지 않아 기존 차지 결함 및 기존 점프 대미지를 재현할 수 없었다. 전투를 신규 구현했다.
- 차지. 한 물리 틱 안의 눌림·뗌도 순서대로 소비한다. 물리 틱으로 누른 시간을 세며 0.24초 미만은 일반 베기, 0.24/0.64/1.15초에 차지 단계가 올라간다. 2강부터 릴리스에 기록된 전후 입력으로 변형을 고른다. 락온은 대상, 자유 시점에서는 입력 방향 또는 카메라 전방을 쓴다. 피격·회피·가드·점프 취소는 하나의 상태 종료 경로에서 차지와 판정을 비운다.
- 히트박스. 각 공격의 발동 단계는 포즈·FX와 Area3D를 함께 전환한다. 물리 스냅샷에서 같은 Area 형상을 즉시 질의하고 공격당 한 번만 적중시킨다. 이동과 돌진은 한 번의 `move_and_slide()`로 처리한다. 점프는 상대 바로 앞에서 접근 속도를 제한한다.
- 점프. 새 기준 18 × `jump_damage_multiplier` 2.0 = 36. `jump.startup` 0.28초 및 `jump_landing_recovery` 0.54초를 별도로 조정한다. 가드·패링·회피 판정 후, 실제 적중에는 기본/강화/차지/점프 → 어둠 → 확률 배율 → 실제 적용 피해 → 빛 흡혈 순으로 적용한다. 5강의 공통 확률은 1% 잭팟과 별도 10% 더블의 단일 롤 구간이다.
- 플러리. 저스트 회피 때 0.52초의 개인 후속 입력 시간을 주고 다음 러쉬가 이를 소모한다. 글로우·히트스톱·줌은 로컬 표현에 적용되며 서버의 전투 시간과 `Engine.time_scale`은 유지한다.
- 연출. `effects/combat_effects.tres`에 이벤트별 프리셋, 단계별 차지 색·소리와 품질 예산이 있다. 메시는 최대 36개, 먼지 이미터 2개에 최대 20개씩, 라이트는 최대 1개를 재사용한다. 균열은 바닥에 배치하는 프로시저럴 메시다.
- 온라인. 방 코드와 직접 IP로 접속한다. 기본 호스트 바인드는 127.0.0.1이며 LAN 의도 시 호스트가 `--bind=0.0.0.0`을 명시한다. 3판 2선승 점수를 호스트가 관리한다. 클라이언트 이동은 수신 스냅샷을 보간한다. 이동 예측·재조정 및 매치메이킹은 후속 작업이다.

## 실행과 회귀 체크리스트

- Godot 4.7.2에서 프로젝트를 열고 F5를 누르거나, 내보낸 실행 파일을 직접 연다. WASD/마우스 이동·시점, Q 락온, J 짧게/길게 일반·차지, Space 점프 베기, K 회피, F 가드, R 패링, F6 디버그, F9 품질·간소화·방 코드 메뉴. 연습 중 Y로 상대 공격, T로 리셋, F1로 강화, F2로 인챈트다.
- 두 로컬 인스턴스의 F9에서 같은 6자리 방 코드를 고르고 Host와 Join을 각각 누른다. 터미널에서는 각각 `-- --host=123456 --tier=2 --trace`와 `-- --join=123456 --trace`를 넘긴다. Godot 편집기 없이도 릴리스 실행 파일에서 사용할 수 있다.
- 차지. 같은 틱의 탭, 낮음·중간·최대, 락온/자유 방향, 2강 전후 릴리스, 피격·회피·가드·점프 취소, 차지 배율과 이펙트 초기화, 공격 한 번 적중, 벽 충돌, time_scale 0.5에서 틱 타이머를 검증했다.
- 점프와 가드. 예고·착지 후딜, 평시 36 피해, 정면 가드의 스태미나·실드 소모, 패링의 스턴, 저스트 회피의 무피해와 후속 플러리 러쉬를 검증했다. 구현 중 나타난 착지 직전 가드 입력 유실은 가드 유지 입력을 착지 시 다시 평가해 수정했다.
- 패링. 연타·키 반복·누른 상태, 0.50/0.80초 구분, 쿨타임 중 가드/회피, 만료 뒤 새 입력, 자동 발동 없음 및 서버 쿨타임 표시를 확인한다. 로컬 ENet에 왕복 지연을 추가하고 클라이언트의 차지 방향, 쿨타임 만료 및 연타 폐기, 호스트의 입력 승인 번호를 확인했다.
- 연출. F9에서 상·중·하 및 간소화를 바꾸고 차지 단계와 패링 게이지를 비교한다. Cloud 데스크톱은 Compatibility 폴백에서 HUD·차지 이펙트를 검증했다. 실제 Forward+ HDR 및 Windows 실행은 확인 필요다.
- 실행 파일 빌드는 `export_presets.cfg`의 Windows x64와 Linux x64 프리셋을 이용한다. 각 플랫폼 공식 Godot 4.7.2 릴리스 템플릿이 필요하다. 내보낸 파일은 프로젝트 데이터가 내장되어 있다.
- 다음 단계. 남은 무기별 누적 강화 규칙, 클라이언트 예측, 실제 Forward+ 환경에서의 HDR 그래픽 확인.


## 대검 업데이트

### 판정과 데이터

- `weapons/data/greatsword.tres`에 대검의 이동 배율, 기본 2연타와 1강 3타, 대검 가드·패링 해금, 개별 공격 및 4개 기술을 둔다. 검&방패는 기존 공통 프로필, 창은 `weapons/data/spear.tres`를 사용한다. 대검의 일반 이동은 기본치의 0.87배, 차지 이동은 기존 공통치인 0.42배다. 2타 선딜은 0.205초다. 새로 도입하는 대검의 내부 밸런스 기준안은 일반 이동 0.82배와 2타 선딜 0.240초였다.
- 차지 슈퍼아머는 누른 뒤 0.10초부터 0.41초 직전까지다. 선딜 슈퍼아머 창은 공격마다 `startup_armor`에 시작·끝 쌍으로 둔다. 일반 베기 2타의 창은 0.04~0.16초다. 보호 구간의 가벼운 적중은 HP를 깎고 상태를 유지한다. 치명타로 HP가 0이 되면 즉시 패한다.
- 공격의 `light_impact`, `breaks_armor`, `force_guard_break`, `guard_break_with_shield`, `armor_break_charge_level`과 공통 `flurry_breaks_armor`로 관통 조건을 조정한다. 패링 성공은 곧바로 상대를 스턴시킨다.
- 어깨 밀치기는 가드 시 HP와 방패 내구도를 보존하며 스태미나 9를 깎고 밀쳐낸다. 쓸어베기는 원형 Area3D를 쓰고 막히면 후딜이 늘어난다. 대지 가르기는 폭 0.85m, 속도 13m/s로 진행하는 좁은 파동이다. 성벽에서 멈추며 가드·저스트 회피가 가능하고 패링은 불가다. 붕괴 내려찍기는 착지할 때 원형 Area3D를 켜며 기본 점프 배율 2.0을 적용한다.
- 기술 쿨타임은 사용 시작부터 센다. 해금·스태미나·쿨타임을 먼저 확인한다. 호스트는 입장 시 허용된 무기 ID만 받아 매치 중 고정하고 강화 등급을 관리한다. 클라이언트는 무기 ID, 아머 여부, 쿨타임, 공격 상태와 연출 이벤트를 받아 HUD를 렌더링한다.

| 기술 | 해금 | 키 / 방향패드 | 대미지 | 범위 | 스태미나 | 선딜 / 후딜 | 쿨타임 |
|---|---|---|---:|---|---:|---|---:|
| 어깨 밀치기 | 0강 | U / ↑ | 7 | 전방 1.17m | 12 | 0.17 / 0.25초 | 2.2초 |
| 쓸어베기 | 1강 | I / → | 21 | 반경 2.06m | 23 | 0.43 / 0.45초, 막히면 0.82초 | 4.2초 |
| 대지 가르기 | 2강 | O / ↓ | 16 | 진행 4.95m | 24 | 0.39 / 0.53초 | 5.4초 |
| 붕괴 내려찍기 | 4강 | P / ← | 34 | 반경 2.52m | 34 | 0.40 / 0.85초 | 7.2초 |

대미지는 강화 및 인챈트 배율 적용 전이다. 붕괴 내려찍기의 표시값은 기본 17에 공통 점프 배율 2를 적용한 값이다. 붕괴의 선딜은 점프 전 예고 시간이고 후딜은 착지 후 시간이다.

| 동일 조건 기본 콤보 DPS | 0강 | 4강 |
|---|---:|---:|
| 검&방패 | 27.33 | 31.71 |
| 대검 | 23.79 | 28.11 |
| 창 | 25.00 | 29.00 |

DPS는 `.tres`의 기본 콤보 대미지를 풀 콤보의 선딜·활성·후딜 합으로 나눈 연속 적중 이론값이다. 이동, 방어, 기술, 확률 효과와 물리 틱 반올림은 제외했다.

### 발광과 이펙트

- `weapons/visuals/default_glow.tres`가 보석 맥박, 강화별 강도·채도, 차지 색·강도, 타격 피크, 5강 빛·어둠 색 우선순위, 슈퍼아머 가드와 몸 외곽선을 제어한다. 무기 재질의 emission multiplier는 최소 1.0이며 공통 WorldEnvironment Glow를 사용한다.
- `effects/greatsword_effects.tres`에 무거운 기본 궤적과 별 스파크, 차지 소용돌이와 발동 파편, 밀치기·쓸어베기·대지·붕괴·가드 브레이크 연출을 둔다. 보조 궤적과 먼지는 품질 또는 간소화로 줄어든다. 동시에 사용하는 완전한 조명은 최대 1개, 먼지 이미터는 2개이며 각각 20개가 상한이다. 광원과 이펙트 슬롯을 재사용하며 알파와 플래시 상한을 각각 적용한다. 바닥 균열은 풀링된 바닥 부착 메시다.

### 실행·테스트

- 연습에서 F3은 내 무기, F4는 더미 무기, F1은 등급, F2는 인챈트를 바꾼다. F9의 무기 메뉴에서는 방을 열거나 참가하기 전에 장비를 고른다. 호스트 CLI 예시는 `-- --host=123456 --weapon=sword --tier=4`, 클라이언트 예시는 `-- --join=123456 --weapon=greatsword`다. 양쪽은 같은 빌드를 사용한다.
- 대검 체크리스트. 0/1/2/4강에서 잠금과 네 기술을 확인한다. 밀치기로 가드 유지와 스태미나 감소, 쓸어베기로 측면 적중과 가드 후딜, 대지로 전파 거리·가드·패링 불가·저스트 회피, 붕괴로 착지 한정 반경과 넉백을 확인한다. 기술 연타, 스태미나 부족과 장애물에 막힌 파동을 확인한다.
- 아머 체크리스트. 창 안과 밖에 가벼운 베기를 받아 피해·경직을 비교한다. 가드 브레이크 플래그, 강한 차지, 플러리 러시, 패링 스턴으로 경직을 확인한다. 두 인스턴스에서 무기·해금·스킬 이벤트·쿨타임·아머가 호스트 판정과 같은지 확인한다.
- 회귀 체크리스트. 검&방패의 차지·점프 2배, 한 타 한 판정, 정면 가드와 가드 브레이크, 패링 0.50/0.80초, 버튼 유지·연타 폐기, 저스트 회피와 플러리, 스태미나, 락온·벽 충돌, 라운드 재시작을 확인한다. F9에서 품질/간소화를 바꾸어 상대 예고가 보이는지 확인한다.
- 검증 기록. Godot 4.7.2 헤드리스 대검 사례 25건, 기존 전투 회귀 34건, 약 97ms RTT에서 ENet 9건을 통과했다. Linux 릴리스에서 대검 모델·발광·대지 가르기와 HUD를 Compatibility로 확인했다. Forward+의 실제 HDR 블룸, Windows에서의 직접 실행, 물리 게임패드 입력은 확인 필요다.

## VFXLab과 레이어 기반 전투 연출

`effects/lab/vfx_lab.tscn`을 F6으로 실행하거나, 연습 중 F9의 **VFX Lab** 버튼을 누른다. 실행 파일은 `-- --vfx-lab` 인수로 실험실을 연다. 실험실의 두 캐릭터는 프리뷰 포즈만 재생한다. 실제 결투에 영향을 주는 판정/네트워크 세션은 프리뷰에서 실행하지 않는다.

| 기능 | 조작 |
|---|---|
| 선택한 연출 다시 재생 | Space 또는 Play |
| 효과 넘기기 | [ / ] 또는 목록 |
| 배경 변경 | B 또는 Backdrop |
| 0.1~1.0배 재생 | Speed 슬라이더 |
| 일시정지·재개 | P |
| 60Hz 한 프레임 진행 | . 또는 Step |
| 카메라 궤도·줌 | 우클릭 드래그 / 휠 |
| 품질과 간소화 | G 또는 Low/Medium/High, Simple |
| 개별 레이어 | All layers / Anticipation / Main / Impact / Aftermath |
| 팔레트 검증 | 무기, 강화 등급, Light / Dark 선택 후 재생 |
| 연습으로 돌아가기 | Esc |

HUD의 파티클 수는 활성 이미터에 지급한 입자 수의 합이다. GPU에 남은 개별 입자를 읽어오지 않는다. 라이트 수는 현재 켜진 OmniLight3D 플래시/무기 풀 슬롯만 센다. 방향광은 실험실 조명이다.

### 단계별 제작·확인·튜닝

| 단계 | 구현 | VFXLab 확인 방법 | 주 편집 파일 |
|---|---|---|---|
| 1. 실험실 | 두 더미, 배경, 타임라인, 궤도, 레이어 선택과 예산 표시 | B로 배경을 비교하고 P + .로 정지한 타격을 관찰 | `effects/lab/vfx_lab.tscn` |
| 2. 리본 | 실제 날의 시작·끝 샘플, Catmull–Rom, 이중 리본, 스미어, 흐르는 NoiseTexture2D와 꼬리 디졸브 | Light slash, Spin slash, Jump slash, Spear thrust를 Main only로 비교 | `effects/blade_ribbon.tres`의 길이·폭·샘플·보간·스미어, `blade_ribbon.gdshader` |
| 3. 적중 | 약 29ms 흰 플레어, 별·선·GPU 스트레치 스파크, 링, 돌 파편 바운스, 캐릭터별 표현 히트스톱, 제곱 트라우마, 타격 중심 후처리, 라이트·오디오 훅 | Impact only에서 Light slash와 Collapse slam을 한 프레임씩 비교 | `effects/pipeline.tres`의 hit 프리셋, 카메라·라이트·GPU 속도/감쇠 |
| 4. 기술 | 베기 3타, 차지, 점프, 회피, 러쉬와 플러리, 가드·패링·스턴, 대검 기술, 창 찌르기에 예비/본체/타격/여운 연결 | All layers에서 각 기술을 재생한다. Shield bash는 프리뷰 훅이다 | `effects/pipeline.tres`의 Cue와 레이어, `fx_cue.gd`, `effect_preset.gd` |
| 5. 팔레트 | 무기 테마, 강화 폭·강도, 5강 빛의 후광과 어둠의 노이즈 연기 | 같은 기술에서 +0, +5 Light, +5 Dark를 비교 | `effects/pipeline.tres`, `weapons/visuals/default_glow.tres` |
| 6. 예산 | 메시·리본·이미터·돌·광원 재사용, 거리/화면 경계 컬링, 보조 레이어 제거 | High와 Low + Simple의 HUD, 밝고 어두운 배경에서 상대 실루엣을 비교 | `effects/combat_effects.tres` 및 `effects/pipeline.tres` |

- 최고 품질에서 단발 메시 슬롯은 36개로 제한한다. 리본 이력은 슬롯당 22점, 더미당 최근 두 리본을 재사용한다. GPU 스파크는 3개 이미터 × 18개, 먼지는 기존 두 이미터 × 20개, 바운스 메시 20개, 전투 OmniLight3D는 1개를 공유한다. 저화질/간소화는 코어와 핵심 판정 피드백을 유지하며 보조 스미어·입자·후광을 축소한다.
- 바닥 균열은 방향과 높이를 지정한 풀링 메시 데칼이다. 돌 파편은 시각 전용 위치 적분과 평면 반발을 사용한다. 텍스처는 FastNoiseLite와 그라데이션으로 생성했다. 에셋을 가져오지 않았다. `sound_cue(event_id, point, strength)`로 음향을 연결할 수 있다.
- 온라인에서는 호스트가 `pre/<cue>`, 공격 활성, `impact/<cue>`, `after/<cue>`와 가드·패링 등 결과 이벤트를 송신한다. 해당 순간의 무기·인챈트 식별자를 함께 보내므로 스냅샷 순서가 바뀌어도 테마가 일치한다. 히트스톱은 두 캐릭터의 표현 속도에만 적용한다. HP, 피격 상태, 타격 영역과 `Engine.time_scale`은 연출에 의존하지 않는다.
- 현재 플러리 러시는 게임플레이상 한 공격이며 프리뷰와 실전의 복수 궤적은 잔상이다. 방패 치기는 Lab에서 독립 재생할 수 있는 프리셋이다.

### VFX 회귀 체크리스트

- [ ] 약·강·차지·점프·창·대검을 맞히고 빗나가게 해, 적중 플래시가 확정 피해에만 나오고 실제 피해·활성 프레임·넉백·한 공격당 적중 수를 유지하는지 확인한다.
- [ ] 가드, 패링 성공/실패 쿨타임, 가드 브레이크, 저스트 회피 무적과 플러리 창을 양쪽 플레이어에서 비교한다.
- [ ] 0.1배·일시정지·한 프레임 이동에서 색, 리본, 스파크, 후처리 중심과 파티클 카운터를 확인한다.
- [ ] 같은 빌드의 ENet 두 인스턴스에서 무기·인챈트 테마와 적중·쿨타임 스냅샷을 비교한다. 렌더러와 품질 설정을 달리해도 호스트의 결과는 같아야 한다.
- [ ] 밝기와 품질을 바꾸어 가까운 시점에서 상대의 예고 자세가 남는지 확인한다. Forward+ 실제 HDR 블룸·GPU별 성능과 Windows 직접 실행은 확인 필요다.

Godot 4.7.2에서 최종 Lab 프리셋 26종의 단계 재생, 프레임 스텝, 팔레트, 사운드 훅, 예산을 검사했다. 기존 전투 34건과 대검 25건, 약 97~98ms 왕복 지연의 ENet 18건이 통과했다. Cloud 데스크톱의 Compatibility 창에서 양쪽 배경과 리본·타격 스파크·프레임 스텝을 화면으로 확인했다.

## 캐릭터 디자인과 프레젠테이션

프로시저럴 방식(A)을 선택했다. 원본 메시가 없는 프로젝트에서 판정과 분리된 실루엣, 손의 무기 소켓, 문장과 색을 함께 조정할 수 있고 외부 모델의 라이선스 및 리깅 의존성이 없다. `characters/`의 메시·텍스처·셰이더·포즈는 이 프로젝트용 원본이다.

| 단계 | 구현 | Lab에서 확인 | 조정 위치 |
|---|---|---|---|
| 01 | CharacterLab·VFXLab과 PNG 저장 | 두 Lab을 오가며 Space, P, 마침표, F12 | 각 Lab 씬의 조명·카메라, `capture.gd` |
| 02 | 18본 리그, 8개 모듈, 검방/대검/창 실루엣, 팀 문장 | Weapon, Equipment, Palette, Part, Part kit 변경 | `characters/data/{knight,heavy,scout,azure,garnet}.tres` |
| 03 | 3단 셀 셰이딩, 림·금속광, 얇은 외곽선, 피격·차지·인챈트 색, 접촉 그림자 | CharacterLab에서 빛/어둠, 강화, Outline·Shadows 비교 | `characters/data/duelist_style.tres`의 명암 경계, 라인 두께, 보석·금장식, 그림자 |
| 04 | 27개 포즈와 동작, AnimationTree 상태, 장비 자세·옷자락·발 높이 보정 | Light1, Sweep, Thrust를 0.1배와 Step으로 비교 | `characters/data/duelist_motion.tres`의 단계 마커·길이·카메라·낙하, `duelist_style.tres`의 천·접지 |
| 05 | 실측 칼날 리본, 타격 플래시, 스파크·파편, 반응 카메라·화면 효과 | VFXLab에서 Light slash와 Jump slash의 Main·Impact 비교 | `effects/blade_ribbon.tres`, `effects/pipeline.tres` |
| 06 | 공격별 4개 레이어, 강화 폭·팔레트, 빛 후광·어둠 연기와 갑옷 발광 | +0, +5 Light, +5 Dark를 같은 기술에서 비교 | `effects/pipeline.tres`, `weapons/visuals/default_glow.tres`, `duelist_style.tres` |
| 07 | 외곽선·그림자·천 개별 옵션, 효과 예산·간소화, 안정적인 재사용 | Arena F9 또는 Lab의 품질 토글로 실루엣·카운터 비교 | `effects/combat_effects.tres`, `effects/pipeline.tres`의 예산 |

- CharacterLab은 `characters/lab/character_lab.tscn`을 F6으로 열거나, 아레나 F9의 **Character Lab**을 누른다. 실행 파일 인수는 `-- --character-lab`이다. 두 Lab은 RMB 드래그와 휠로 궤도 및 줌, Space로 다시 재생, P로 일시정지, 마침표로 60Hz 한 프레임, Esc로 아레나다. F12 또는 Save screenshot은 `user://screenshots/`에 PNG를 저장한다. Godot 편집기의 **Project → Open User Data Folder**에서 접근할 수 있다. 동봉 스크린샷 파일명의 01~07은 각 단계 캡처다.
- 기본 팀 문장은 파랑 겹갈매기표와 빨강 마름모다. 장비는 몸, 투구, 어깨, 흉갑, 완갑, 정강이, 망토/스카프, 벨트 모듈이다. 각 슬롯은 독립 교체 및 숨김이 가능하다. 기본 금장식은 +2, 추가 보석은 +4, 인챈트 발광은 +5부터다.
- 외곽선은 메시 머티리얼 오버레이의 inverted hull이다. 윤곽이 중요한 부품만 추가로 그리며 전 화면 깊이 패스를 요구하지 않는다. Shadow 옵션은 접촉 블롭과 캐릭터 메시의 그림자를 제어한다. Cloth 옵션은 망토와 두건/스카프의 외형 동작을 제어한다. 품질 토글은 기존 메시 인스턴스를 재사용한다.
- 상태 머신의 각 동작은 `AnimationPlayer`의 키프레임 라이브러리를 `AnimationTree`에서 샘플한다. 서버 선딜 종료를 정규화 동작의 0.35, 활성 종료를 0.64에 맞춘다. 라운드의 무기 뽑기, 승리, KO와 무기 낙하는 표현용이다. 발걸음은 먼지와 `sound_cue`를 보낸다. Godot 4.7.2의 `SpringBoneSimulator3D` 사용 가능 여부는 확인했다. Lab의 프레임 스텝과 실전에서 같은 동작을 적용하기 위해 감쇠 스프링을 사용한다. 발 접지는 평면 기준의 제한된 높이 보정이다.
- 방에는 같은 버전의 실행 파일을 사용한다. 무기·강화·인챈트·팀 팔레트·락온 이동과 공격 단계는 호스트 스냅샷이 지정한다. 피격·가드·패링 등의 FX는 호스트 이벤트를 소비한다. 실험실의 장비 교체와 로컬 렌더링 옵션은 결투 중 상대에게 복제되지 않는다. 연출은 전역 시간이나 판정에 값을 쓰지 않는다.

### 최종 회귀 체크리스트

- [ ] 세 실루엣에서 양쪽 문장을 색 없이도 구분하고, 강화·인챈트·외곽선을 바꿔 근거리 공격 예고를 관찰한다.
- [ ] 기본 3타, 차지 전/후, 점프 및 대검 기술의 예비·활성·후딜을 한 틱씩 확인한다. 빗나가면 적중 연출이 없고, 적중 시 피해와 스태미나가 1회 계산되어야 한다.
- [ ] 정면 가드·내구도·가드 브레이크, 패링 성공/실패 쿨타임, 저스트 회피 무적·플러리 창, 대검 슈퍼아머 관통을 확인한다.
- [ ] 같은 방에서 양쪽의 팔레트·등급·무기·공격 단계가 호스트와 일치하는지 확인한다. 두 기기의 간소화·품질을 다르게 해도 피해 및 쿨타임은 같아야 한다.
- [ ] 라운드 시작의 Draw, 승리, KO 시 무기 낙하, 다음 라운드 초기화와 사운드 이벤트를 확인한다.
- [ ] 실기 GPU Forward+ HDR 블룸과 성능, Windows 직접 실행, 물리 게임패드 입력은 확인 필요다.

최종 검증은 Godot 4.7.2에서 진행했다. CharacterLab 40건, VFXLab 26종의 60건, 일반 전투 34건, 대검 25건, 약 96ms 왕복 지연을 사용한 ENet 21건을 통과했다. 자동 확인에는 실제 Skeleton3D 관절 변화, Lab 프레임 스텝, 호스트 팔레트·무기·강화 스냅샷, 이벤트와 쿨타임을 포함한다. Compatibility 화면 캡처는 7개 단계의 16장이다.
````

## `arena/arena.gd`

````gdscript
extends Node3D

const HALF_WIDTH := 12.0
const HALF_DEPTH := 10.0
const STONE := Color("#9d8270")
const CAPSTONE := Color("#c0a18a")
const PAVERS := [Color("#ae927a"), Color("#b79b80"), Color("#a38774"), Color("#bc9f85")]

@onready var geometry: Node3D = $Geometry
var _materials: Dictionary[Color, StandardMaterial3D] = {}

func _ready() -> void:
	_build_floor()
	_build_walls()
	_build_gate()
	_build_lighting()

func _build_floor() -> void:
	_block(Vector3(0, -0.24, 0), Vector3(24, 0.40, 20), Color("#6a564b"), true)
	for row in range(10):
		for column in range(12):
			var center := Vector3(-11.0 + 2.0 * column, -0.07, -9.0 + 2.0 * row)
			_block(center, Vector3(1.97, 0.14, 1.97), PAVERS[(row * 7 + column * 3 + row * column) % PAVERS.size()])

func _build_walls() -> void:
	for side in [-1.0, 1.0]:
		_block(Vector3(0, 1.5, side * HALF_DEPTH), Vector3(24, 3, 1), STONE, true)
		_block(Vector3(side * HALF_WIDTH, 1.5, 0), Vector3(1, 3, 20), STONE, true)
		_block(Vector3(0, 3.02, side * HALF_DEPTH), Vector3(24, 0.22, 1.18), CAPSTONE)
		_block(Vector3(side * HALF_WIDTH, 3.02, 0), Vector3(1.18, 0.22, 20), CAPSTONE)
		for x in range(-10, 11, 2):
			_block(Vector3(x, 3.43, side * HALF_DEPTH), Vector3(1.05, 0.72, 1), STONE)
		for z in range(-8, 9, 2):
			_block(Vector3(side * HALF_WIDTH, 3.43, z), Vector3(1, 0.72, 1.05), STONE)
		for end in [-1.0, 1.0]:
			var tower := Vector3(side * HALF_WIDTH, 2.3, end * HALF_DEPTH)
			_block(tower, Vector3(2.45, 4.6, 2.45), STONE.darkened(0.08), true)
			_block(tower + Vector3.UP * 2.36, Vector3(2.67, 0.28, 2.67), CAPSTONE)

func _build_gate() -> void:
	_block(Vector3(0, 1.18, -9.43), Vector3(2.9, 2.36, 0.12), Color("#523629"))
	for x in range(-3, 4):
		_block(Vector3(x * 0.41, 1.18, -9.35), Vector3(0.36, 2.28, 0.07), Color("#775039"))
	for side in [-1.0, 1.0]:
		_block(Vector3(side * 1.57, 1.23, -9.31), Vector3(0.35, 2.46, 0.38), CAPSTONE)
		_block(Vector3(side * 3.3, 2.25, -9.40), Vector3(0.88, 1.42, 0.06), Color("#93443d"))
		_block(Vector3(side * 3.3, 2.25, -9.36), Vector3(0.09, 1.12, 0.03), Color("#d4ac65"))
	_block(Vector3(0, 2.50, -9.31), Vector3(3.50, 0.32, 0.38), CAPSTONE)

func _build_lighting() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#628da9")
	sky_material.sky_horizon_color = Color("#f4c9a3")
	sky_material.ground_horizon_color = Color("#f4c9a3")
	sky_material.ground_bottom_color = Color("#776a72")
	var sky := Sky.new()
	sky.sky_material = sky_material
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#e6c7bb")
	environment.ambient_light_energy = 0.52
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.glow_enabled = true
	environment.glow_intensity = 0.76
	environment.glow_bloom = 0.14
	environment.glow_hdr_threshold = 0.85
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

func _block(center: Vector3, size: Vector3, color: Color, solid := false) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		_materials[color] = material
	visual.material_override = _materials[color]
	if not solid:
		visual.position = center
		geometry.add_child(visual)
		return

	var body := StaticBody3D.new()
	body.position = center
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	body.add_child(visual)
	geometry.add_child(body)
````

## `characters/blob_shadow.gdshader`

````glsl
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float opacity = 0.29;

void fragment() {
	vec2 aq = UV * 2.0 - 1.0;
	float radial = dot(aq, aq);
	ALBEDO = vec3(0.018, 0.030, 0.051);
	ALPHA = opacity * (1.0 - smoothstep(0.19, 1.0, radial));
}
````

## `characters/data/azure.tres`

````ini
[gd_resource type="Resource" load_steps=2 format=3]

[ext_resource type="Script" path="res://characters/duelist_palette.gd" id="1"]

[resource]
script = ExtResource("1")
label = "Azure · Chevrons"
emblem_shape = 0
cloth = Color(0.14510, 0.44314, 0.48235, 1.0)
cloth_shadow = Color(0.09020, 0.23137, 0.31765, 1.0)
metal = Color(0.40000, 0.52549, 0.61569, 1.0)
edge = Color(0.89412, 0.71765, 0.36863, 1.0)
leather = Color(0.17255, 0.19216, 0.23922, 1.0)
lining = Color(0.52549, 0.27843, 0.26667, 1.0)
skin = Color(0.67843, 0.45098, 0.32941, 1.0)
emblem = Color(0.98824, 0.90588, 0.63922, 1.0)
enamel = Color(0.31765, 0.83922, 0.80000, 1.0)
ink = Color(0.07451, 0.13333, 0.18824, 1.0)
````

## `characters/data/duelist_motion.tres`

````ini
[gd_resource type="Resource" load_steps=2 format=3]

[ext_resource type="Script" path="res://characters/duelist_animation_data.gd" id="1"]

[resource]
script = ExtResource("1")
startup_end = 0.35
active_end = 0.64
stride_hz = 1.78
pose_blend = 52.0
intro_length = 0.55
intro_fov = 5.0
result_length = 0.85
death_visual_rate = 0.48
drop_velocity = Vector3(0.92, 1.25, 0.44)
drop_bounce = 0.24
draw_lengths = {&"Idle": 2.1, &"Move": 0.61, &"Strafe": 0.65, &"Draw": 0.55, &"Light1": 0.54, &"Light2": 0.53, &"Light3": 0.68, &"Charge": 1.10, &"ChargeRelease": 0.74, &"Spin": 0.73, &"Thrust": 0.54, &"Jump": 1.12, &"Dodge": 0.42, &"Rush": 0.56, &"Flurry": 0.64, &"Guard": 0.48, &"Parry": 0.52, &"Stun": 0.78, &"Hitstun": 0.35, &"GuardBreak": 0.88, &"Shoulder": 0.54, &"Sweep": 1.05, &"Earth": 0.94, &"Collapse": 1.45, &"Victory": 1.12, &"Defeat": 1.0, &"Dead": 1.13}
````

## `characters/data/duelist_style.tres`

````ini
[gd_resource type="Resource" load_steps=2 format=3]

[ext_resource type="Script" path="res://characters/duelist_style.gd" id="1"]

[resource]
script = ExtResource("1")
low_band = 0.24
high_band = 0.64
softness = 0.095
shadow_value = 0.47
rim_color = Color(0.64, 0.82, 0.94, 1)
rim_strength = 0.29
metal_gloss = 0.61
line_width = 0.008
line_ink = Color(0.052, 0.10, 0.16, 1)
armor_tint = Color(0.59, 0.76, 0.84, 1)
charge_colors = PackedColorArray(0.44, 0.62, 0.71, 1, 0.63, 0.76, 0.85, 1, 0.29, 0.66, 0.89, 1, 0.80, 0.58, 0.24, 1)
light_color = Color(1.0, 0.72, 0.31, 1)
dark_color = Color(0.61, 0.35, 0.94, 1)
upgrade_trim = 2
upgrade_jewel = 4
enchant_rank = 5
ornament_energy = 1.09
hit_strength = 0.72
hit_decay = 21.0
shadow_size = Vector2(0.93, 0.76)
shadow_opacity = 0.29
ground_y = -0.031
foot_limit = 0.075
spring_strength = 34.0
spring_damping = 10.5
````

## `characters/data/garnet.tres`

````ini
[gd_resource type="Resource" load_steps=2 format=3]

[ext_resource type="Script" path="res://characters/duelist_palette.gd" id="1"]

[resource]
script = ExtResource("1")
label = "Garnet · Diamond"
emblem_shape = 1
cloth = Color(0.60000, 0.23922, 0.25882, 1.0)
cloth_shadow = Color(0.32941, 0.15686, 0.21176, 1.0)
metal = Color(0.46667, 0.48235, 0.56863, 1.0)
edge = Color(0.92941, 0.73725, 0.44314, 1.0)
leather = Color(0.28235, 0.18039, 0.23137, 1.0)
lining = Color(0.27059, 0.11765, 0.22353, 1.0)
skin = Color(0.75294, 0.54510, 0.38824, 1.0)
emblem = Color(1.00000, 0.90980, 0.67843, 1.0)
enamel = Color(0.96078, 0.62353, 0.37647, 1.0)
ink = Color(0.16471, 0.10980, 0.18039, 1.0)
````

## `characters/data/heavy.tres`

````ini
[gd_resource type="Resource" load_steps=2 format=3]

[ext_resource type="Script" path="res://characters/duelist_kit.gd" id="1"]

[resource]
script = ExtResource("1")
label = "Gate warden"
torso_scale = Vector3(0.74, 0.57, 0.46)
shoulder_scale = Vector3(0.39, 0.31, 0.43)
helmet_variant = 1
chest_layers = 3
bracer_scale = Vector3(0.23, 0.29, 0.25)
greave_scale = Vector3(0.23, 0.34, 0.28)
has_cape = true
wide_cape = true
cape_span = 0.74
tabard_width = 0.42
belt_width = 0.65
````

## `characters/data/knight.tres`

````ini
[gd_resource type="Resource" load_steps=2 format=3]

[ext_resource type="Script" path="res://characters/duelist_kit.gd" id="1"]

[resource]
script = ExtResource("1")
label = "Ward knight"
torso_scale = Vector3(0.65, 0.55, 0.40)
shoulder_scale = Vector3(0.28, 0.22, 0.34)
helmet_variant = 0
chest_layers = 2
bracer_scale = Vector3(0.19, 0.26, 0.21)
greave_scale = Vector3(0.19, 0.32, 0.24)
has_cape = true
wide_cape = false
cape_span = 0.6
tabard_width = 0.38
belt_width = 0.57
````

## `characters/data/scout.tres`

````ini
[gd_resource type="Resource" load_steps=2 format=3]

[ext_resource type="Script" path="res://characters/duelist_kit.gd" id="1"]

[resource]
script = ExtResource("1")
label = "Border scout"
torso_scale = Vector3(0.54, 0.53, 0.35)
shoulder_scale = Vector3(0.20, 0.15, 0.26)
helmet_variant = 2
chest_layers = 1
bracer_scale = Vector3(0.15, 0.22, 0.19)
greave_scale = Vector3(0.17, 0.28, 0.22)
has_cape = false
wide_cape = false
cape_span = 0.34
tabard_width = 0.27
belt_width = 0.49
````

## `characters/duelist_animation_data.gd`

````gdscript
extends Resource

@export var startup_end: float
@export var active_end: float
@export var stride_hz: float
@export var pose_blend: float
@export var intro_length: float
@export var intro_fov: float
@export var result_length: float
@export var death_visual_rate: float
@export var drop_velocity: Vector3
@export var drop_bounce: float
@export var draw_lengths: Dictionary[StringName, float]
````

## `characters/duelist_animator.gd`

````gdscript
extends Node

const Motion = preload("res://characters/duelist_animation_data.gd")
const SETTINGS = preload("res://characters/data/duelist_motion.tres")
const CLIPS := [&"Idle", &"Move", &"Strafe", &"Draw", &"Light1", &"Light2", &"Light3",
	&"Charge", &"ChargeRelease", &"Spin", &"Thrust", &"Jump", &"Dodge", &"Rush", &"Flurry",
	&"Guard", &"Parry", &"Stun", &"Hitstun", &"GuardBreak", &"Shoulder", &"Sweep", &"Earth",
	&"Collapse", &"Victory", &"Defeat", &"Dead"]
const LOOPS := [&"Idle", &"Move", &"Strafe", &"Charge", &"Guard", &"Stun"]
const STRIKES := [&"Light1", &"Light2", &"Light3", &"ChargeRelease", &"Spin", &"Thrust",
	&"Jump", &"Rush", &"Flurry", &"Shoulder", &"Sweep", &"Earth", &"Collapse"]
const VERTICAL := [&"Earth", &"Jump", &"Collapse"]
const POINTS := [&"Thrust", &"Rush", &"Flurry"]
const SWEEPS := [&"Spin", &"Sweep", &"Light2", &"Light3"]

static var _library: AnimationLibrary
var settings: Motion = SETTINGS
var rig: Skeleton3D
var player: AnimationPlayer
var tree: AnimationTree
var playback: AnimationNodeStateMachinePlayback
var current: StringName = &""
var phase_marker := 0.0

func _ready() -> void:
	if _library == null:
		_library = _make_library()
	player = AnimationPlayer.new()
	player.name = "AnimationPlayer"
	player.root_node = NodePath("../..")
	add_child(player)
	player.add_animation_library(&"", _library)
	var machine := AnimationNodeStateMachine.new()
	for i in range(CLIPS.size()):
		var clip: StringName = CLIPS[i]
		var blend := AnimationNodeBlendTree.new()
		var animation := AnimationNodeAnimation.new()
		animation.animation = clip
		blend.add_node(&"Clip", animation, Vector2(0, 0))
		blend.add_node(&"Seek", AnimationNodeTimeSeek.new(), Vector2(180, 0))
		blend.connect_node(&"Seek", 0, &"Clip")
		blend.connect_node(&"output", 0, &"Seek")
		machine.add_node(clip, blend, Vector2(i % 5 * 175.0, (i / 5.0) * 125.0))
	tree = AnimationTree.new()
	tree.name = "AnimationTree"
	tree.root_node = NodePath("../..")
	tree.anim_player = NodePath("../AnimationPlayer")
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.tree_root = machine
	add_child(tree)
	tree.active = true
	playback = tree.get("parameters/playback")
	sample(&"Idle", 0.0)

func sample(clip: StringName, normalized: float) -> void:
	if current != clip:
		current = clip
		playback.start(clip, true)
	phase_marker = clampf(normalized, 0.0, 0.9998)
	tree.set("parameters/%s/Seek/seek_request" % clip, phase_marker)
	tree.advance(0.0)

func preview(clip: StringName, time: float) -> void:
	var length: float = settings.draw_lengths.get(clip, 0.7)
	sample(clip, fposmod(time / length, 1.0) if clip in LOOPS else minf(time / length, 1.0))

static func cue_clip(cue: StringName) -> StringName:
	match cue:
		&"charge_step": return &"Charge"
		&"charge_release", &"heavy_charge": return &"ChargeRelease"
		&"spin": return &"Spin"
		&"thrust", &"charge_thrust": return &"Thrust"
		&"combo_finish": return &"Light3"
		&"jump_slash", &"landing": return &"Jump"
		&"collapse": return &"Collapse"
		&"earth": return &"Earth"
		&"sweep": return &"Sweep"
		&"shield_bash", &"shoulder": return &"Shoulder"
		&"rush": return &"Rush"
		&"flurry": return &"Flurry"
		&"dodge", &"evade": return &"Dodge"
		&"guard": return &"Guard"
		&"parry": return &"Parry"
		&"stun": return &"Stun"
		&"guard_break": return &"GuardBreak"
		_: return &"Light1"

func _make_library() -> AnimationLibrary:
	var library := AnimationLibrary.new()
	for clip in CLIPS:
		var animation := Animation.new()
		animation.length = 1.0
		var markers := [0.0, 0.24, settings.startup_end, 0.49, settings.active_end, 0.82, 1.0]
		if clip in [&"Move", &"Strafe", &"Idle", &"Stun"]:
			markers = [0.0, 0.25, 0.50, 0.75, 1.0]
		var positions := animation.add_track(Animation.TYPE_POSITION_3D)
		animation.track_set_path(positions, NodePath("Rig:hips"))
		for index in range(rig.get_bone_count()):
			var bone := StringName(rig.get_bone_name(index))
			var track := animation.add_track(Animation.TYPE_ROTATION_3D)
			animation.track_set_path(track, NodePath("Rig:" + str(bone)))
			for t in markers:
				var pose := _pose(clip, t)
				var angles: Vector3 = pose.get(bone, Vector3.ZERO)
				animation.rotation_track_insert_key(track, t, Quaternion.from_euler(angles))
		for t in markers:
			var offset: Vector3 = _pose(clip, t).get(&"offset", Vector3.ZERO)
			animation.position_track_insert_key(positions, t, rig.get_bone_rest(0).origin + offset)
		library.add_animation(clip, animation)
	return library

func _pose(clip: StringName, t: float) -> Dictionary:
	var pose := {
		&"upper_arm_l": Vector3(0.04, 0, -0.17),
		&"upper_arm_r": Vector3(0.02, 0, 0.20),
		&"forearm_l": Vector3(0.28, 0, -0.09),
		&"forearm_r": Vector3(0.22, 0, 0.08),
	}
	if clip in STRIKES:
		_strike_pose(clip, t, pose)
		return pose
	var swing := sin(TAU * t)
	match clip:
		&"Idle":
			pose[&"chest"] = Vector3(swing * 0.032, sin(TAU * t + 0.75) * 0.039, 0)
			pose[&"head"] = Vector3(0, -swing * 0.031, 0)
			pose[&"offset"] = Vector3(0, swing * 0.012, 0)
		&"Move", &"Strafe":
			var side := clip == &"Strafe"
			pose[&"chest"] = Vector3(-0.15 if not side else -0.045, swing * 0.08, 0.14 * swing if side else 0.0)
			pose[&"thigh_l"] = Vector3(0.46 * swing, 0, 0.30 * swing if side else -0.09)
			pose[&"thigh_r"] = Vector3(-0.46 * swing, 0, -0.30 * swing if side else 0.09)
			pose[&"calf_l"] = Vector3(-maxf(0.0, swing) * 0.47, 0, 0)
			pose[&"calf_r"] = Vector3(minf(0.0, swing) * 0.47, 0, 0)
			pose[&"upper_arm_l"] = Vector3(-0.22 * swing, 0.08, -0.24)
			pose[&"upper_arm_r"] = Vector3(0.25 * swing, 0, 0.28)
			pose[&"offset"] = Vector3(0, -0.06 + absf(swing) * 0.047, 0)
		&"Draw":
			var pull := sin(t * PI)
			pose[&"chest"] = Vector3(-pull * 0.11, pull * 0.48, 0)
			pose[&"upper_arm_r"] = Vector3(0.85 * pull, -0.55 * pull, 0.45 + 0.80 * pull)
			pose[&"forearm_r"] = Vector3(0.29 + 0.73 * pull, 0, 0)
		&"Charge":
			pose[&"chest"] = Vector3(-0.19, -0.46, swing * 0.04)
			pose[&"upper_arm_r"] = Vector3(-0.78, -0.24, 0.58)
			pose[&"forearm_r"] = Vector3(0.54, 0.04, 0.14)
			pose[&"upper_arm_l"] = Vector3(0.48, 0.32, -0.43)
			pose[&"thigh_l"] = Vector3(0.32, 0, -0.18)
			pose[&"thigh_r"] = Vector3(-0.09, 0, 0.18)
			pose[&"offset"] = Vector3(0, -0.082, 0.04)
		&"Dodge":
			var tuck := sin(t * PI)
			pose[&"hips"] = Vector3(tuck * 0.99, 0.18 * tuck, -0.47 * tuck)
			pose[&"chest"] = Vector3(tuck * 0.53, 0, 0.24 * tuck)
			pose[&"thigh_r"] = Vector3(tuck * 1.02, 0, 0.20)
			pose[&"thigh_l"] = Vector3(tuck * 0.65, 0, -0.25)
			pose[&"calf_l"] = Vector3(-tuck * 0.87, 0, 0)
			pose[&"calf_r"] = Vector3(-tuck * 0.95, 0, 0)
			pose[&"offset"] = Vector3(0.15 * tuck, -0.37 * tuck, -0.14 * tuck)
		&"Guard", &"Parry":
			var kick := sin(t * PI) if clip == &"Parry" else 0.15 + swing * 0.025
			pose[&"chest"] = Vector3(0.095, -0.24 - kick * 0.35, -0.07)
			pose[&"upper_arm_l"] = Vector3(1.02 + kick * 0.44, 0.22, -0.26)
			pose[&"forearm_l"] = Vector3(0.64, -0.16, 0)
			pose[&"upper_arm_r"] = Vector3(0.67 + kick * 0.58, 0.23, 0.38)
			pose[&"forearm_r"] = Vector3(0.38, 0.07, 0.16)
		&"Stun", &"Hitstun", &"GuardBreak":
			var recoil := 0.67 + swing * 0.21 if clip == &"Stun" else sin(t * PI)
			pose[&"chest"] = Vector3(-0.42 * recoil, 0.28 * recoil, 0.12 * recoil)
			pose[&"head"] = Vector3(-0.25 * recoil, swing * 0.19, -0.12 * recoil)
			pose[&"upper_arm_l"] = Vector3(-0.4 * recoil, 0, -0.56)
			pose[&"upper_arm_r"] = Vector3(-0.37 * recoil, 0, 0.58)
			pose[&"offset"] = Vector3(0, -0.071 * recoil, 0.09 * recoil)
		&"Victory":
			var pride := smoothstep(0.0, 0.62, t)
			pose[&"upper_arm_r"] = Vector3(1.61 * pride, 0.42 * pride, 0.48)
			pose[&"forearm_r"] = Vector3(0.40, 0, 0.14)
			pose[&"chest"] = Vector3(-0.15 * pride, -0.2 * pride, 0.03)
			pose[&"head"] = Vector3(-0.18 * pride, 0, 0)
		&"Defeat", &"Dead":
			var fall := smoothstep(0.05, 0.87, t)
			pose[&"hips"] = Vector3((1.40 if clip == &"Dead" else 0.32) * fall, 0.25 * fall, -0.20 * fall)
			pose[&"chest"] = Vector3(0.32 * fall, 0.12, 0)
			pose[&"head"] = Vector3(0.39 * fall, 0.02, -0.20 * fall)
			pose[&"upper_arm_l"] = Vector3(-0.29 * fall, 0, -0.57)
			pose[&"upper_arm_r"] = Vector3(-0.38 * fall, -0.31 * fall, 0.67)
			pose[&"offset"] = Vector3(0, (-0.65 if clip == &"Dead" else -0.27) * fall, 0.14 * fall)
	return pose

func _strike_pose(clip: StringName, t: float, pose: Dictionary) -> void:
	var up := smoothstep(0.0, settings.startup_end, t)
	var swing := smoothstep(settings.startup_end, settings.active_end, t)
	var follow := 1.0 - smoothstep(settings.active_end, 1.0, t)
	var whip := (swing * 2.0 - 1.0) * up * follow
	var raise := (up - swing) * follow
	var vertical := clip in VERTICAL
	var thrust := clip in POINTS
	var spin := clip in SWEEPS
	pose[&"chest"] = Vector3((-0.26 * raise + 0.38 * swing * follow) if vertical else (-0.08 * raise + 0.21 * swing * follow),
		whip * (0.78 if spin else 0.49), whip * 0.14)
	pose[&"hips"] = Vector3(0.11 * swing * follow, whip * 0.33, 0.11 * whip)
	pose[&"head"] = Vector3(0.06 * swing * follow, -whip * 0.29, 0)
	pose[&"upper_arm_r"] = Vector3(-0.80 * raise + (1.86 if vertical else 0.99) * swing * follow + (0.82 * raise if vertical else 0.0),
		whip * (0.72 if not thrust else 0.13), 0.22 + (1.06 if spin else 0.51) * raise)
	pose[&"forearm_r"] = Vector3(0.27 + 0.68 * raise - 0.14 * swing * follow, 0.07, 0.17 * whip)
	pose[&"upper_arm_l"] = Vector3(0.40 + (0.73 if thrust else 0.26) * swing * follow, -0.21 * whip, -0.23)
	pose[&"forearm_l"] = Vector3(0.26 + 0.42 * raise, -0.08, 0.02)
	pose[&"thigh_l"] = Vector3(0.28 * up * follow, 0, -0.13 * up)
	pose[&"thigh_r"] = Vector3(-0.22 * up * follow, 0, 0.13 * up)
	pose[&"offset"] = Vector3(0, -0.10 * raise - 0.045 * swing * follow, -0.075 * swing * follow)
	if clip == &"Shoulder":
		pose[&"upper_arm_r"] = Vector3(1.02 * swing * follow, 0.43, 0.24)
		pose[&"chest"] = Vector3(0.36 * swing * follow, 0.46 * swing * follow, -0.19)
````

## `characters/duelist_kit.gd`

````gdscript
extends Resource

@export var label: String
@export var torso_scale: Vector3
@export var shoulder_scale: Vector3
@export var helmet_variant: int
@export var chest_layers: int
@export var bracer_scale: Vector3
@export var greave_scale: Vector3
@export var has_cape: bool
@export var wide_cape: bool
@export var cape_span: float
@export var tabard_width: float
@export var belt_width: float
````

## `characters/duelist_meshes.gd`

````gdscript
extends RefCounted

static var _rounded: SphereMesh
static var _cube: BoxMesh
static var _gem: PrismMesh
static var _plates: Dictionary = {}
static var _cloth: Dictionary = {}

static func rounded() -> SphereMesh:
	if _rounded == null:
		_rounded = SphereMesh.new()
		_rounded.radius = 0.5
		_rounded.height = 1.0
		_rounded.radial_segments = 12
		_rounded.rings = 5
	return _rounded

static func cube() -> BoxMesh:
	if _cube == null:
		_cube = BoxMesh.new()
	return _cube

static func gem() -> PrismMesh:
	if _gem == null:
		_gem = PrismMesh.new()
		_gem.size = Vector3.ONE
	return _gem

static func plate(kind: StringName) -> ArrayMesh:
	if _plates.has(kind):
		return _plates[kind]
	var points := PackedVector2Array()
	match kind:
		&"chest":
			points = PackedVector2Array([Vector2(-0.5, 0.39), Vector2(-0.34, 0.5), Vector2(0.34, 0.5),
				Vector2(0.50, 0.39), Vector2(0.45, -0.16), Vector2(0.23, -0.36),
				Vector2(0, -0.50), Vector2(-0.23, -0.36), Vector2(-0.45, -0.16)])
		&"shield":
			points = PackedVector2Array([Vector2(-0.50, 0.34), Vector2(-0.36, 0.48), Vector2(0, 0.44),
				Vector2(0.36, 0.48), Vector2(0.50, 0.34), Vector2(0.44, -0.12),
				Vector2(0.24, -0.36), Vector2(0, -0.54), Vector2(-0.24, -0.36), Vector2(-0.44, -0.12)])
		&"diamond":
			points = PackedVector2Array([Vector2(-0.5, 0), Vector2(0, 0.5), Vector2(0.5, 0), Vector2(0, -0.5)])
		_:
			points = PackedVector2Array([Vector2(-0.5, 0.31), Vector2(-0.5, 0.08), Vector2(0, -0.39),
				Vector2(0.5, 0.08), Vector2(0.5, 0.31), Vector2(0, -0.15)])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	if kind == &"chevron":
		var face := Geometry2D.triangulate_polygon(points)
		for i in range(0, face.size(), 3):
			for index in [face[i + 2], face[i + 1], face[i]]:
				surface.add_vertex(Vector3(points[index].x, points[index].y, -0.36))
	else:
		for i in range(points.size()):
			var a := _edge(points[i], 1.0, 0.12)
			var b := _edge(points[(i + 1) % points.size()], 1.0, 0.12)
			var c := _edge(points[i], 0.83, -0.32)
			var d := _edge(points[(i + 1) % points.size()], 0.83, -0.32)
			_triangle(surface, a, d, b)
			_triangle(surface, c, d, a)
			_triangle(surface, d, c, Vector3(0, 0.025, -0.49))
	surface.generate_normals()
	var mesh := surface.commit()
	_plates[kind] = mesh
	return mesh

static func _edge(point: Vector2, gain: float, depth: float) -> Vector3:
	return Vector3(point.x * gain, point.y * gain, depth)

static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)

static func cloth_piece(lower: bool) -> ArrayMesh:
	if _cloth.has(lower):
		return _cloth[lower]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 10
	for i in range(steps):
		var a := i * 2.0 / steps - 1.0
		var b := (i + 1) * 2.0 / steps - 1.0
		var top_a := _fold(a, 0.0, lower)
		var top_b := _fold(b, 0.0, lower)
		var bottom_a := _fold(a, 1.0, lower)
		var bottom_b := _fold(b, 1.0, lower)
		_triangle(surface, top_a, bottom_b, top_b)
		_triangle(surface, top_a, bottom_a, bottom_b)
	surface.generate_normals()
	var mesh := surface.commit()
	_cloth[lower] = mesh
	return mesh

static func _fold(side: float, t: float, lower: bool) -> Vector3:
	var spread := lerpf(0.78 if lower else 0.48, 1.0 if lower else 0.78, t)
	var bend := 0.08 * sin(side * PI * 3.3) + (1.0 - absf(side)) * 0.13
	return Vector3(side * spread * 0.5, -t + (0.08 * absf(side) * t if lower else 0.0), bend)
````

## `characters/duelist_outline.gdshader`

````glsl
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled;

uniform vec4 line_color : source_color = vec4(0.05, 0.10, 0.16, 1.0);
uniform float thickness = 0.008;
uniform float outline_light = 0.0;

void vertex() {
	vec3 world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * world_normal * thickness;
}

void fragment() {
	ALBEDO = line_color.rgb;
	EMISSION = line_color.rgb * outline_light;
	ALPHA = line_color.a;
}
````

## `characters/duelist_palette.gd`

````gdscript
extends Resource

@export var label: String
@export var cloth: Color
@export var cloth_shadow: Color
@export var metal: Color
@export var edge: Color
@export var leather: Color
@export var lining: Color
@export var skin: Color
@export var emblem: Color
@export var enamel: Color
@export var ink: Color
@export_enum("Chevrons", "Diamond") var emblem_shape: int
````

## `characters/duelist_style.gd`

````gdscript
extends Resource

@export var low_band: float
@export var high_band: float
@export var softness: float
@export var shadow_value: float
@export var rim_color: Color
@export var rim_strength: float
@export var metal_gloss: float
@export var line_width: float
@export var line_ink: Color
@export var armor_tint: Color
@export var charge_colors: PackedColorArray
@export var light_color: Color
@export var dark_color: Color
@export var upgrade_trim: int
@export var upgrade_jewel: int
@export var enchant_rank: int
@export var ornament_energy: float
@export var hit_strength: float
@export var hit_decay: float
@export var shadow_size: Vector2
@export var shadow_opacity: float
@export var ground_y: float
@export var foot_limit: float
@export var spring_strength: float
@export var spring_damping: float
````

## `characters/duelist_toon.gdshader`

````glsl
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform vec4 base_tint : source_color = vec4(1.0);
uniform vec4 rim_tint : source_color = vec4(0.64, 0.82, 0.94, 1.0);
uniform vec4 crest_glow : source_color = vec4(0.0);
uniform float low_band = 0.24;
uniform float high_band = 0.64;
uniform float softness = 0.095;
uniform float shadow_value = 0.47;
uniform float rim_power = 0.29;
uniform float metal_grade = 0.0;
uniform float metal_gloss = 0.61;
uniform float hit_flash = 0.0;
uniform float crest_energy = 0.0;

void fragment() {
	float silhouette = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.6);
	float rim = smoothstep(0.30, 0.80, silhouette) * rim_power;
	ALBEDO = mix(base_tint.rgb, vec3(1.0), hit_flash);
	ROUGHNESS = mix(0.85, 0.40, metal_grade);
	EMISSION = rim_tint.rgb * rim * (0.36 + metal_grade * 0.56)
		+ crest_glow.rgb * crest_energy * 0.62 + vec3(hit_flash * 0.31);
}

void light() {
	float lambert = max(0.0, dot(NORMAL, LIGHT));
	float fill = smoothstep(low_band - softness, low_band + softness, lambert);
	float key = smoothstep(high_band - softness, high_band + softness, lambert);
	float ramp = shadow_value + fill * 0.28 + key * 0.25;
	DIFFUSE_LIGHT += LIGHT_COLOR * (0.33 * ramp * ATTENUATION);
	vec3 half_vector = normalize(LIGHT + VIEW);
	float spec = pow(max(0.0, dot(NORMAL, half_vector)), mix(12.0, 42.0, metal_grade));
	float reflection = smoothstep(0.34, 0.75, spec);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * reflection * mix(0.06, metal_gloss * 0.47, metal_grade);
}
````

## `characters/lab/capture.gd`

````gdscript
extends RefCounted

static func save(viewport: Viewport, prefix: String, directory := "user://screenshots") -> String:
	if DisplayServer.get_name() == "headless":
		return ""
	var path := ProjectSettings.globalize_path(directory)
	if DirAccess.make_dir_recursive_absolute(path) != OK and not DirAccess.dir_exists_absolute(path):
		return ""
	await RenderingServer.frame_post_draw
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var output := path.path_join("%s-%s-%03d.png" % [prefix, stamp, Time.get_ticks_msec() % 1000])
	var picture := viewport.get_texture().get_image()
	if picture == null or picture.is_empty() or picture.save_png(output) != OK:
		return ""
	return output
````

## `characters/lab/character_lab.gd`

````gdscript
extends Node3D

const Animator = preload("res://characters/duelist_animator.gd")
const Capture = preload("res://characters/lab/capture.gd")
const FRAME := 1.0 / 60.0
const FOCUS := Vector3(0, 0.96, 0)
const DEFAULT_LOOKS := [&"sword", &"greatsword", &"spear"]

@onready var subject = $Subject
@onready var view: Camera3D = $Orbit
var weapon: OptionButton
var equipment: OptionButton
var palette: OptionButton
var rank: OptionButton
var enchant: OptionButton
var animation: OptionButton
var part: OptionButton
var variant: OptionButton
var _pause_button: Button
var _quality_buttons: Array[CheckBox] = []
var _status: Label
var _rate := 1.0
var _paused := false
var _clock := 0.0
var _yaw := 2.71
var _pitch := 0.13
var _distance := 4.45

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	subject.simulated = false
	subject.set_process(false)
	subject.set_physics_process(false)
	subject.model.studio_ground = true
	_make_ui()
	_choose_look()
	_position_camera()

func _make_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var panel := PanelContainer.new()
	panel.position = Vector2(22, 22)
	panel.custom_minimum_size.x = 312
	canvas.add_child(panel)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.039, 0.068, 0.101, 0.94)
	box.border_color = Color("#576e86")
	box.set_border_width_all(1)
	box.set_corner_radius_all(9)
	box.content_margin_left = 13
	box.content_margin_right = 13
	box.content_margin_top = 10
	box.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", box)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	panel.add_child(rows)
	var title := Label.new()
	title.text = "Character Lab"
	title.add_theme_font_size_override("font_size", 25)
	rows.add_child(title)
	weapon = _choice(rows, "Weapon", ["Sword & Shield", "Greatsword", "Spear"])
	equipment = _choice(rows, "Equipment", ["Match weapon", "Knight", "Heavy guard", "Scout"])
	palette = _choice(rows, "Palette", ["Blue · Chevron", "Red · Diamond"])
	var ranks: Array[String] = []
	for tier in range(subject.combat.rules.tier_damage_gain.size()):
		ranks.append("+%d" % tier)
	rank = _choice(rows, "Upgrade", ranks)
	enchant = _choice(rows, "Enchant", ["None", "Light", "Dark"])
	part = _choice(rows, "Part", ["Torso", "Helmet", "Shoulders", "Chest", "Bracers", "Greaves", "Cape", "Belt"])
	variant = _choice(rows, "Part kit", ["Default", "Knight", "Heavy guard", "Scout", "Hidden"])
	animation = _choice(rows, "Animation", Animator.CLIPS)
	animation.item_selected.connect(func(_index: int): play())
	for widget in [weapon, equipment, palette, rank, enchant, variant]:
		widget.item_selected.connect(func(_index: int): _choose_look())
	part.item_selected.connect(func(index: int): variant.select(subject.model.preview_part_variant(index)))
	var transport := HBoxContainer.new()
	rows.add_child(transport)
	_button(transport, "Play [Space]", play)
	_pause_button = _button(transport, "Pause [P]", toggle_pause)
	_button(transport, "Step [.]", step_frame)
	var speed := HSlider.new()
	speed.min_value = 0.1
	speed.max_value = 1.0
	speed.step = 0.1
	speed.value = 1.0
	speed.tooltip_text = "Playback speed 0.1×–1.0×"
	speed.value_changed.connect(func(value: float): _rate = value)
	rows.add_child(speed)
	var quality := HBoxContainer.new()
	rows.add_child(quality)
	for title_text in ["Outline", "Shadows", "Cloth"]:
		var check := CheckBox.new()
		check.text = title_text
		check.button_pressed = true
		check.toggled.connect(func(_value: bool): _apply_preview_quality())
		quality.add_child(check)
		_quality_buttons.append(check)
	_button(rows, "Save screenshot [F12]", save_screenshot)
	_button(rows, "Open VFX Lab", func(): get_tree().change_scene_to_file("res://effects/lab/vfx_lab.tscn"))
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.text = "1.0×  ·  RMB orbit  ·  Wheel zoom"
	rows.add_child(_status)

func _choice(parent: Control, title: String, items: Array) -> OptionButton:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 88
	row.add_child(label)
	var control := OptionButton.new()
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for item in items:
		control.add_item(str(item))
	row.add_child(control)
	return control

func _button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _choose_look() -> void:
	subject.combat.equip(DEFAULT_LOOKS[weapon.selected])
	subject.combat.tier = rank.selected
	subject.combat.enchant = [&"none", &"light", &"dark"][enchant.selected]
	subject.armament.show_weapon(subject.combat.weapon)
	subject.model.set_cosmetics(subject.combat.weapon.id, palette.selected, equipment.selected, rank.selected, subject.combat.enchant)
	subject.model.preview_part(part.selected, variant.selected)
	_sample(0.0)

func set_preview_quality(outline: bool, shadow: bool, secondary: bool) -> void:
	_quality_buttons[0].set_pressed_no_signal(outline)
	_quality_buttons[1].set_pressed_no_signal(shadow)
	_quality_buttons[2].set_pressed_no_signal(secondary)
	_apply_preview_quality()

func _apply_preview_quality() -> void:
	subject.model.set_cosmetic_quality(_quality_buttons[0].button_pressed, _quality_buttons[1].button_pressed,
		_quality_buttons[2].button_pressed)
	_sample(0.0)

func play() -> void:
	_clock = 0.0
	_sample(0.0)

func toggle_pause() -> void:
	_paused = not _paused
	_pause_button.text = "Resume [P]" if _paused else "Pause [P]"

func step_frame() -> void:
	if not _paused:
		toggle_pause()
	_clock += FRAME
	_sample(FRAME)

func _process(delta: float) -> void:
	if not _paused:
		_clock += delta * _rate
		_sample(delta * _rate)

func _sample(delta: float) -> void:
	var pose_name: StringName = Animator.CLIPS[animation.selected]
	subject.model.preview_animation(pose_name, _clock, delta)
	var charge_level := mini(3, floori(_clock * 3.0)) if pose_name == &"Charge" else -1
	var marker: float = subject.model.animator.phase_marker
	var striking: bool = pose_name in Animator.STRIKES and marker >= Animator.SETTINGS.startup_end and marker < Animator.SETTINGS.active_end
	subject.model.update_surface(delta, charge_level)
	subject.armament.update_glow(subject.combat.weapon, subject.combat.tier, subject.combat.enchant,
		subject.combat.tier >= subject.combat.rules.enchant_tier, charge_level, striking, false, _clock, delta, false)

func save_screenshot() -> void:
	var result := await Capture.save(get_viewport(), "character-lab")
	_status.text = "Saved to screenshots/".path_join(result.get_file()) if not result.is_empty() else "Screenshot unavailable"

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_SPACE: play()
		KEY_P: toggle_pause()
		KEY_PERIOD: step_frame()
		KEY_F12: save_screenshot()
		KEY_ESCAPE: get_tree().change_scene_to_file("res://arena/arena.tscn")
		_: return
	get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_yaw -= event.relative.x * 0.008
		_pitch = clampf(_pitch + event.relative.y * 0.008, -0.06, 1.00)
		_position_camera()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = clampf(_distance + (0.30 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -0.30), 2.0, 8.5)
			_position_camera()

func _position_camera() -> void:
	var toward := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	view.position = FOCUS + toward * _distance + Vector3(-0.24, 0, 0)
	view.look_at(FOCUS + Vector3(-0.24, 0, 0))
	view.h_offset = -_distance * 0.14
````

## `characters/lab/character_lab.tscn`

````ini
[gd_scene load_steps=7 format=3]

[ext_resource type="Script" path="res://characters/lab/character_lab.gd" id="1"]
[ext_resource type="PackedScene" path="res://player/player.tscn" id="2"]

[sub_resource type="CylinderMesh" id="Pedestal"]
top_radius = 1.1
bottom_radius = 1.14
height = 0.19
radial_segments = 48

[sub_resource type="StandardMaterial3D" id="Slate"]
albedo_color = Color(0.105, 0.160, 0.205, 1)
roughness = 0.78

[sub_resource type="Environment" id="Studio"]
background_mode = 1
background_color = Color(0.044, 0.080, 0.121, 1)
ambient_light_source = 3
ambient_light_color = Color(0.67, 0.78, 0.89, 1)
ambient_light_energy = 0.49
tonemap_mode = 3
glow_enabled = true
glow_intensity = 0.46
glow_bloom = 0.08
glow_hdr_threshold = 0.92

[sub_resource type="PlaneMesh" id="Floor"]
size = Vector2(24, 24)

[node name="CharacterLab" type="Node3D"]
script = ExtResource("1")

[node name="WorldEnvironment" type="WorldEnvironment" parent="."]
environment = SubResource("Studio")

[node name="Ground" type="MeshInstance3D" parent="."]
position = Vector3(0, -0.21, 0)
mesh = SubResource("Floor")
material_override = SubResource("Slate")

[node name="Pedestal" type="MeshInstance3D" parent="."]
position = Vector3(0, -0.10, 0)
mesh = SubResource("Pedestal")
material_override = SubResource("Slate")

[node name="Key" type="DirectionalLight3D" parent="."]
rotation_degrees = Vector3(-38, -31, 0)
light_color = Color(1, 0.85, 0.70, 1)
light_energy = 0.74
shadow_enabled = true

[node name="Rim" type="DirectionalLight3D" parent="."]
rotation_degrees = Vector3(-36, 147, 0)
light_color = Color(0.48, 0.73, 1, 1)
light_energy = 0.43

[node name="Subject" parent="." instance=ExtResource("2")]
local_control = false

[node name="Orbit" type="Camera3D" parent="."]
current = true
fov = 35.0
````

## `combat/fighter_combat.gd`

````gdscript
extends Node3D

const Rules = preload("res://combat/fight_rules.gd")
const Attack = preload("res://combat/attack_data.gd")
const Damage = preload("res://combat/damage.gd")
const Weapon = preload("res://weapons/weapon_data.gd")
const WEAPONS := {
	&"sword": preload("res://weapons/data/sword.tres"),
	&"greatsword": preload("res://weapons/data/greatsword.tres"),
	&"spear": preload("res://weapons/data/spear.tres"),
}
enum State {IDLE, MOVE, CHARGE, LIGHT_ATTACK, CHARGE_ATTACK, JUMP_ATTACK, DODGE,
	RUSH_ATTACK, GUARD, PARRY, STUN, HITSTUN, GUARD_BREAK, DEAD, WEAPON_SKILL}
enum Phase {NONE, STARTUP, ACTIVE, RECOVERY}
enum Command {ATTACK_DOWN, ATTACK_UP, DODGE, GUARD_DOWN, GUARD_UP, PARRY, PARRY_UP, JUMP, CANCEL, SHOULDER, SWEEP, EARTH, COLLAPSE}

signal effect(kind: StringName, position: Vector3, heading: Vector3, power: int)
@export var rules: Rules = preload("res://combat/default_rules.tres")
@onready var body := get_parent() as CharacterBody3D

var opponent: Node3D
var weapon: Weapon = WEAPONS[&"sword"]
var skill_cooldowns := PackedFloat32Array()
var knockback := Vector3.ZERO
var _replica := false
var _replicated_armor := false
var _replicated_action: StringName
var _replicated_cue: StringName = &"trail"
var _replicated_phase_fraction := 0.0
var _wave_origin := Vector3.ZERO
var _wave_distance := 0.0
var _block_recovery := 0.0
var tier := 0
var enchant: StringName = &"none"
var state := State.IDLE
var phase := Phase.NONE
var hp: float
var stamina: float
var shield: float
var facing := Vector3.FORWARD
var hold := 0.0
var release_hold := 0.0
var charge_level := 0
var used_level := 0
var elapsed := 0.0
var phase_time := 0.0
var combo := 0
var back_variant := false
var last_input := "-"
var trace := false
var movement_scale := 1.0
var dash_velocity := Vector3.ZERO
var launch_speed := 0.0
var attack_id := 0
var parry_cooldown := 0.0
var parry_cooldown_total := 0.0
var flurry_left := 0.0
var _flurry_rush := false

var _attack: Attack
var _area: Area3D
var _box := BoxShape3D.new()
var _circle := CylinderShape3D.new()
var _collider: CollisionShape3D
var _touched: Dictionary = {}
var _guard_held := false
var _parry_held := false
var _next_combo := false
var _jump_launched := false
var _airborne := false
var _jump_swung := false
var _land_after_hit := false
var _rush_left := 0.0
var _pending_rush := false
var _parry_success := false
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	hp = rules.max_hp
	stamina = rules.max_stamina
	shield = rules.max_shield
	_rng.randomize()
	_area = Area3D.new()
	_area.name = "ActiveHitbox"
	_area.collision_layer = 0
	_area.collision_mask = 2
	_area.monitoring = false
	_area.monitorable = false
	_collider = CollisionShape3D.new()
	_collider.shape = _box
	_area.add_child(_collider)
	add_child(_area)

func tick(commands: Array, intent: Vector3, grounded: bool) -> void:
	var dt := 1.0 / Engine.physics_ticks_per_second
	for i in range(skill_cooldowns.size()):
		skill_cooldowns[i] = maxf(0.0, skill_cooldowns[i] - dt)
	knockback = knockback.move_toward(Vector3.ZERO, rules.knockback_deceleration * dt)
	launch_speed = 0.0
	dash_velocity = Vector3.ZERO
	_rush_left = maxf(_rush_left - dt, 0.0)
	flurry_left = maxf(flurry_left - dt, 0.0)
	parry_cooldown = maxf(parry_cooldown - dt, 0.0)
	elapsed += dt
	phase_time += dt
	for edge in commands:
		_apply(edge[0], edge[1], edge[2], grounded)
	if state == State.CHARGE:
		hold = minf(hold + dt, rules.charge_thresholds[-1])
		var next_level := _level_for(hold)
		if next_level != charge_level:
			charge_level = next_level
			_emit(&"charge_step", charge_level)
			if not weapon.charge_event.is_empty():
				_emit(&"heavy_charge_step", charge_level)
			_print("threshold")
	elif _attack != null:
		_advance_attack()
	elif state == State.DODGE and elapsed >= rules.dodge_duration:
		_rush_left = maxf(rules.rush_window, flurry_left)
		var rush := _pending_rush and stamina >= rush_profile().stamina_cost
		_enter(State.IDLE)
		if rush:
			_rush_left = 0.0
			_start(State.RUSH_ATTACK, rush_profile(), _toward(facing))
	elif state == State.PARRY and elapsed >= rules.parry_window + rules.parry_recovery:
		_enter(State.GUARD if _guard_held and can_guard() else State.IDLE)
	elif (state == State.STUN and elapsed >= rules.stun_duration
			or state == State.HITSTUN and elapsed >= rules.hitstun_duration
			or state == State.GUARD_BREAK and elapsed >= rules.guard_break_duration):
		_enter(State.GUARD if _guard_held and can_guard() else State.IDLE)
	elif _neutral():
		if _guard_held and grounded and can_guard():
			_enter(State.GUARD)
		else:
			state = State.IDLE if intent.is_zero_approx() else State.MOVE
			stamina = minf(stamina + rules.stamina_regen * dt, rules.max_stamina)

	movement_scale = 0.0
	if _neutral():
		movement_scale = 1.0
	elif state == State.CHARGE:
		movement_scale = rules.charge_move_scale
	elif state == State.GUARD:
		movement_scale = rules.guard_move_scale
	elif state == State.DODGE:
		dash_velocity = facing * rules.dodge_speed
	elif _attack != null and (phase == Phase.ACTIVE or state == State.JUMP_ATTACK and _jump_launched and phase == Phase.STARTUP):
		var lunge := _attack.lunge * (rules.flurry_rush_speed_scale if _flurry_rush else 1.0)
		if state == State.JUMP_ATTACK and is_instance_valid(opponent):
			var separation := opponent.global_position - body.global_position
			separation.y = 0.0
			var along := facing.dot(separation)
			var side := separation - facing * along
			if along >= 0.0 and side.length() <= _attack.width * 0.5:
				lunge = minf(lunge, maxf(0.0, along - rules.jump_stop_distance) / dt)
		dash_velocity = facing * lunge

func after_move(grounded: bool) -> void:
	if state == State.JUMP_ATTACK and _jump_launched and phase != Phase.RECOVERY:
		if not grounded:
			_airborne = true
			if not _attack.landing_only and body.velocity.y <= -rules.jump_speed * 0.65 and not _jump_swung:
				_jump_swung = true
				_set_phase(Phase.ACTIVE)
		elif _airborne:
			_set_phase(Phase.ACTIVE)
			_land_after_hit = true
			_emit(_attack.event if _attack.landing_only else &"landing", 3)

func resolve_hits() -> void:
	if phase != Phase.ACTIVE or _attack == null:
		return
	var space := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _collider.shape
	query.transform = _area.global_transform
	query.collision_mask = 2
	query.exclude = [body.get_rid()]
	for result in space.intersect_shape(query):
		var victim := result.collider as Node3D
		if victim == null or _touched.has(victim.get_instance_id()) or not victim.has_node("Combat"):
			continue
		var start := _wave_origin if _attack.geometry == Attack.Geometry.WAVE else body.global_position + Vector3.UP
		var line := PhysicsRayQueryParameters3D.create(start, victim.global_position + Vector3.UP, 1)
		if not space.intersect_ray(line).is_empty():
			continue
		_touched[victim.get_instance_id()] = true
		victim.get_node("Combat").receive(self)
		if phase != Phase.ACTIVE:
			break
	if _land_after_hit:
		_land_after_hit = false
		_set_phase(Phase.RECOVERY)

func receive(attacker: Node3D) -> void:
	if state == State.DEAD:
		return
	var source: Attack = attacker._attack
	if source == null:
		return
	if state == State.DODGE and elapsed <= rules.dodge_invulnerable:
		flurry_left = rules.flurry_window
		_emit(&"evade", 1)
		return
	if source.parryable and state == State.PARRY and elapsed <= rules.parry_window and not _parry_success:
		_parry_success = true
		parry_cooldown_total = rules.parry_success_cooldown
		parry_cooldown = maxf(0.0, parry_cooldown_total - elapsed)
		_emit(&"parry", 3)
		attacker.hp = maxf(0.0, attacker.hp - weapon.parry_counter_damage)
		attacker._enter(State.DEAD if attacker.hp <= 0.0 else State.STUN)
		attacker._emit(&"stun", 2)
		_enter(State.GUARD if _guard_held and can_guard() else State.IDLE)
		return
	var to_attacker: Vector3 = attacker.body.global_position - body.global_position
	to_attacker.y = 0.0
	var forward := to_attacker.normalized()
	var block := state == State.GUARD and facing.dot(forward) >= rules.guard_front_dot
	stamina = maxf(0.0, stamina - source.stamina_damage)
	if block:
		_block_attack(attacker, source, forward)
		return

	var result := Damage.resolve(rules, source.damage, attacker.attack_scale(),
		attacker.state == State.JUMP_ATTACK, attacker.tier, attacker.enchant,
		attacker.hp, hp, _rng.randf())
	hp -= result.x
	attacker.hp = minf(rules.max_hp, attacker.hp + result.y)
	var armored: bool = armor_active() and source.light_impact and not attacker.pierces_armor()
	if hp <= 0.0:
		_enter(State.DEAD)
	elif not armored:
		_enter(State.HITSTUN)
		knockback = -forward * source.knockback_speed
	var cue: StringName = attacker.presentation_cue()
	attacker.effect.emit(StringName("impact/" + str(cue)), body.global_position, -forward, attacker.presentation_power())
	if result.z > 1.0:
		_emit(&"critical", 3 if result.z >= rules.jackpot_multiplier else 2)

func _block_attack(attacker: Node3D, source: Attack, forward: Vector3) -> void:
	_emit(&"guard", 1)
	if source.shove_through_guard:
		knockback = -forward * source.knockback_speed
		attacker.effect.emit(source.event, body.global_position, -forward, 1)
		return
	var raw := Damage.weapon_damage(rules, source.damage, attacker.attack_scale(),
		attacker.state == State.JUMP_ATTACK, attacker.tier)
	stamina = maxf(0.0, stamina - raw * rules.guard_stamina_scale)
	if weapon.has_shield:
		shield = maxf(0.0, shield - raw * rules.shield_damage_scale)
	if (source.force_guard_break or (source.guard_break_with_shield and weapon.has_shield)
			or stamina <= 0.0 or (weapon.has_shield and shield <= 0.0)):
		_enter(State.GUARD_BREAK)
		_emit(&"guard_break", 3)
	if attacker.state == State.RUSH_ATTACK:
		attacker._block_recovery = maxf(source.block_recovery, rules.rush_block_recovery)
		attacker._set_phase(Phase.RECOVERY)
	elif source.block_recovery > 0.0:
		attacker._block_recovery = source.block_recovery
		attacker._set_phase(Phase.RECOVERY)

func pierces_armor() -> bool:
	return (_attack.breaks_armor or _attack.force_guard_break
		or _attack.guard_break_with_shield
		or (_attack.armor_break_charge_level > 0 and used_level >= _attack.armor_break_charge_level)
		or (_flurry_rush and rules.flurry_breaks_armor))

func armor_active() -> bool:
	if _replica:
		return _replicated_armor
	if state == State.CHARGE:
		return _within_window(weapon.charge_armor, hold)
	return _attack != null and phase == Phase.STARTUP and not _jump_launched and _within_window(_attack.startup_armor, phase_time)

func _within_window(windows: PackedVector2Array, time: float) -> bool:
	for window in windows:
		if time >= window.x and time < window.y:
			return true
	return false

func equip(id: StringName) -> bool:
	if not WEAPONS.has(id):
		return false
	weapon = WEAPONS[id]
	skill_cooldowns = PackedFloat32Array()
	skill_cooldowns.resize(weapon.skills.size())
	shield = rules.max_shield if weapon.has_shield else 0.0
	return true

func can_guard() -> bool:
	return weapon.guard_unlock >= 0 and tier >= weapon.guard_unlock and stamina > 0.0 and (not weapon.has_shield or shield > 0.0)

func _light_profiles() -> Array[Attack]:
	return rules.light_attacks if weapon.light_attacks.is_empty() else weapon.light_attacks

func rush_profile() -> Attack:
	return rules.rush if weapon.rush == null else weapon.rush

func action_event() -> StringName:
	if _replica:
		return _replicated_action
	return _attack.event if _attack != null else &""

func _start_skill(index: int, aim: Vector3, grounded: bool) -> void:
	if not grounded or not _neutral() or index >= weapon.skills.size():
		return
	var skill := weapon.skills[index]
	if tier < skill.unlock_tier or skill_cooldowns[index] > 0.00001 or stamina < skill.stamina_cost:
		return
	_start(State.JUMP_ATTACK if skill.landing_only else State.WEAPON_SKILL, skill, aim)
	skill_cooldowns[index] = skill.cooldown

func attack_scale() -> float:
	return rules.charge_damage_scale[used_level - 1] if used_level > 0 else 1.0

func _apply(command: int, move: Vector2, aim: Vector3, grounded: bool) -> void:
	last_input = Command.keys()[command]
	_print("input")
	match command:
		Command.CANCEL:
			_guard_held = false
			_parry_held = false
			if state == State.CHARGE or state == State.GUARD:
				_enter(State.IDLE)
		Command.ATTACK_DOWN:
			if state == State.DODGE:
				_pending_rush = true
			elif _neutral() and grounded:
				if _rush_left > 0.0 and stamina >= rush_profile().stamina_cost:
					_rush_left = 0.0
					_start(State.RUSH_ATTACK, rush_profile(), _toward(aim))
				else:
					_enter(State.CHARGE)
					facing = aim
			elif state == State.LIGHT_ATTACK and phase >= Phase.ACTIVE:
				_next_combo = true
		Command.ATTACK_UP:
			if state == State.CHARGE:
				var held := hold
				var level := _level_for(held)
				var back := tier >= rules.directional_charge_tier and move.y >= rules.back_input_threshold
				if level == 0:
					combo = 0
					_start(State.LIGHT_ATTACK, _light_profiles()[combo], aim)
				else:
					var custom := weapon.charge_back if back else weapon.charge_forward
					var standard := rules.charge_back if back else rules.charge_forward
					_start(State.CHARGE_ATTACK, standard if custom == null else custom, aim, level, back)
				release_hold = held
				_print("release")
		Command.DODGE:
			if (state == State.CHARGE or _neutral() or state == State.GUARD or state == State.PARRY) and grounded and stamina >= rules.dodge_cost:
				_enter(State.DODGE)
				facing = aim
				stamina -= rules.dodge_cost
				_emit(&"dodge", 1)
		Command.GUARD_DOWN:
			_guard_held = true
			if (_neutral() or state == State.CHARGE or state == State.PARRY) and grounded and can_guard():
				_enter(State.GUARD)
				facing = aim
		Command.GUARD_UP:
			_guard_held = false
			if state == State.GUARD:
				_enter(State.IDLE)
		Command.PARRY:
			if _parry_held:
				return
			_parry_held = true
			if parry_cooldown > 0.00001:
				_emit(&"parry_denied", 0)
			elif (_neutral() or state == State.CHARGE or state == State.GUARD) and grounded and weapon.parry_unlock >= 0 and tier >= weapon.parry_unlock:
				_enter(State.PARRY)
				facing = aim
				parry_cooldown_total = rules.parry_miss_cooldown
				parry_cooldown = parry_cooldown_total
				_emit(&"pre/parry", 1)
		Command.PARRY_UP:
			_parry_held = false
		Command.JUMP:
			var profile := rules.jump if weapon.jump == null else weapon.jump
			if (_neutral() or state == State.CHARGE) and grounded and stamina >= profile.stamina_cost:
				_start(State.JUMP_ATTACK, profile, aim)
		Command.SHOULDER, Command.SWEEP, Command.EARTH, Command.COLLAPSE:
			_start_skill(command - Command.SHOULDER, aim, grounded)

func _advance_attack() -> void:
	if state == State.JUMP_ATTACK:
		if phase == Phase.STARTUP and not _jump_launched and phase_time >= _attack.startup:
			_jump_launched = true
			launch_speed = rules.jump_speed
			_emit(&"jump_rise", 1)
		elif phase == Phase.ACTIVE and phase_time >= _attack.active:
			_set_phase(Phase.NONE)
		elif phase == Phase.RECOVERY and phase_time >= (_attack.recovery if _attack.recovery > 0.0 else rules.jump_landing_recovery):
			_enter(State.IDLE)
		return
	if phase == Phase.STARTUP and phase_time >= _attack.startup:
		_set_phase(Phase.ACTIVE)
	elif phase == Phase.ACTIVE:
		if phase_time >= _attack.active:
			_set_phase(Phase.RECOVERY)
		elif _attack.geometry == Attack.Geometry.WAVE:
			_advance_wave()
	elif phase == Phase.RECOVERY:
		if phase_time >= maxf(_attack.recovery, _block_recovery):
			if state == State.LIGHT_ATTACK and _next_combo and weapon.combo_available(combo + 1, tier):
				combo += 1
				_start(State.LIGHT_ATTACK, _light_profiles()[combo], facing)
			else:
				_enter(State.IDLE)

func _advance_wave() -> void:
	var step := minf(_attack.reach - _wave_distance, _attack.wave_speed / Engine.physics_ticks_per_second)
	if step <= 0.0:
		_set_phase(Phase.RECOVERY)
		return
	var from := _wave_origin + facing * _wave_distance
	var to := from + facing * (step + _attack.wave_depth * 0.5)
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1)
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		_set_phase(Phase.RECOVERY)
		return
	_wave_distance += step
	_area.global_position = _wave_origin + facing * _wave_distance

func _start(next: State, profile: Attack, aim: Vector3, level := 0, back := false) -> void:
	if stamina < profile.stamina_cost:
		return
	_enter(next)
	if next != State.LIGHT_ATTACK:
		combo = 0
	stamina -= profile.stamina_cost
	facing = aim
	_attack = profile
	_flurry_rush = next == State.RUSH_ATTACK and flurry_left > 0.0
	if next == State.RUSH_ATTACK:
		flurry_left = 0.0
	used_level = level
	back_variant = back
	attack_id += 1
	_set_phase(Phase.STARTUP)
	_emit(StringName("pre/" + str(presentation_cue())), presentation_power())
	_print("attack")

func _enter(next: State) -> void:
	if state == State.CHARGE:
		_emit(&"charge_end", charge_level)
	hold = 0.0
	release_hold = 0.0
	charge_level = 0
	used_level = 0
	back_variant = false
	_attack = null
	_touched.clear()
	_next_combo = false
	_pending_rush = false
	_jump_launched = false
	_airborne = false
	_jump_swung = false
	_land_after_hit = false
	_parry_success = false
	_block_recovery = 0.0
	_flurry_rush = false
	if next == State.STUN or next == State.HITSTUN or next == State.GUARD_BREAK or next == State.DEAD:
		_rush_left = 0.0
		flurry_left = 0.0
	state = next
	elapsed = 0.0
	_set_phase(Phase.NONE)
	_print("transition")

func _set_phase(next: Phase) -> void:
	var previous := phase
	phase = next
	phase_time = 0.0
	if next == Phase.RECOVERY and previous == Phase.ACTIVE and _attack != null:
		_emit(StringName("after/" + str(presentation_cue())), presentation_power())
		if state == State.RUSH_ATTACK:
			_emit(&"rush_stop", presentation_power())
	_area.monitoring = next == Phase.ACTIVE
	if next == Phase.ACTIVE and previous != Phase.ACTIVE:
		var reach := _attack.reach
		if used_level > 0:
			reach *= rules.charge_reach_scale[used_level - 1]
		global_rotation.y = atan2(-facing.x, -facing.z)
		_collider.shape = _circle if _attack.geometry == Attack.Geometry.RADIAL else _box
		_area.position = Vector3(0, _attack.height * 0.5, 0)
		match _attack.geometry:
			Attack.Geometry.RADIAL:
				_circle.radius = reach
				_circle.height = _attack.height
			Attack.Geometry.WAVE:
				_box.size = Vector3(_attack.width, _attack.height, _attack.wave_depth)
				_wave_origin = _area.global_position
				_wave_distance = _attack.wave_depth * 0.5
				_area.global_position = _wave_origin + facing * _wave_distance
			_:
				_box.size = Vector3(_attack.width, _attack.height, reach)
				_area.position = Vector3(0, 0.90, -reach * 0.5)
		if not _attack.landing_only:
			_emit(presentation_cue(), presentation_power())
	_print("phase")

func presentation_cue() -> StringName:
	if _replica:
		return _replicated_cue
	if _attack != null and not _attack.event.is_empty():
		return _attack.event
	if state == State.CHARGE_ATTACK:
		if weapon.id == &"spear":
			return &"charge_thrust"
		if not weapon.charge_event.is_empty():
			return weapon.charge_event
		if tier >= rules.directional_charge_tier and not back_variant:
			return &"spin"
		return &"charge_release"
	if state == State.JUMP_ATTACK:
		return &"jump_slash"
	if state == State.RUSH_ATTACK:
		return &"flurry" if _flurry_rush else &"rush"
	if state == State.LIGHT_ATTACK and combo >= 2:
		return &"combo_finish"
	if weapon.id == &"spear":
		return &"thrust"
	return weapon.trail_event if not weapon.trail_event.is_empty() else &"trail"

func presentation_power() -> int:
	if _flurry_rush:
		return 3
	return maxi(1, maxi(used_level, combo + 1 if state == State.LIGHT_ATTACK else 1))

func _level_for(seconds: float) -> int:
	var level := 0
	for threshold in rules.charge_thresholds:
		if seconds + 0.00001 >= threshold:
			level += 1
	return level

func _neutral() -> bool:
	return state == State.IDLE or state == State.MOVE

func _toward(fallback: Vector3) -> Vector3:
	if not is_instance_valid(opponent):
		return fallback
	var offset := opponent.global_position - body.global_position
	offset.y = 0.0
	return fallback if offset.is_zero_approx() else offset.normalized()

func _emit(kind: StringName, power: int) -> void:
	effect.emit(kind, body.global_position, facing, power)

func _print(event: String) -> void:
	if trace:
		print("[fight] %s %s state=%s phase=%s hold=%.3f release=%.3f stage=%d edge=%s hitbox=%s back=%s parry_cd=%.3f" % [
			body.name, event, State.keys()[state], Phase.keys()[phase], hold, release_hold, maxi(charge_level, used_level),
			last_input, _area.monitoring, back_variant, parry_cooldown])

func snapshot() -> Array:
	return [state, phase, hp, stamina, shield, facing, hold, maxi(charge_level, used_level),
		elapsed, phase_time, back_variant, last_input, movement_scale, attack_id, tier, enchant, parry_cooldown, parry_cooldown_total, attack_pose_fraction(), release_hold, flurry_left, weapon.id, armor_active(), skill_cooldowns, action_event(), combo, visual_phase_fraction(), presentation_cue()]

func observe(data: Array) -> void:
	_replica = true
	state = data[0]
	phase = data[1]
	hp = data[2]
	stamina = data[3]
	shield = data[4]
	facing = data[5]
	hold = data[6]
	charge_level = data[7]
	used_level = data[7] if state == State.CHARGE_ATTACK else 0
	elapsed = data[8]
	phase_time = data[9]
	back_variant = data[10]
	last_input = data[11]
	movement_scale = data[12]
	attack_id = data[13]
	tier = data[14]
	enchant = data[15]
	parry_cooldown = data[16]
	parry_cooldown_total = data[17]
	_observed_pose = data[18]
	release_hold = data[19]
	flurry_left = data[20]
	weapon = WEAPONS[data[21]]
	_replicated_armor = data[22]
	skill_cooldowns = data[23]
	_replicated_action = data[24]
	combo = data[25]
	_replicated_phase_fraction = data[26]
	_replicated_cue = data[27]

var _observed_pose := 0.0

func attack_pose_fraction() -> float:
	if _attack != null:
		return clampf(phase_time / maxf(_attack.active, 0.001), 0.0, 1.0)
	return _observed_pose

func visual_phase_fraction() -> float:
	if _replica:
		return _replicated_phase_fraction
	if _attack == null:
		return 0.0
	var length := _attack.active
	if phase == Phase.STARTUP:
		length = _attack.startup
	elif phase == Phase.RECOVERY:
		length = maxf(_attack.recovery, _block_recovery)
		if state == State.JUMP_ATTACK and length <= 0.0:
			length = rules.jump_landing_recovery
	return clampf(phase_time / maxf(length, 0.001), 0.0, 1.0)

func finish_round() -> void:
	if state != State.DEAD:
		_enter(State.IDLE)

func reset_fighter(heading: Vector3) -> void:
	_replica = false
	knockback = Vector3.ZERO
	skill_cooldowns.fill(0.0)
	_enter(State.IDLE)
	hp = rules.max_hp
	stamina = rules.max_stamina
	shield = rules.max_shield if weapon.has_shield else 0.0
	_guard_held = false
	_parry_held = false
	_rush_left = 0.0
	combo = 0
	facing = heading
	parry_cooldown = 0.0
	parry_cooldown_total = 0.0
	flurry_left = 0.0
	last_input = "-"
````

## `effects/blade_ribbon.gd`

````gdscript
extends Node3D

const Style = preload("res://effects/ribbon_settings.gd")
const SHADER = preload("res://effects/blade_ribbon.gdshader")
@export var style: Style = preload("res://effects/blade_ribbon.tres")

var _samples: Array[Vector3] = []
var _tips: Array[Vector3] = []
var _times: Array[float] = []
var _core: MeshInstance3D
var _halo: MeshInstance3D
var _weapon: Node3D
var _width := 1.0
var _until := 0.0
var _clock := 0.0

func _ready() -> void:
	_core = _strip(false)
	_halo = _strip(true)

func _strip(glow: bool) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = ImmediateMesh.new()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("grain", style.noise)
	material.set_shader_parameter("halo", 1.0 if glow else 0.0)
	instance.material_override = material
	instance.hide()
	add_child(instance)
	return instance

func begin(weapon: Node3D, core: Color, edge: Color, width: float, strength: float, duration: float) -> void:
	clear()
	_weapon = weapon
	_until = _clock + duration
	_width = width
	for instance in [_core, _halo]:
		var material := instance.material_override as ShaderMaterial
		material.set_shader_parameter("inner_palette", core)
		material.set_shader_parameter("edge_palette", edge)
		material.set_shader_parameter("energy", style.brightness * strength)
		material.set_shader_parameter("opacity", style.opacity)
	_capture()

func tail_only() -> void:
	_weapon = null

func clear() -> void:
	_weapon = null
	_samples.clear()
	_tips.clear()
	_times.clear()
	_core.hide()
	_halo.hide()

func tick(delta: float, quality: int, simple: bool) -> void:
	_clock += delta
	if _clock > _until:
		tail_only()
	if is_instance_valid(_weapon):
		_capture()
	while not _times.is_empty() and (_clock - _times[0] > style.span or _times.size() > style.sample_limit):
		_times.pop_front()
		_samples.pop_front()
		_tips.pop_front()
	var drawable := _times.size() >= 2
	_core.visible = drawable
	_halo.visible = drawable and quality > 0 and not simple
	if drawable:
		_rebuild(_core, style.core_width * _width, style.subdivisions[quality], false)
	if _halo.visible:
		_rebuild(_halo, style.bloom_width * _width, style.subdivisions[quality], true)

func _capture() -> void:
	var base: Vector3 = _weapon.trail_base()
	var tip: Vector3 = _weapon.tip_position()
	if not _tips.is_empty() and tip.distance_to(_tips[-1]) < style.min_sample_distance and base.distance_to(_samples[-1]) < style.min_sample_distance:
		return
	_samples.append(base)
	_tips.append(tip)
	_times.append(_clock)

func _rebuild(instance: MeshInstance3D, width: float, subdivisions: int, glow: bool) -> void:
	var mesh := instance.mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var last := _times.size() - 1
	for i in range(last + 1):
		var sections := subdivisions if i < last else 1
		for j in range(sections):
			var t := j / float(subdivisions)
			var b := _catmull(_samples, i, t)
			var tip := _catmull(_tips, i, t)
			var stamp := lerpf(_times[i], _times[mini(i + 1, last)], t)
			var life := clampf(1.0 - (_clock - stamp) / style.span, 0.0, 1.0)
			var normal := _normal(i, b, tip)
			var center := (b + tip) * 0.5
			var spread := (tip - b) * width * 0.5
			_vertex(mesh, center - spread, Vector2(life, 0.0), normal, life)
			_vertex(mesh, center + spread, Vector2(life, 1.0), normal, life)
	mesh.surface_end()
	if glow and last > 0:
		_smear(mesh, last, width)
	(instance.material_override as ShaderMaterial).set_shader_parameter("clock", _clock)

func _normal(i: int, base: Vector3, tip: Vector3) -> Vector3:
	var next_tip := _tips[mini(i + 1, _tips.size() - 1)]
	var prev_tip := _tips[maxi(i - 1, 0)]
	var normal := (tip - base).cross(next_tip - prev_tip).normalized()
	return Vector3.UP if normal.is_zero_approx() else normal

func _smear(mesh: ImmediateMesh, i: int, width: float) -> void:
	var spacing := _times[i] - _times[i - 1]
	if spacing <= 0.0 or _tips[i].distance_to(_tips[i - 1]) / spacing < style.smear_speed:
		return
	var fade := maxf(0.0, 1.0 - (_clock - _times[i]) / style.span) * style.smear_gain
	var motion := _tips[i] - _tips[i - 1]
	var stop := _tips[i] + motion * width
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_vertex(mesh, _samples[i], Vector2(0.25, 0.0), Vector3.UP, fade)
	_vertex(mesh, _tips[i - 1], Vector2(0.5, 0.7), Vector3.UP, fade)
	_vertex(mesh, stop, Vector2(1.0, 0.45), Vector3.UP, fade)
	mesh.surface_end()

func _catmull(points: Array[Vector3], i: int, t: float) -> Vector3:
	var end := points.size() - 1
	var p0 := points[maxi(0, i - 1)]
	var p1 := points[i]
	var p2 := points[mini(end, i + 1)]
	var p3 := points[mini(end, i + 2)]
	return 0.5 * (2.0 * p1 + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t)

func _vertex(mesh: ImmediateMesh, point: Vector3, uv: Vector2, normal: Vector3, alpha: float) -> void:
	mesh.surface_set_color(Color(1, 1, 1, alpha))
	mesh.surface_set_uv(uv)
	mesh.surface_set_normal(normal)
	mesh.surface_add_vertex(point)

func sample_count() -> int:
	return _samples.size()
````

## `effects/blade_ribbon.gdshader`

````glsl
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D grain : filter_linear, repeat_enable;
uniform vec4 inner_palette : source_color = vec4(0.92, 0.98, 1.0, 1.0);
uniform vec4 edge_palette : source_color = vec4(0.35, 0.73, 1.0, 1.0);
uniform float energy = 2.4;
uniform float opacity = 0.66;
uniform float clock = 0.0;
uniform float halo = 0.0;

void fragment() {
	float age = COLOR.a;
	float across = abs(UV.y * 2.0 - 1.0);
	float white_core = pow(1.0 - across, 3.7);
	float falloff = 1.0 - smoothstep(0.53, 1.0, across);
	float n = texture(grain, vec2(UV.x * 2.2 - clock * 1.15, UV.y * 2.8 + clock * 0.13)).r;
	float dissolve = smoothstep((1.0 - age) * 0.75 - 0.10, (1.0 - age) * 0.75 + 0.16, n);
	float fresnel = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
	float streak = pow(max(0.0, sin(UV.x * 38.0 + n * 5.0 - clock * 14.0)), 15.0);
	vec3 palette = mix(edge_palette.rgb, inner_palette.rgb, white_core);
	EMISSION = palette * energy * (0.79 + 0.32 * n + 0.37 * streak + 0.17 * fresnel);
	ALPHA = min(opacity, pow(age, 1.5) * falloff * dissolve * opacity * mix(1.0, 0.52, halo));
}
````

## `effects/blade_ribbon.tres`

````ini
[gd_resource type="Resource" load_steps=4 format=3]

[ext_resource type="Script" path="res://effects/ribbon_settings.gd" id="1"]

[sub_resource type="FastNoiseLite" id="Grain"]
noise_type = 3
frequency = 0.083
fractal_octaves = 2

[sub_resource type="NoiseTexture2D" id="Noise"]
width = 128
height = 128
seamless = true
noise = SubResource("Grain")

[resource]
script = ExtResource("1")
span = 0.24
sample_limit = 22
subdivisions = PackedInt32Array(1, 2, 3)
min_sample_distance = 0.012
core_width = 0.73
bloom_width = 1.24
smear_speed = 8.5
smear_gain = 0.22
brightness = 2.25
opacity = 0.67
noise = SubResource("Noise")
````

## `effects/duel_effects.gd`

````gdscript
extends Node3D

const Session = preload("res://network/duel_session.gd")
const Preset = preload("res://effects/effect_preset.gd")
const Settings = preload("res://effects/effect_settings.gd")
const Combat = preload("res://combat/fighter_combat.gd")
const GLOW = preload("res://effects/fx_glow.gdshader")
const SURFACE = preload("res://effects/fx_surface.gdshader")
const SCREEN = preload("res://effects/fx_screen.gdshader")
const RING = preload("res://effects/fx_ring.gdshader")
const SMOKE = preload("res://effects/fx_smoke.gdshader")
const Ribbon = preload("res://effects/blade_ribbon.gd")
const RibbonStyle = preload("res://effects/blade_ribbon.tres")
const Impact = preload("res://effects/impact_particles.gd")
const Config = preload("res://effects/fx_pipeline_settings.gd")
const Cue = preload("res://effects/fx_cue.gd")

signal sound_cue(event_id: StringName, point: Vector3, strength: int)

@export var settings: Settings = preload("res://effects/combat_effects.tres")
@export var greatsword_settings: Settings = preload("res://effects/greatsword_effects.tres")
@export var pipeline: Config = preload("res://effects/pipeline.tres")
@export var manual_step := false
@export var view_camera: Camera3D
@onready var duel: Session = $"../Session"

var quality := 2
var simplified := false
var _meshes: Dictionary = {}
var _catalog: Dictionary = {}
var _wave_profiles: Dictionary = {}
var _slots: Array[Dictionary] = []
var _charge: Array[MeshInstance3D] = []
var _lights: Array[OmniLight3D] = []
var _particles: Array[GPUParticles3D] = []
var _tone: AudioStreamPlayer
var _screen: ColorRect
var _screen_material: ShaderMaterial
var _trauma := 0.0
var _zoom := 0.0
var _blur := 0.0
var _flash := 0.0
var _flash_left := 0.0
var _flash_fresh := false
var _chill := 0.0
var _chill_left := 0.0
var _impact_point := Vector3.ZERO
var _light_point := Vector3.ZERO
var _light_left := 0.0
var _light_tint := Color.WHITE
var _base_fov := 52.0
var _cues: Dictionary = {}
var _phase_layers: Dictionary = {}
var _ribbons: Array[Ribbon] = []
var _ribbon_cursor := [0, 0]
var _ribbon_pending := [0.0, 0.0]
var _impact: Impact
var _time := 0.0
var _particle_cursor := 0
var _afterimage_left := [0.0, 0.0]
var _inflow: Array[MeshInstance3D] = []

func _ready() -> void:
	for shape in Preset.Shape.values():
		_meshes[shape] = _geometry(shape)
	for library in [settings, greatsword_settings]:
		for preset in library.presets:
			if not _catalog.has(preset.event):
				_catalog[preset.event] = []
			_catalog[preset.event].append(preset)
	for weapon in Combat.WEAPONS.values():
		for skill in weapon.skills:
			if skill.wave_speed > 0.0:
				_wave_profiles[skill.event] = skill
	for cue in pipeline.cues:
		_cues[cue.id] = cue
	for preset in pipeline.layers:
		if not _phase_layers.has(preset.event):
			_phase_layers[preset.event] = []
		_phase_layers[preset.event].append(preset)
	_impact = Impact.new()
	_impact.config = pipeline
	add_child(_impact)
	for i in range(4):
		var ribbon := Ribbon.new()
		add_child(ribbon)
		_ribbons.append(ribbon)
	if view_camera != null:
		_base_fov = view_camera.fov
	for i in range(settings.mesh_budget[-1]):
		var mesh := _make_mesh(GLOW)
		_slots.append({"mesh": mesh, "preset": null, "age": 0.0, "position": Vector3.ZERO})
	for i in range(2):
		var mesh := _make_mesh(GLOW)
		mesh.mesh = _meshes[Preset.Shape.SWIRL]
		_charge.append(mesh)
		var particles := _make_mesh(GLOW)
		particles.mesh = _meshes[Preset.Shape.SHARDS]
		_inflow.append(particles)
		_particles.append(_make_dust())
	for i in range(settings.light_budget[-1]):
		var light := OmniLight3D.new()
		light.omni_range = settings.stage_light_range
		light.shadow_enabled = false
		light.hide()
		add_child(light)
		_lights.append(light)
	_screen_material = ShaderMaterial.new()
	_screen_material.shader = SCREEN
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_screen = ColorRect.new()
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.material = _screen_material
	_screen.hide()
	layer.add_child(_screen)
	if DisplayServer.get_name() != "headless":
		_tone = AudioStreamPlayer.new()
		_tone.stream = _make_tone()
		_tone.volume_db = -18.0
		add_child(_tone)
	duel.visual.connect(_event)
	duel.first.footstep.connect(_footstep)
	duel.second.footstep.connect(_footstep)
	if manual_step:
		set_process(false)

func _footstep(point: Vector3) -> void:
	sound_cue.emit(&"footstep", point, 1)
	if quality > 0 and not simplified and _on_screen(point):
		_dust(point, Vector3.ZERO, 0.35)

func _event(kind: StringName, point: Vector3, facing: Vector3, power: int, fighter: int, tier: int) -> void:
	var phase := str(kind).get_slice("/", 0)
	if phase == "pre" or phase == "impact" or phase == "after":
		_play_phase(StringName(str(kind).get_slice("/", 1)), phase, point, facing, power, fighter, tier)
		return
	sound_cue.emit(kind, point, power)
	if kind == &"parry_denied":
		if _local_index() == fighter:
			_trauma = maxf(_trauma, settings.denied_shake * 5.0)
			_play_tone(settings.denied_tone)
		return
	if kind == &"charge_step":
		if _local_index() == fighter:
			_play_tone(settings.charge_tone[clampi(power, 0, settings.charge_tone.size() - 1)])
		if power == 3:
			_play_phase(kind, "main", point, facing, power, fighter, tier)
		return
	if kind == &"heavy_charge_step":
		return
	if kind == &"evade":
		var enemy := duel.second if fighter == 0 else duel.first
		var skin := palette(fighter, tier)
		_layer(&"flurry_lines", enemy.global_position, facing, power, tier, skin, kind, 1.0)
		if fighter == _local_index():
			_chill_left = pipeline.flurry_screen_time
			_chill = 1.0
			_impact_point = enemy.global_position + Vector3.UP
	if kind == &"critical" and power >= 3:
		kind = &"jackpot"
	if _cues.has(kind):
		_play_phase(kind, "main", point, facing, power, fighter, tier)
		# Contacts for defensive and ground events occur at the authoritative event.
		if kind in [&"guard", &"parry", &"guard_break", &"landing", &"critical", &"jackpot"]:
			_play_phase(kind, "impact", point, facing, power, fighter, tier)
		elif kind in [&"dodge", &"evade"]:
			_play_phase(kind, "after", point, facing, power, fighter, tier)
		return
	if _phase_layers.has(kind):
		var skin := palette(fighter, tier)
		_layer(kind, point, facing, power, tier, skin, kind, 1.0)
		return
	for preset: Preset in _catalog.get(kind, []):
		if _eligible(preset):
			_spawn(preset, point, facing, power, tier, Color.WHITE, kind)

func play_preview_phase(id: StringName, stage: String, point: Vector3, facing: Vector3, power: int, fighter: int, tier: int) -> void:
	_play_phase(id, stage, point, facing, power, fighter, tier)

func _play_phase(id: StringName, stage: String, point: Vector3, facing: Vector3, power: int, fighter: int, tier: int) -> void:
	var cue: Cue = _cues.get(id)
	if cue == null:
		return
	var pawn := duel.first if fighter == 0 else duel.second
	var skin := palette(fighter, tier)
	sound_cue.emit(StringName(stage + "/" + str(id)), point, power)
	match stage:
		"pre":
			if not simplified:
				_layer(cue.anticipation, pawn.armament.tip_position(), facing, power, tier, skin, id, cue.weight)
		"main":
			_layer(cue.main, point, facing, power, tier, skin, id, cue.weight)
			if cue.ribbon:
				_begin_ribbon(cue, pawn, fighter, power, tier, skin)
			if id == &"flurry" or (manual_step and id == &"evade"):
				_chill = 1.0
				_chill_left = pipeline.flurry_screen_time
				_impact_point = duel.second.global_position + Vector3.UP if fighter == 0 else duel.first.global_position + Vector3.UP
		"impact":
			if cue.impact.is_empty() or not _on_screen(point):
				return
			var contact := point
			if id not in [&"guard", &"parry", &"guard_break", &"landing", &"collapse"]:
				contact -= facing.normalized() * pipeline.contact_offset
			_impact_point = contact + Vector3.UP
			if id not in [&"guard", &"parry", &"guard_break", &"landing", &"critical", &"jackpot"]:
				var defender := duel.second if fighter == 0 else duel.first
				defender.model.hit_flash()
			_layer(cue.impact, contact, facing, power, tier, skin, id, cue.weight)
			_impact.emit_burst(_impact_point, skin, cue.weight, quality, simplified,
				cue.impact == &"hit_ground" or cue.weight >= 1.32)
			if not simplified and settings.light_budget[quality] > 0:
				_light_left = pipeline.light_time
				_light_point = _impact_point
				_light_tint = skin
			var enchant: StringName = duel.effect_loadout(fighter)[1]
			if tier >= pawn.combat.rules.enchant_tier and pipeline.enchant_colors.has(enchant) and not simplified:
				_layer(StringName("enchant_" + str(enchant)), point, facing, power, tier, skin, id, cue.weight)
			if not simplified and not manual_step:
				_layer(cue.aftermath, point, facing, power, tier, skin, id, cue.weight)
		"after":
			if not simplified:
				_layer(cue.aftermath, point, facing, power, tier, skin, id, cue.weight)

func _layer(name: StringName, point: Vector3, facing: Vector3, power: int, tier: int,
		skin: Color, event_id: StringName, weight: float) -> void:
	if name.is_empty() or not _on_screen(point):
		return
	for preset: Preset in _phase_layers.get(name, []):
		if not _eligible(preset):
			continue
		_spawn(preset, point, facing, power, tier, skin, event_id)
		if preset.dust and not preset.follows_wave and preset.delay <= 0.0:
			_dust(point, facing if preset.directional_dust else Vector3.ZERO)
		_trauma = minf(1.0, _trauma + preset.shake * (1.0 + (maxi(power, 1) - 1) * settings.combo_shake_gain) * 3.0)
		_zoom = maxf(_zoom, preset.zoom)
		_blur = maxf(_blur, preset.blur)
		_flash = maxf(_flash, preset.flash)
		if preset.flash > 0.0:
			_flash_left = pipeline.flash_time
			_flash_fresh = true
		if preset.hitstop > 0.0:
			duel.first.visual_hitstop(preset.hitstop * weight, pipeline.impact_slow_rate)
			duel.second.visual_hitstop(preset.hitstop * weight, pipeline.impact_slow_rate)

func _eligible(preset: Preset) -> bool:
	return quality >= preset.minimum_quality and (not simplified or not preset.extra_layer)

func _on_screen(point: Vector3) -> bool:
	var cam := camera()
	var near := point + Vector3.UP
	if cam.global_position.distance_squared_to(near) > pow(pipeline.cull_distance, 2.0) or cam.is_position_behind(near):
		return false
	var visible_size := cam.get_viewport().get_visible_rect().size
	if visible_size.x <= 0.0 or visible_size.y <= 0.0:
		return true
	var uv := cam.unproject_position(near) / visible_size
	var margin := pipeline.view_margin
	return Rect2(Vector2.ONE * -margin, Vector2.ONE * (1.0 + margin * 2.0)).has_point(uv)

func palette(fighter: int, tier: int) -> Color:
	var pawn := duel.first if fighter == 0 else duel.second
	var fight := pawn.combat
	var gear := duel.effect_loadout(fighter)
	if tier >= fight.rules.enchant_tier and pipeline.enchant_colors.has(gear[1]):
		return pipeline.enchant_colors[gear[1]]
	return pipeline.weapon_colors.get(gear[0], Color("#64b6ff"))

func _begin_ribbon(cue: Cue, pawn: Node3D, index: int, power: int, tier: int, skin: Color) -> void:
	_ribbon_cursor[index] = 1 - _ribbon_cursor[index]
	var ribbon := _ribbons[index * 2 + _ribbon_cursor[index]]
	var recent := _ribbons[index * 2 + 1 - _ribbon_cursor[index]]
	recent.tail_only()
	var amp := 1.0 + tier * pipeline.tier_energy + (maxi(power, 1) - 1) * 0.11
	var width := cue.width * (1.0 + tier * pipeline.tier_scale + (maxi(power, 1) - 1) * 0.068)
	ribbon.begin(pawn.armament, Color.WHITE, skin, width,
		minf(amp, pipeline.brightness_cap / RibbonStyle.brightness), cue.active + 0.035)
	_ribbon_pending[index] = 0.10

func _play_tone(tone: float) -> void:
	if _tone != null:
		_tone.pitch_scale = tone
		_tone.play()

func _local_index() -> int:
	return 1 if duel.local == duel.second else 0

func _spawn(preset: Preset, point: Vector3, facing: Vector3, power: int, tier: int, skin: Color, event_id: StringName) -> void:
	for i in range(settings.mesh_budget[quality]):
		var slot := _slots[i]
		var draw: MeshInstance3D = slot.mesh
		if slot.preset != null:
			continue
		var shader := GLOW
		if preset.shape == Preset.Shape.CRACK:
			shader = SURFACE
		elif preset.shape == Preset.Shape.RING:
			shader = RING
		elif preset.shape == Preset.Shape.SMOKE:
			shader = SMOKE
		var material := draw.material_override as ShaderMaterial
		material.shader = shader
		if shader != SURFACE:
			material.set_shader_parameter("grain", RibbonStyle.noise)
		var inner := preset.color
		inner.a = minf(inner.a, settings.alpha_limit)
		material.set_shader_parameter("inner_color", inner)
		material.set_shader_parameter("visibility", 1.0)
		var boost := 1.0
		if shader != SURFACE:
			var outer := preset.accent.lerp(skin, 0.62)
			outer.a = preset.accent.a
			outer.a = minf(outer.a, settings.alpha_limit)
			material.set_shader_parameter("outer_color", outer)
			material.set_shader_parameter("energy", minf(pipeline.brightness_cap, preset.energy + tier * settings.tier_energy_gain))
		if shader == RING:
			material.set_shader_parameter("thickness", preset.ring_width)
		if preset.shape == Preset.Shape.RIBBON:
			boost += tier * settings.tier_width_gain + maxf(0.0, power - 1) * 0.06
		slot.preset = preset
		slot.age = -preset.delay
		slot.fresh = preset.delay <= 0.0 and preset.duration <= pipeline.flash_time + 0.001
		slot.point = point
		slot.boost = boost
		draw.mesh = _meshes[preset.shape]
		var height := point.y if preset.shape != Preset.Shape.CRACK else -0.04
		draw.rotation = Vector3(preset.tilt, 0, 0)
		draw.rotation.y = atan2(-facing.x, -facing.z) + preset.yaw_offset
		draw.position = Vector3(point.x, height, point.z) + Basis(Vector3.UP, draw.rotation.y) * preset.offset
		slot.origin = draw.position
		slot.heading = facing
		slot.travel = 0.0
		slot.last_dust = 0.0
		if preset.follows_wave and _wave_profiles.has(event_id):
			var attack = _wave_profiles[event_id]
			slot.travel = attack.reach
			slot.speed = attack.wave_speed
			var probe := point + Vector3.UP * 0.46
			var ray := PhysicsRayQueryParameters3D.create(probe, probe + facing * attack.reach, 1)
			var boundary := get_world_3d().direct_space_state.intersect_ray(ray)
			if not boundary.is_empty():
				slot.travel = maxf(0.0, probe.distance_to(boundary.position) - attack.wave_depth * 0.5)
		if preset.event == &"jump_slash":
			draw.rotation.z = 0.88
		draw.scale = preset.stretch * preset.size * boost
		draw.visible = preset.delay <= 0.0
		return

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	_time += delta
	var fade := exp(-settings.camera_decay * delta)
	_trauma = maxf(0.0, _trauma - pipeline.camera_trauma_decay * delta)
	_zoom *= fade
	_blur *= fade
	if _flash_fresh:
		_flash_fresh = false
	else:
		_flash_left = maxf(0.0, _flash_left - delta)
	if _flash_left <= 0.0:
		_flash = 0.0
	_chill_left = maxf(0.0, _chill_left - delta)
	if _chill_left <= 0.0:
		_chill *= fade
	_light_left = maxf(0.0, _light_left - delta)

	for i in range(_slots.size()):
		var slot := _slots[i]
		var draw: MeshInstance3D = slot.mesh
		var preset: Preset = slot.preset
		if preset == null:
			continue
		if slot.fresh:
			slot.fresh = false
		else:
			slot.age += delta
		if slot.age < 0.0:
			continue
		var life: float = clampf(slot.age / preset.duration, 0.0, 1.0)
		if life >= 1.0 or i >= settings.mesh_budget[quality] or not _eligible(preset):
			draw.hide()
			slot.preset = null
			continue
		if not draw.visible and preset.dust and not preset.follows_wave:
			_dust(slot.point, slot.heading if preset.directional_dust else Vector3.ZERO)
		draw.show()
		var material := draw.material_override as ShaderMaterial
		material.set_shader_parameter("visibility", pow(1.0 - life, 1.12))
		if preset.shape != Preset.Shape.CRACK:
			material.set_shader_parameter("clock", _time)
		draw.scale = preset.stretch * lerpf(preset.size, preset.end_size, life) * slot.boost
		if preset.follows_wave:
			var distance := minf(slot.travel, slot.age * slot.speed)
			draw.position = slot.origin + slot.heading * distance
			if preset.dust and distance < slot.travel and slot.age - slot.last_dust >= settings.wave_dust_interval:
				_dust(draw.global_position, slot.heading if preset.directional_dust else Vector3.ZERO)
				slot.last_dust = slot.age
		elif not preset.drift.is_zero_approx():
			draw.position = slot.origin + preset.drift * life
		if preset.shape in [Preset.Shape.STAR, Preset.Shape.RAYS, Preset.Shape.SHARDS, Preset.Shape.SMOKE]:
			var eye := camera().global_position
			if draw.global_position.distance_squared_to(eye) > 0.001:
				draw.look_at(eye)
				if preset.event == &"stun_star":
					draw.rotate_object_local(Vector3.BACK, life * TAU)
					draw.position = slot.origin + Vector3(cos(life * TAU), 0.22 * sin(life * TAU), sin(life * TAU)) * 0.20

	if not manual_step:
		var fighters := [duel.first, duel.second]
		for i in range(fighters.size()):
			_ribbon_pending[i] = maxf(0.0, float(_ribbon_pending[i]) - delta)
			if _ribbon_pending[i] <= 0.0 and fighters[i].combat.phase != Combat.Phase.ACTIVE:
				_ribbons[i * 2 + _ribbon_cursor[i]].tail_only()
	for ribbon in _ribbons:
		ribbon.tick(delta, quality, simplified)
	_impact.advance(delta)
	_update_weapon_glow(delta)
	_update_afterimages(delta)
	_apply_camera()

func _apply_camera() -> void:
	var quality_gain := 0.32 if simplified else 1.0
	var shake := _trauma * _trauma * quality_gain
	var impulse := Vector3(
		sin(_time * 113.0) * pipeline.camera_shake.x * shake,
		cos(_time * 91.0) * pipeline.camera_shake.y * shake,
		_zoom * quality_gain)
	var cam := camera()
	if manual_step:
		cam.h_offset = impulse.x
		cam.v_offset = impulse.y
		cam.fov = _base_fov - impulse.z
	else:
		duel.local.view_impulse = impulse
		duel.local.view_push = pipeline.camera_push * shake
	var amount := maxf(_flash, maxf(_blur, maxf(shake, _chill)))
	_screen.visible = amount * quality_gain > 0.010
	if _screen.visible:
		var size := cam.get_viewport().get_visible_rect().size
		var center := Vector2(0.5, 0.5)
		if not cam.is_position_behind(_impact_point) and size.x > 0.0 and size.y > 0.0:
			center = (cam.unproject_position(_impact_point) / size).clamp(Vector2.ZERO, Vector2.ONE)
		_screen_material.set_shader_parameter("center_uv", center)
		_screen_material.set_shader_parameter("flash", minf(settings.max_flash, _flash * quality_gain))
		_screen_material.set_shader_parameter("blur", minf(settings.max_blur, (_blur + _chill * 0.041) * quality_gain))
		_screen_material.set_shader_parameter("chroma", shake * 0.19)
		_screen_material.set_shader_parameter("vignette", clampf(shake * 0.19 + _chill * 0.09, 0.0, 0.26))
		_screen_material.set_shader_parameter("punch", shake * 0.53)
		_screen_material.set_shader_parameter("chill", _chill * quality_gain)

func camera() -> Camera3D:
	return view_camera if is_instance_valid(view_camera) else duel.local.camera

func debug_counts() -> Vector2i:
	var count := Vector2i(_impact.particle_count(), 0)
	for particles in _particles:
		if particles.emitting and particles.visible:
			count.x += particles.amount
	for light in _lights:
		if light.visible:
			count.y += 1
	return count

func preview_particle_speed(speed: float) -> void:
	_impact.playback_speed(speed)
	for particles in _particles:
		particles.speed_scale = speed

func pulse_particles(seconds: float) -> void:
	_impact.pulse(seconds)
	for particles in _particles:
		particles.request_particles_process(seconds)

func preview_events() -> Array:
	return _cues.keys()

func preview_cue(id: StringName) -> Cue:
	return _cues.get(id)

func preview_clear() -> void:
	for slot in _slots:
		slot.mesh.hide()
		slot.preset = null
	for ribbon in _ribbons:
		ribbon.clear()
	for particles in _particles:
		particles.emitting = false
		particles.hide()
	_impact.clear()
	_trauma = 0.0
	_zoom = 0.0
	_blur = 0.0
	_flash = 0.0
	_chill = 0.0
	_light_left = 0.0

func preview_pick_surface(color: Color) -> void:
	_impact.surface_color = color

func ribbon_sample_count() -> int:
	var total := 0
	for ribbon in _ribbons:
		total += ribbon.sample_count()
	return total

func preview_event(kind: StringName, actor := 0, power := 2) -> void:
	var fighter := duel.first if actor == 0 else duel.second
	_event(kind, fighter.global_position, fighter.combat.facing, power, actor, fighter.combat.tier)

func _update_weapon_glow(delta: float) -> void:
	var fighters := [duel.first, duel.second]
	var brightest := -1
	var brightest_energy := -1.0
	for i in range(fighters.size()):
		var fighter = fighters[i]
		var fight = fighter.combat
		var weapon = fighter.armament
		var glow = weapon.settings
		var charge_rank: int = fight.charge_level if fight.state == Combat.State.CHARGE else -1
		var striking: bool = fight.phase == Combat.Phase.ACTIVE
		var armored: bool = fight.armor_active()
		weapon.update_glow(fight.weapon, fight.tier, fight.enchant, fight.tier >= fight.rules.enchant_tier,
			charge_rank, striking, armored, _time + i, delta, simplified)
		fighter.model.set_armor_outline(armored, glow, simplified)
		if manual_step:
			fighter.model.update_surface(delta, charge_rank)

		var draw := _charge[i]
		draw.visible = charge_rank >= 0
		var inflow := _inflow[i]
		inflow.visible = draw.visible and not simplified and quality > 0
		if draw.visible:
			draw.global_position = weapon.tip_position()
			draw.rotation = Vector3(_time * 2.8, _time * 6.5, i * PI)
			draw.scale = Vector3.ONE * settings.charge_size[charge_rank] * (0.78 if simplified else 1.0)
			var material := draw.material_override as ShaderMaterial
			material.set_shader_parameter("inner_color", Color.WHITE)
			material.set_shader_parameter("outer_color", weapon.light_tint)
			material.set_shader_parameter("energy", glow.charge_energy[charge_rank])
			material.set_shader_parameter("visibility", 0.70)
			material.set_shader_parameter("clock", _time)
			if inflow.visible:
				var contraction := 1.0 - fposmod(_time * pipeline.charge_inflow_speed, 1.0)
				inflow.global_position = draw.global_position
				inflow.rotation = Vector3(_time * 4.0, _time * 7.1, -_time * 3.1)
				inflow.scale = Vector3.ONE * (0.06 + contraction * pipeline.charge_inflow_radius)
				var motes := inflow.material_override as ShaderMaterial
				motes.set_shader_parameter("inner_color", Color.WHITE)
				motes.set_shader_parameter("outer_color", weapon.light_tint)
				motes.set_shader_parameter("energy", glow.charge_energy[charge_rank])
				motes.set_shader_parameter("visibility", 0.36)
				motes.set_shader_parameter("clock", _time)
		if weapon.light_energy > brightest_energy:
			brightest = i
			brightest_energy = weapon.light_energy

	for index in range(_lights.size()):
		var light := _lights[index]
		var enabled := index < settings.light_budget[quality] and not simplified and brightest >= 0
		light.visible = enabled
		if enabled and index == 0 and _light_left > 0.0:
			light.global_position = _light_point
			light.light_color = _light_tint
			light.omni_range = pipeline.light_range
			light.light_energy = pipeline.light_energy * _light_left / pipeline.light_time
		elif enabled:
			var weapon = fighters[brightest].armament
			light.omni_range = settings.stage_light_range
			var fighter = fighters[brightest]
			var full: bool = fighter.combat.state == Combat.State.CHARGE and fighter.combat.charge_level >= 3
			light.global_position = fighter.global_position + Vector3.UP if full else weapon.tip_position().lerp(fighter.socket.global_position, 0.45)
			light.light_color = weapon.light_tint
			light.light_energy = minf(1.12, weapon.light_energy * 1.48) if full else weapon.light_energy
			brightest = 1 - brightest

func _update_afterimages(delta: float) -> void:
	var fighters := [duel.first, duel.second]
	for i in range(fighters.size()):
		var fighter = fighters[i]
		if fighter.combat.state != Combat.State.JUMP_ATTACK or fighter.combat.phase != Combat.Phase.STARTUP:
			_afterimage_left[i] = 0.0
			continue
		if fighter.global_position.y <= 0.18:
			continue
		_afterimage_left[i] -= delta
		if _afterimage_left[i] <= 0.0:
			_afterimage_left[i] = settings.afterimage_interval
			_event(&"jump_afterimage", fighter.global_position, fighter.combat.facing, 1, i, fighter.combat.tier)

func _make_mesh(shader: Shader) -> MeshInstance3D:
	var draw := MeshInstance3D.new()
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("grain", RibbonStyle.noise)
	draw.material_override = material
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	draw.hide()
	add_child(draw)
	return draw

func _make_dust() -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.emitting = false
	particles.one_shot = true
	particles.lifetime = settings.dust_lifetime
	particles.explosiveness = 1.0
	var physics := ParticleProcessMaterial.new()
	physics.direction = Vector3.UP
	physics.spread = settings.dust_spread
	physics.initial_velocity_min = settings.dust_speed.x
	physics.initial_velocity_max = settings.dust_speed.y
	physics.gravity = Vector3.DOWN * settings.dust_gravity
	particles.process_material = physics
	var piece := BoxMesh.new()
	piece.size = Vector3(0.06, 0.045, 0.055)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = Color(0.38, 0.26, 0.16, 0.58)
	material.emission_enabled = true
	material.emission = Color("#a17746")
	material.emission_energy_multiplier = 1.2
	piece.material = material
	particles.draw_pass_1 = piece
	add_child(particles)
	return particles

func _dust(point: Vector3, direction := Vector3.ZERO, gain := 1.0) -> void:
	if simplified or settings.dust_budget[quality] == 0:
		return
	var particles := _particles[_particle_cursor]
	_particle_cursor = (_particle_cursor + 1) % _particles.size()
	particles.amount = maxi(1, roundi(settings.dust_budget[quality] * gain))
	var motion := particles.process_material as ParticleProcessMaterial
	motion.direction = (Vector3.UP + direction).normalized()
	particles.global_position = point + Vector3.UP * 0.06
	particles.show()
	particles.restart()
	particles.emitting = true

func _geometry(shape: int) -> Mesh:
	if shape == Preset.Shape.RING:
		var disc := QuadMesh.new()
		disc.orientation = PlaneMesh.FACE_Y
		disc.size = Vector2(2.0, 2.0)
		return disc
	if shape == Preset.Shape.SMOKE:
		var cloud := QuadMesh.new()
		cloud.size = Vector2(1.35, 1.43)
		return cloud
	if shape == Preset.Shape.AFTERIMAGE:
		return _ghost_geometry()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match shape:
		Preset.Shape.LINE:
			for side in [-1.0, 1.0]:
				_vertex(surface, Vector3.ZERO, 0.0, 0.9)
				_vertex(surface, Vector3(side * 0.51, 0, -0.26), 1.0, 0.0)
				_vertex(surface, Vector3(0, 0, -1.0), 0.0, 0.33)
		Preset.Shape.RIBBON, Preset.Shape.RING, Preset.Shape.SWIRL:
			var ribbon := shape == Preset.Shape.RIBBON
			var swirl := shape == Preset.Shape.SWIRL
			var arc := 3.7 if ribbon else TAU
			var repeats := 3 if swirl else 1
			for layer in range(repeats):
				for i in range(40):
					var a := float(i) / 40.0
					var b := float(i + 1) / 40.0
					var fade_a := maxf(0.0, sin(a * PI)) if ribbon else 1.0
					var fade_b := maxf(0.0, sin(b * PI)) if ribbon else 1.0
					var width := 0.34 if ribbon else 0.085
					var radius := 0.93 if not swirl else 0.65 + layer * 0.12
					var y := (layer - 1) * 0.35 if swirl else 0.0
					var oa := _polar(a * arc - arc * 0.5, radius, y)
					var ob := _polar(b * arc - arc * 0.5, radius, y)
					var ia := _polar(a * arc - arc * 0.5, radius - width * fade_a, y)
					var ib := _polar(b * arc - arc * 0.5, radius - width * fade_b, y)
					_vertex(surface, oa, 1.0, fade_a * 0.40)
					_vertex(surface, ia, 0.0, fade_a * 0.88)
					_vertex(surface, ob, 1.0, fade_b * 0.40)
					_vertex(surface, ob, 1.0, fade_b * 0.40)
					_vertex(surface, ia, 0.0, fade_a * 0.88)
					_vertex(surface, ib, 0.0, fade_b * 0.88)
		_:
			var count := 4 if shape == Preset.Shape.STAR else 14
			for i in range(count):
				var angle := TAU * i / float(count)
				var axis := Vector2.from_angle(angle)
				var tangent := Vector2(-axis.y, axis.x)
				var radius := 0.65 + 0.35 * sin(i * 2.4) if count > 4 else 1.0
				var ground := shape == Preset.Shape.CRACK
				var width := 0.12 if shape == Preset.Shape.STAR else 0.035
				var start := 0.12 if shape != Preset.Shape.SHARDS else 0.32
				_vertex(surface, _plane(axis * start + tangent * width, ground), 0.0, 0.92)
				_vertex(surface, _plane(axis * start - tangent * width, ground), 0.0, 0.92)
				_vertex(surface, _plane(axis * radius + tangent * 0.075, ground), 1.0, 0.34 if ground else 0.0)
	surface.generate_normals()
	return surface.commit()

func _ghost_geometry() -> ArrayMesh:
	var shape := SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frame := [
		[Vector3(0.50, 0.61, 0.31), Vector3(0, 0.14, 0)],
		[Vector3(0.34, 0.32, 0.32), Vector3(0, 0.64, 0)],
		[Vector3(0.17, 0.45, 0.25), Vector3(-0.34, 0.05, 0)],
		[Vector3(0.17, 0.45, 0.25), Vector3(0.34, 0.05, 0)],
		[Vector3(0.19, 0.62, 0.26), Vector3(-0.15, -0.48, 0)],
		[Vector3(0.19, 0.62, 0.26), Vector3(0.15, -0.48, 0)],
	]
	for piece in frame:
		var box := BoxMesh.new()
		box.size = piece[0]
		shape.append_from(box, 0, Transform3D(Basis.IDENTITY, piece[1]))
	return shape.commit()

func _polar(angle: float, radius: float, y: float) -> Vector3:
	return Vector3(sin(angle) * radius, y, -cos(angle) * radius)

func _plane(point: Vector2, ground: bool) -> Vector3:
	return Vector3(point.x, 0, point.y) if ground else Vector3(point.x, point.y, 0)

func _vertex(surface: SurfaceTool, point: Vector3, edge: float, alpha: float) -> void:
	surface.set_color(Color(edge, 0, 0, alpha))
	surface.set_uv(Vector2(point.x, point.y + point.z) * 0.5 + Vector2(0.5, 0.5))
	surface.add_vertex(point)

func _make_tone() -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var samples := PackedByteArray()
	samples.resize(0.21 * wav.mix_rate * 2)
	for i in range(samples.size() / 2):
		var sample_time := i / float(wav.mix_rate)
		var envelope := minf(1.0, sample_time * 350.0) * exp(-sample_time * 25.0)
		var value := sin(sample_time * TAU * 770) + 0.22 * sin(sample_time * TAU * 1230)
		samples.encode_s16(i * 2, int(value * envelope * 12800.0))
	wav.data = samples
	return wav
````

## `effects/effect_preset.gd`

````gdscript
extends Resource

enum Shape {RIBBON, RING, STAR, RAYS, SHARDS, CRACK, SWIRL, AFTERIMAGE, LINE, SMOKE}
@export var event: StringName
@export var shape: Shape
@export var color: Color = Color.WHITE
@export var accent: Color = Color.WHITE
@export var energy := 1.6
@export var duration := 0.26
@export var size := 1.0
@export var end_size := 1.2
@export var offset := Vector3.ZERO
@export var yaw_offset := 0.0
@export var minimum_quality := 0
@export var extra_layer := false
@export var shake := 0.0
@export var hitstop := 0.0
@export var zoom := 0.0
@export var flash := 0.0
@export var blur := 0.0

@export var stretch := Vector3.ONE
@export var follows_wave := false
@export var dust := false
@export var directional_dust := false
@export var delay: float
@export var tilt: float
@export var ring_width: float = 0.11
@export var drift: Vector3
````

## `effects/fx_cue.gd`

````gdscript
extends Resource

enum Motion {SLASH, SPIN, VERTICAL, THRUST, DASH, STATIC, CHARGE}

@export var id: StringName
@export var label: String
@export var motion: Motion
@export var anticipation: StringName
@export var main: StringName
@export var impact: StringName
@export var aftermath: StringName
@export var windup: float
@export var active: float
@export var contact_time: float
@export var ribbon: bool
@export var width: float = 1.0
@export var weight: float = 1.0
@export var preview_power: int = 1
@export var preview_weapon: StringName = &"sword"
````

## `effects/fx_glow.gdshader`

````glsl
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 inner_color : source_color = vec4(1.0);
uniform vec4 outer_color : source_color = vec4(0.3, 0.65, 1.0, 1.0);
uniform float energy = 1.5;
uniform float visibility = 1.0;
uniform sampler2D grain : filter_linear, repeat_enable;
uniform float clock = 0.0;

void fragment() {
	vec4 tint = mix(inner_color, outer_color, COLOR.r);
	ALBEDO = tint.rgb * 0.14;
	float n = texture(grain, UV * 2.1 + vec2(clock * 0.65, -clock * 0.14)).r;
	EMISSION = tint.rgb * energy * (0.75 + 0.49 * n);
	ALPHA = tint.a * visibility * COLOR.a * (0.78 + 0.22 * n);
}
````

## `effects/fx_pipeline_settings.gd`

````gdscript
extends Resource

const Cue = preload("res://effects/fx_cue.gd")
const Preset = preload("res://effects/effect_preset.gd")

@export var cues: Array[Cue]
@export var layers: Array[Preset]
@export var weapon_colors: Dictionary[StringName, Color]
@export var enchant_colors: Dictionary[StringName, Color]
@export var tier_scale: float
@export var tier_energy: float
@export var brightness_cap: float
@export var camera_trauma_decay: float
@export var camera_shake: Vector2
@export var camera_push: float
@export var flash_time: float
@export var light_time: float
@export var light_energy: float
@export var light_range: float
@export var cull_distance: float
@export var view_margin: float
@export var impact_particle_counts: PackedInt32Array
@export var impact_emitter_limit: int
@export var rock_counts: PackedInt32Array
@export var rock_limit: int
@export var spark_lifetime: float
@export var spark_velocity: Vector2
@export var spark_drag: float
@export var spark_gravity: float
@export var rock_lifetime: float
@export var rock_gravity: float
@export var stone_tint: Color
@export var dark_dust_tint: Color
@export var impact_slow_rate: float
@export var charge_inflow_speed: float
@export var charge_inflow_radius: float
@export var flurry_screen_time: float
@export var contact_offset: float
````

## `effects/fx_ring.gdshader`

````glsl
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D grain : filter_linear, repeat_enable;
uniform vec4 inner_color : source_color = vec4(1.0);
uniform vec4 outer_color : source_color = vec4(0.34, 0.72, 1.0, 1.0);
uniform float visibility = 1.0;
uniform float energy = 2.0;
uniform float thickness = 0.13;
uniform float clock = 0.0;

void fragment() {
	vec2 center = UV * 2.0 - vec2(1.0);
	float r = length(center);
	float noise = texture(grain, UV * 3.0 + vec2(clock * 0.6, 0.0)).r;
	float band = abs(r - 0.83 + (noise - 0.5) * 0.038);
	float feather = 1.0 - smoothstep(thickness * 0.16, thickness, band);
	float bright = 1.0 - smoothstep(0.0, thickness * 0.47, band);
	EMISSION = mix(outer_color.rgb, inner_color.rgb, bright) * energy * (0.77 + noise * 0.52);
	ALPHA = feather * visibility * mix(outer_color.a, inner_color.a, bright);
}
````

## `effects/fx_screen.gdshader`

````glsl
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 center_uv = vec2(0.5);
uniform float flash = 0.0;
uniform float blur = 0.0;
uniform float chroma = 0.0;
uniform float vignette = 0.0;
uniform float punch = 0.0;
uniform float chill = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 offset = uv - center_uv;
	vec2 ray = offset * blur;
	vec3 original = texture(screen_texture, uv).rgb;
	vec3 rad = (texture(screen_texture, uv - ray).rgb + texture(screen_texture, uv + ray * 0.45).rgb) * 0.5;
	vec2 split = offset * chroma * 0.045;
	vec3 displaced = vec3(texture(screen_texture, uv + split).r, original.g, texture(screen_texture, uv - split).b);
	vec3 result = mix(original, rad, min(0.52, length(ray) * 8.0));
	result += displaced - original;
	float luma = dot(result, vec3(0.2126, 0.7152, 0.0722));
	result = mix(vec3(luma), result, 1.0 + 0.27 * punch - 0.48 * chill);
	result = (result - vec3(0.5)) * (1.0 + 0.14 * punch) + vec3(0.5);
	result = mix(result, result * vec3(0.67, 0.89, 1.22), chill * 0.55);
	float frame = smoothstep(0.28, 0.77, length((uv - vec2(0.5)) * vec2(1.12, 0.86)));
	result *= 1.0 - frame * vignette;
	float local_flash = exp(-4.0 * dot(offset, offset)) * flash;
	COLOR = vec4(mix(result, vec3(0.92, 0.97, 1.0), local_flash), 1.0);
}
````

## `effects/fx_smoke.gdshader`

````glsl
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D grain : filter_linear, repeat_enable;
uniform vec4 inner_color : source_color = vec4(0.42, 0.19, 0.65, 1.0);
uniform vec4 outer_color : source_color = vec4(0.13, 0.07, 0.23, 1.0);
uniform float clock = 0.0;
uniform float visibility = 1.0;
uniform float energy = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = texture(grain, UV * 1.7 - vec2(clock * 0.13, clock * 0.54)).r;
	float m = texture(grain, UV * 3.2 + vec2(clock * 0.19, -clock * 0.27)).r;
	float edge = clamp(1.0 - length(p), 0.0, 1.0);
	float density = smoothstep(0.22, 0.73, n * 0.64 + m * 0.36) * pow(edge, 0.78);
	vec3 tint = mix(outer_color.rgb * 0.40, inner_color.rgb, density);
	ALBEDO = tint;
	EMISSION = tint * energy * density;
	ALPHA = min(0.38, density * visibility * inner_color.a * 0.87);
}
````

## `effects/impact_particles.gd`

````gdscript
extends Node3D

const Configuration = preload("res://effects/fx_pipeline_settings.gd")
const SPARK = preload("res://effects/impact_sparks.gdshader")
const FLOOR := -0.035

var config: Configuration
var surface_color: Color
var _emitters: Array[Dictionary] = []
var _rocks: Array[Dictionary] = []
var _random := RandomNumberGenerator.new()
var _speed := 1.0

func _ready() -> void:
	surface_color = config.stone_tint
	_random.seed = 1027
	for i in range(config.impact_emitter_limit):
		_add_emitter()
	var poly := PrismMesh.new()
	poly.size = Vector3(0.095, 0.088, 0.077)
	for i in range(config.rock_limit):
		var mesh := MeshInstance3D.new()
		mesh.mesh = poly
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.roughness = 0.89
		mesh.material_override = material
		mesh.hide()
		add_child(mesh)
		_rocks.append({"node": mesh, "left": 0.0})

func _add_emitter() -> void:
	var particles := GPUParticles3D.new()
	particles.emitting = false
	particles.one_shot = true
	particles.lifetime = config.spark_lifetime
	particles.explosiveness = 0.98
	particles.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 4, 6))
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3.UP
	process.spread = 150.0
	process.initial_velocity_min = config.spark_velocity.x
	process.initial_velocity_max = config.spark_velocity.y
	process.gravity = Vector3.DOWN * config.spark_gravity
	process.damping_min = config.spark_drag
	process.damping_max = config.spark_drag
	process.particle_flag_align_y = true
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1, 1, 1, 0))
	var fade := GradientTexture1D.new()
	fade.gradient = gradient
	process.color_ramp = fade
	particles.process_material = process
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.058, 0.28)
	var material := ShaderMaterial.new()
	material.shader = SPARK
	mesh.material = material
	particles.draw_pass_1 = mesh
	add_child(particles)
	_emitters.append({"node": particles, "material": material, "left": 0.0})

func emit_burst(point: Vector3, palette: Color, weight: float, quality: int, simple: bool, debris: bool) -> void:
	if simple or quality == 0:
		return
	for slot in _emitters:
		if slot.left > 0.0:
			continue
		var particles: GPUParticles3D = slot.node
		particles.position = point
		particles.amount = config.impact_particle_counts[quality]
		particles.speed_scale = _speed
		slot.material.set_shader_parameter("spark_color", palette)
		slot.material.set_shader_parameter("energy", minf(config.brightness_cap, 1.65 * weight))
		slot.left = config.spark_lifetime
		particles.show()
		particles.restart()
		particles.emitting = true
		break
	if debris:
		_scatter_rocks(point, quality)

func _scatter_rocks(point: Vector3, quality: int) -> void:
	var left := config.rock_counts[quality]
	for slot in _rocks:
		if left <= 0:
			break
		if slot.left > 0.0:
			continue
		left -= 1
		var mesh: MeshInstance3D = slot.node
		var angle := _random.randf() * TAU
		slot.velocity = Vector3(cos(angle) * 1.65, _random.randf_range(1.5, 3.0), sin(angle) * 1.65)
		slot.roll = Vector3(4.7, 6.8, 1.2) * _random.randf_range(0.6, 1.5)
		slot.left = config.rock_lifetime
		mesh.position = Vector3(point.x, FLOOR + 0.045, point.z)
		mesh.scale = Vector3.ONE * _random.randf_range(0.59, 1.26)
		(mesh.material_override as StandardMaterial3D).albedo_color = surface_color.darkened(_random.randf_range(0.0, 0.28))
		mesh.show()

func advance(delta: float) -> void:
	for slot in _emitters:
		slot.left = maxf(0.0, slot.left - delta)
	for slot in _rocks:
		if slot.left <= 0.0:
			continue
		slot.left -= delta
		var mesh: MeshInstance3D = slot.node
		if slot.left <= 0.0:
			mesh.hide()
			continue
		slot.velocity.y -= config.rock_gravity * delta
		mesh.position += slot.velocity * delta
		if mesh.position.y < FLOOR + 0.025:
			mesh.position.y = FLOOR + 0.025
			slot.velocity = Vector3(slot.velocity.x * 0.63, absf(slot.velocity.y) * 0.38, slot.velocity.z * 0.63)
		mesh.rotation += slot.roll * delta
		var material := mesh.material_override as StandardMaterial3D
		material.albedo_color.a = clampf(slot.left / (config.rock_lifetime * 0.36), 0.0, 1.0)

func particle_count() -> int:
	var total := 0
	for slot in _emitters:
		if slot.left > 0.0:
			total += slot.node.amount
	return total

func playback_speed(speed: float) -> void:
	_speed = speed
	for slot in _emitters:
		slot.node.speed_scale = speed

func pulse(seconds: float) -> void:
	for slot in _emitters:
		if slot.left > 0.0:
			slot.node.request_particles_process(seconds)

func clear() -> void:
	for slot in _emitters:
		slot.left = 0.0
		slot.node.emitting = false
		slot.node.hide()
	for slot in _rocks:
		slot.left = 0.0
		slot.node.hide()
````

## `effects/impact_sparks.gdshader`

````glsl
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 spark_color : source_color = vec4(0.7, 0.88, 1.0, 1.0);
uniform float energy = 2.2;

void vertex() {
	vec3 world_axis = MODEL_MATRIX[1].xyz;
	vec2 v = (VIEW_MATRIX * vec4(world_axis, 0.0)).xy;
	vec2 up = length(v) > 0.001 ? normalize(v) : vec2(0.0, 1.0);
	vec2 right = vec2(up.y, -up.x);
	vec4 center = MODELVIEW_MATRIX[3];
	MODELVIEW_MATRIX = mat4(vec4(right, 0.0, 0.0), vec4(up, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), center);
}

void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float area = 1.0 - smoothstep(0.04, 1.0, length(p));
	float hot = 1.0 - smoothstep(0.06, 0.63, length(p));
	EMISSION = mix(spark_color.rgb, vec3(1.0), hot) * energy;
	ALPHA = area * COLOR.a * 0.72;
}
````

## `effects/lab/vfx_lab.gd`

````gdscript
extends Node3D

const Effects = preload("res://effects/duel_effects.gd")
const Combat = preload("res://combat/fighter_combat.gd")
const Session = preload("res://network/duel_session.gd")
const Capture = preload("res://characters/lab/capture.gd")
const ActorAnimator = preload("res://characters/duelist_animator.gd")
const Cue = preload("res://effects/fx_cue.gd")
const State = Combat.State
const Phase = Combat.Phase
const BASE_FOCUS := Vector3(0, 0.88, 0)
const FRAME := 1.0 / 60.0

@onready var effects: Effects = $Effects
@onready var duel: Session = $Session
@onready var view: Camera3D = $Orbit
@onready var environment: Environment = $WorldEnvironment.environment
@onready var stage: StandardMaterial3D = $Stage.material_override

var _event_pick: OptionButton
var _stats: Label
var _pause_button: Button
var _rate_label: Label
var _rate := 1.0
var _paused := false
var _light_stage := false
var _yaw := 0.10
var _pitch := 0.30
var _distance := 6.6
var _elapsed := 0.0
var _choices: Array = []
var _current: Cue
var _running := false
var _played_main := false
var _played_impact := false
var _played_tail := false
var _charge_rank := 0
var _attack_pose := 0.0
var _defender_pose := 0.0
var _weapon_filter: OptionButton
var _tier_filter: OptionButton
var _enchant_filter: OptionButton
var _quality_filter: OptionButton
var _phase_filter: OptionButton
var _origin := Vector3.ZERO
var _target := Vector3.ZERO

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	stage = stage.duplicate()
	$Stage.material_override = stage
	duel.first.combat.facing = Vector3.RIGHT
	duel.second.combat.facing = Vector3.LEFT
	duel.first.model.rotation.y = -PI * 0.5
	duel.second.model.set_cosmetics(&"sword", 1, 0, 0, &"none")
	duel.second.model.rotation.y = PI * 0.5
	_origin = duel.first.position
	_target = duel.second.position
	_choices = effects.preview_events()
	_make_ui()
	_position_camera()

func _make_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(22, 22)
	panel.custom_minimum_size.x = 338
	layer.add_child(panel)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.038, 0.072, 0.113, 0.94)
	box.border_color = Color("#58728e")
	box.set_border_width_all(1)
	box.set_corner_radius_all(9)
	box.content_margin_left = 13
	box.content_margin_right = 13
	box.content_margin_top = 11
	box.content_margin_bottom = 11
	panel.add_theme_stylebox_override("panel", box)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	panel.add_child(rows)
	var heading := Label.new()
	heading.text = "VFX Lab"
	heading.add_theme_font_size_override("font_size", 25)
	heading.add_theme_color_override("font_color", Color("#d4eeff"))
	rows.add_child(heading)
	_event_pick = OptionButton.new()
	for key in _choices:
		_event_pick.add_item(effects.preview_cue(key).label)
	rows.add_child(_event_pick)
	_phase_filter = OptionButton.new()
	for title in ["All layers", "Anticipation only", "Main only", "Impact only", "Aftermath only"]:
		_phase_filter.add_item(title)
	rows.add_child(_phase_filter)
	var loadout := HBoxContainer.new()
	rows.add_child(loadout)
	_weapon_filter = OptionButton.new()
	_weapon_filter.add_item("Cue weapon")
	for id in Combat.WEAPONS:
		_weapon_filter.add_item(Combat.WEAPONS[id].label)
		_weapon_filter.set_item_metadata(_weapon_filter.item_count - 1, id)
	loadout.add_child(_weapon_filter)
	_tier_filter = OptionButton.new()
	for tier in range(duel.first.combat.rules.tier_damage_gain.size()):
		_tier_filter.add_item("+%d" % tier)
	loadout.add_child(_tier_filter)
	_enchant_filter = OptionButton.new()
	for title in ["None", "Light", "Dark"]:
		_enchant_filter.add_item(title)
	loadout.add_child(_enchant_filter)
	var transport := HBoxContainer.new()
	rows.add_child(transport)
	_button(transport, "Play [Space]", play_selected)
	_pause_button = _button(transport, "Pause [P]", toggle_pause)
	_button(transport, "Step [.] ", step_frame)
	var settings := HBoxContainer.new()
	rows.add_child(settings)
	_button(settings, "Backdrop [B]", toggle_background)
	_quality_filter = OptionButton.new()
	for title in ["Low", "Medium", "High"]:
		_quality_filter.add_item(title)
	_quality_filter.select(effects.quality)
	_quality_filter.item_selected.connect(func(index: int): effects.quality = index)
	settings.add_child(_quality_filter)
	var simple := CheckButton.new()
	simple.text = "Simple"
	simple.toggled.connect(func(value: bool): effects.simplified = value)
	settings.add_child(simple)
	var speed_row := HBoxContainer.new()
	rows.add_child(speed_row)
	_rate_label = Label.new()
	_rate_label.text = "Speed 1.0×"
	speed_row.add_child(_rate_label)
	var rate := HSlider.new()
	rate.min_value = 0.1
	rate.max_value = 1.0
	rate.step = 0.1
	rate.value = 1.0
	rate.custom_minimum_size.x = 153
	rate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rate.value_changed.connect(_set_rate)
	speed_row.add_child(rate)
	_stats = Label.new()
	_stats.add_theme_color_override("font_color", Color("#a4bbcf"))
	rows.add_child(_stats)
	var actions := HBoxContainer.new()
	rows.add_child(actions)
	_button(actions, "Screenshot [F12]", _save_screenshot)
	_button(actions, "Character Lab", func(): get_tree().change_scene_to_file("res://characters/lab/character_lab.tscn"))
	var keys := Label.new()
	keys.text = "RMB orbit   ·   Wheel zoom   ·   [ / ] browse   ·   G quality"
	rows.add_child(keys)

func _button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _process(delta: float) -> void:
	if not _paused:
		_advance(delta * _rate)
	var counts := effects.debug_counts()
	var stage_name := "Idle"
	if _running:
		stage_name = "Anticipation" if not _played_main else ("Impact" if _played_impact and not _played_tail else ("Aftermath" if _played_tail else "Main"))
	_stats.text = "%s · Frame %d\nParticles %d · Lights %d · Ribbon samples %d" % [
		stage_name, floori(_elapsed / FRAME + 0.001), counts.x, counts.y, effects.ribbon_sample_count()]

func _advance(delta: float) -> void:
	_elapsed += delta
	if _running:
		_drive_timeline(delta)
	effects.advance(delta)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_yaw -= event.relative.x * 0.008
		_pitch = clampf(_pitch + event.relative.y * 0.008, 0.06, 1.24)
		_position_camera()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = clampf(_distance - 0.38, 2.6, 11.0)
			_position_camera()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = clampf(_distance + 0.38, 2.6, 11.0)
			_position_camera()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_SPACE: play_selected()
		KEY_P: toggle_pause()
		KEY_PERIOD: step_frame()
		KEY_B: toggle_background()
		KEY_BRACKETLEFT: _browse(-1)
		KEY_BRACKETRIGHT: _browse(1)
		KEY_G:
			effects.quality = (effects.quality + 1) % _quality_filter.item_count
			_quality_filter.select(effects.quality)
		KEY_F12: _save_screenshot()
		KEY_ESCAPE: get_tree().change_scene_to_file("res://arena/arena.tscn")
		_: return
	get_viewport().set_input_as_handled()

func _browse(amount: int) -> void:
	_event_pick.select(posmod(_event_pick.selected + amount, _choices.size()))
	play_selected()

func _set_rate(rate: float) -> void:
	_rate = rate
	_rate_label.text = "Speed %.1f×" % rate
	effects.preview_particle_speed(0.0 if _paused else _rate)

func toggle_pause() -> void:
	_paused = not _paused
	_pause_button.text = "Resume [P]" if _paused else "Pause [P]"
	effects.preview_particle_speed(0.0 if _paused else _rate)

func step_frame() -> void:
	if not _paused:
		toggle_pause()
	_advance(FRAME)
	effects.pulse_particles(FRAME)

func toggle_background() -> void:
	_light_stage = not _light_stage
	environment.background_color = Color("#778994") if _light_stage else Color("#07131f")
	stage.albedo_color = Color("#71818e") if _light_stage else Color("#182838")
	effects.preview_pick_surface(Color("#9cabb4") if _light_stage else Color("#495666"))

func play_selected() -> void:
	if _event_pick.selected < 0:
		return
	_current = effects.preview_cue(_choices[_event_pick.selected])
	_running = true
	_played_main = false
	_played_impact = false
	_played_tail = false
	_charge_rank = 0
	_attack_pose = 0.0
	_defender_pose = 0.0
	_elapsed = 0.0
	duel.first.position = _origin
	duel.second.position = _target
	duel.first.combat.reset_fighter(Vector3.RIGHT)
	duel.second.combat.reset_fighter(Vector3.LEFT)
	var id := _current.preview_weapon
	if _weapon_filter.selected > 0:
		id = _weapon_filter.get_item_metadata(_weapon_filter.selected)
	duel.first.combat.equip(id)
	duel.first.combat.tier = _tier_filter.selected
	duel.first.combat.enchant = [&"none", &"light", &"dark"][_enchant_filter.selected]
	duel.first.armament.show_weapon(duel.first.combat.weapon)
	duel.first.model.set_cosmetics(id, 0, 0, _tier_filter.selected, duel.first.combat.enchant)
	effects.preview_clear()
	_set_pose(0.0, false, 0.0)
	_preview_layer(1, "pre", _origin)

func _preview_layer(index: int, phase: String, point: Vector3) -> void:
	if _phase_filter.selected == 0 or _phase_filter.selected == index:
		effects.play_preview_phase(_current.id, phase, point, Vector3.RIGHT, _current.preview_power, 0, _tier_filter.selected)

func _drive_timeline(delta: float) -> void:
	var after_wind := _elapsed - _current.windup
	var t := clampf(after_wind / _current.active, 0.0, 1.0)
	var attacker_rate := duel.first.visual_rate(delta)
	var defender_rate := duel.second.visual_rate(delta)
	if after_wind >= 0.0 and after_wind <= _current.active:
		_attack_pose = minf(1.0, _attack_pose + delta * attacker_rate / _current.active)
	_set_pose(_attack_pose, after_wind >= 0.0 and after_wind < _current.active, after_wind)
	var actor_phase := Phase.STARTUP if after_wind < 0.0 else (Phase.RECOVERY if _played_tail else Phase.ACTIVE)
	var phase_progress := clampf(_elapsed / _current.windup, 0.0, 1.0) if actor_phase == Phase.STARTUP else _attack_pose
	var clip := ActorAnimator.cue_clip(_current.id)
	duel.first.model.pose_animation(clip, duel.first.presentation_clip_position(actor_phase, phase_progress),
		delta * attacker_rate, 0.35, _elapsed)
	if _played_impact:
		duel.second.model.pose_animation(&"Hitstun", minf(_defender_pose * 3.5, 1.0), delta * defender_rate, 0.0, _elapsed)
	if _current.motion == Cue.Motion.CHARGE:
		var rank := mini(3, floori(t * 3.9))
		if rank != _charge_rank:
			_charge_rank = rank
			if _phase_filter.selected in [0, 2]:
				effects.preview_event(&"charge_step", 0, rank)
	if after_wind >= 0.0 and not _played_main:
		_played_main = true
		if _current.motion != Cue.Motion.CHARGE:
			_preview_layer(2, "main", _origin)
	if _current.contact_time >= 0.0 and not _played_impact and after_wind >= _current.contact_time:
		_played_impact = true
		var target := _target
		if _current.id in [&"landing", &"collapse", &"guard", &"parry", &"guard_break", &"stun"]:
			target = _origin + Vector3.RIGHT * 0.65
		_preview_layer(3, "impact", target)
	if _played_impact:
		_defender_pose += delta * defender_rate
		duel.second.model.rotation.z = -sin(clampf(_defender_pose * 5.0, 0.0, 1.0) * PI) * 0.16
	if after_wind >= _current.active and not _played_tail:
		_played_tail = true
		duel.first.combat.state = State.IDLE
		duel.first.combat.phase = Phase.RECOVERY
		_preview_layer(4, "after", duel.first.global_position)
	if after_wind > _current.active + 0.88:
		_running = false
		duel.first.position = _origin
		duel.first.combat.phase = Phase.NONE
		duel.first.socket.position.z = -0.045
		duel.first.socket.rotation_degrees = duel.first.combat.weapon.rest_rotation_degrees

func _set_pose(progress: float, active: bool, time: float) -> void:
	var pawn := duel.first
	pawn.model.rotation.y = -PI * 0.5
	pawn.socket.position.z = -0.045
	pawn.combat.state = State.LIGHT_ATTACK if not _played_tail else State.IDLE
	pawn.combat.phase = Phase.ACTIVE if active else Phase.STARTUP
	var winding := time < 0.0
	match _current.motion:
		Cue.Motion.VERTICAL:
			pawn.socket.rotation = Vector3(lerpf(-1.15, 2.28, progress), 0, -0.34)
			if _current.id in [&"jump_slash", &"collapse"]:
				pawn.combat.state = State.IDLE if _played_tail else State.JUMP_ATTACK
				var lift := sin(clampf((_elapsed + _current.windup * 0.14) / (_current.windup + _current.active), 0.0, 1.0) * PI)
				pawn.position = _origin + Vector3(0.34 * progress, 1.02 * lift, 0)
		Cue.Motion.SPIN:
			pawn.model.rotation.y += TAU * progress
			pawn.socket.rotation = Vector3(0.92, -0.71 + progress * 0.86, -0.92)
		Cue.Motion.THRUST:
			pawn.socket.rotation = Vector3(lerpf(-0.42, -1.65, sin(progress * PI * 0.5)), 0, -0.12)
			pawn.position = _origin + Vector3.RIGHT * progress * 0.55
		Cue.Motion.DASH:
			pawn.position = _origin + Vector3.RIGHT * progress * 0.63
			pawn.socket.rotation = Vector3(0.68, -0.73, -0.78)
		Cue.Motion.STATIC:
			pawn.socket.rotation = Vector3(0.55, -0.68, -0.88)
		Cue.Motion.CHARGE:
			pawn.combat.state = State.CHARGE if not _played_tail and _phase_filter.selected in [0, 2] else State.IDLE
			pawn.combat.charge_level = _charge_rank
			pawn.socket.rotation = Vector3(0.32, -0.55, -0.81)
		_:
			pawn.socket.rotation = Vector3(0.49, lerpf(0.26, 2.89, progress), -0.91)
			pawn.position = _origin + Vector3.RIGHT * progress * 0.32
	if _played_tail and not winding:
		pawn.combat.phase = Phase.RECOVERY

func _position_camera() -> void:
	var azimuth := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	view.position = BASE_FOCUS + azimuth * _distance
	view.look_at(BASE_FOCUS)


func _save_screenshot() -> void:
	var result := await Capture.save(get_viewport(), "vfx-lab")
	if not result.is_empty():
		print("Screenshot saved ", result)
````

## `effects/lab/vfx_lab.tscn`

````ini
[gd_scene load_steps=9 format=3]

[ext_resource type="Script" path="res://effects/lab/vfx_lab.gd" id="1"]
[ext_resource type="PackedScene" path="res://player/player.tscn" id="2"]
[ext_resource type="PackedScene" path="res://player/dummy.tscn" id="3"]
[ext_resource type="Script" path="res://network/duel_session.gd" id="4"]
[ext_resource type="Script" path="res://effects/duel_effects.gd" id="5"]

[sub_resource type="BoxMesh" id="Stage"]
size = Vector3(24, 0.20, 24)

[sub_resource type="Environment" id="Environment"]
background_mode = 1
background_color = Color(0.026, 0.045, 0.076, 1)
ambient_light_source = 3
ambient_light_color = Color(0.60, 0.72, 0.88, 1)
ambient_light_energy = 0.49
tonemap_mode = 3
glow_enabled = true
glow_intensity = 0.62
glow_bloom = 0.10
glow_hdr_threshold = 0.86

[sub_resource type="StandardMaterial3D" id="StageMaterial"]
albedo_color = Color(0.035, 0.057, 0.089, 1)
roughness = 0.84

[node name="VFXLab" type="Node3D"]
script = ExtResource("1")

[node name="Stage" type="MeshInstance3D" parent="."]
position = Vector3(0, -0.14, 0)
mesh = SubResource("Stage")
material_override = SubResource("StageMaterial")

[node name="WorldEnvironment" type="WorldEnvironment" parent="."]
environment = SubResource("Environment")

[node name="Key" type="DirectionalLight3D" parent="."]
rotation_degrees = Vector3(-44, 23, 0)
light_color = Color(1, 0.82, 0.62, 1)
light_energy = 0.77
shadow_enabled = true

[node name="Rim" type="DirectionalLight3D" parent="."]
rotation_degrees = Vector3(-30, 174, 0)
light_color = Color(0.43, 0.67, 1, 1)
light_energy = 0.46

[node name="Player" parent="." instance=ExtResource("2")]
local_control = false
position = Vector3(-1, -0.04, 0)

[node name="Dummy" parent="." instance=ExtResource("3")]
position = Vector3(1, -0.04, 0)

[node name="Session" type="Node" parent="."]
script = ExtResource("4")
preview_mode = true

[node name="Orbit" type="Camera3D" parent="."]
current = true
fov = 52.0

[node name="Effects" type="Node3D" parent="." node_paths=PackedStringArray("view_camera")]
script = ExtResource("5")
manual_step = true
view_camera = NodePath("../Orbit")
````

## `effects/pipeline.tres`

````ini
[gd_resource type="Resource" load_steps=82 format=3]

[ext_resource type="Script" path="res://effects/fx_pipeline_settings.gd" id="1"]
[ext_resource type="Script" path="res://effects/fx_cue.gd" id="2"]
[ext_resource type="Script" path="res://effects/effect_preset.gd" id="3"]

[sub_resource type="Resource" id="Cue0"]
script = ExtResource("2")
id = &"trail"
label = "Light slash"
motion = 0
anticipation = &"pre_fast"
main = &"swing"
impact = &"hit"
aftermath = &"wake"
windup = 0.14
active = 0.14
contact_time = 0.1
ribbon = true

[sub_resource type="Resource" id="Cue1"]
script = ExtResource("2")
id = &"combo_finish"
label = "Combo finish"
motion = 0
anticipation = &"pre_fast"
main = &"swing_finish"
impact = &"hit_heavy"
aftermath = &"wake_heavy"
windup = 0.18
active = 0.15
contact_time = 0.1
ribbon = true
width = 1.24
weight = 1.35
preview_power = 3

[sub_resource type="Resource" id="Cue2"]
script = ExtResource("2")
id = &"heavy_trail"
label = "Greatsword slash"
motion = 0
anticipation = &"pre_heavy"
main = &"swing_heavy"
impact = &"hit_heavy"
aftermath = &"wake_heavy"
windup = 0.24
active = 0.17
contact_time = 0.12
ribbon = true
width = 1.2
weight = 1.25
preview_weapon = &"greatsword"

[sub_resource type="Resource" id="Cue3"]
script = ExtResource("2")
id = &"thrust"
label = "Spear thrust"
motion = 3
anticipation = &"pre_fast"
main = &"main_thrust"
impact = &"hit"
aftermath = &"wake"
windup = 0.18
active = 0.19
contact_time = 0.13
ribbon = true
width = 0.78
preview_weapon = &"spear"

[sub_resource type="Resource" id="Cue4"]
script = ExtResource("2")
id = &"spin"
label = "Spin slash"
motion = 1
anticipation = &"pre_heavy"
main = &"main_spin"
impact = &"hit_heavy"
aftermath = &"wake_heavy"
windup = 0.25
active = 0.23
contact_time = 0.16
ribbon = true
width = 1.07
weight = 1.1

[sub_resource type="Resource" id="Cue5"]
script = ExtResource("2")
id = &"charge_release"
label = "Charged slash"
motion = 0
anticipation = &"pre_charge"
main = &"main_charge"
impact = &"hit_heavy"
aftermath = &"wake_heavy"
windup = 0.23
active = 0.2
contact_time = 0.13
ribbon = true
width = 1.2
weight = 1.35
preview_power = 3

[sub_resource type="Resource" id="Cue6"]
script = ExtResource("2")
id = &"heavy_charge"
label = "Greatsword charge"
motion = 2
anticipation = &"pre_charge"
main = &"main_charge"
impact = &"hit_heavy"
aftermath = &"wake_heavy"
windup = 0.29
active = 0.19
contact_time = 0.13
ribbon = true
width = 1.33
weight = 1.46
preview_weapon = &"greatsword"
preview_power = 3

[sub_resource type="Resource" id="Cue7"]
script = ExtResource("2")
id = &"jump_slash"
label = "Jump slash"
motion = 2
anticipation = &"pre_heavy"
main = &"main_vertical"
impact = &"hit_heavy"
aftermath = &"wake"
windup = 0.31
active = 0.18
contact_time = 0.13
ribbon = true
width = 1.34
weight = 1.3

[sub_resource type="Resource" id="Cue8"]
script = ExtResource("2")
id = &"landing"
label = "Jump landing"
motion = 6
anticipation = &"pre_heavy"
main = &"ground_impact"
impact = &"hit_ground"
aftermath = &"ground_wake"
windup = 0.22
active = 0.12
contact_time = 0.06
weight = 1.28

[sub_resource type="Resource" id="Cue9"]
script = ExtResource("2")
id = &"dodge"
label = "Dodge"
motion = 4
anticipation = &"pre_fast"
main = &"dash_lines"
impact = &""
aftermath = &"dash_wake"
windup = 0.09
active = 0.2
contact_time = -1

[sub_resource type="Resource" id="Cue10"]
script = ExtResource("2")
id = &"rush"
label = "Rush"
motion = 3
anticipation = &"pre_fast"
main = &"main_thrust"
impact = &"hit_heavy"
aftermath = &"dash_wake"
windup = 0.14
active = 0.17
contact_time = 0.13
ribbon = true
weight = 1.19

[sub_resource type="Resource" id="Cue11"]
script = ExtResource("2")
id = &"flurry"
label = "Flurry rush"
motion = 3
anticipation = &"pre_flurry"
main = &"flurry_lines"
impact = &"hit_heavy"
aftermath = &"ground_wake"
windup = 0.19
active = 0.23
contact_time = 0.17
ribbon = true
width = 1.28
weight = 1.57
preview_power = 3

[sub_resource type="Resource" id="Cue12"]
script = ExtResource("2")
id = &"evade"
label = "Just evade"
motion = 4
anticipation = &"pre_flurry"
main = &"flurry_lines"
impact = &""
aftermath = &"dash_wake"
windup = 0.08
active = 0.22
contact_time = -1

[sub_resource type="Resource" id="Cue13"]
script = ExtResource("2")
id = &"guard"
label = "Guard"
motion = 6
anticipation = &"pre_fast"
main = &"guard_flare"
impact = &"hit_guard"
aftermath = &"wake_metal"
windup = 0.13
active = 0.13
contact_time = 0.08

[sub_resource type="Resource" id="Cue14"]
script = ExtResource("2")
id = &"parry"
label = "Parry"
motion = 6
anticipation = &"pre_fast"
main = &"parry_ring"
impact = &"hit_parry"
aftermath = &"wake_metal"
windup = 0.13
active = 0.12
contact_time = 0.035
weight = 1.23

[sub_resource type="Resource" id="Cue15"]
script = ExtResource("2")
id = &"stun"
label = "Stun stars"
motion = 6
anticipation = &"pre_fast"
main = &"stun_star"
impact = &""
aftermath = &"wake_metal"
windup = 0.08
active = 0.16
contact_time = -1

[sub_resource type="Resource" id="Cue16"]
script = ExtResource("2")
id = &"guard_break"
label = "Guard break"
motion = 6
anticipation = &"pre_heavy"
main = &"ground_impact"
impact = &"hit_ground"
aftermath = &"ground_wake"
windup = 0.13
active = 0.16
contact_time = 0.055
weight = 1.36

[sub_resource type="Resource" id="Cue17"]
script = ExtResource("2")
id = &"shoulder"
label = "Shoulder / shield hit"
motion = 4
anticipation = &"pre_fast"
main = &"dash_lines"
impact = &"hit_guard"
aftermath = &"dash_wake"
windup = 0.17
active = 0.12
contact_time = 0.09
preview_weapon = &"greatsword"

[sub_resource type="Resource" id="Cue18"]
script = ExtResource("2")
id = &"sweep"
label = "Greatsword sweep"
motion = 1
anticipation = &"pre_heavy"
main = &"main_spin"
impact = &"hit_heavy"
aftermath = &"ground_wake"
windup = 0.33
active = 0.23
contact_time = 0.14
ribbon = true
width = 1.24
weight = 1.36
preview_weapon = &"greatsword"

[sub_resource type="Resource" id="Cue19"]
script = ExtResource("2")
id = &"earth"
label = "Earth cleave"
motion = 2
anticipation = &"pre_heavy"
main = &"earth_wave"
impact = &"hit_ground"
aftermath = &"ground_wake"
windup = 0.3
active = 0.2
contact_time = 0.17
ribbon = true
weight = 1.28
preview_weapon = &"greatsword"

[sub_resource type="Resource" id="Cue20"]
script = ExtResource("2")
id = &"collapse"
label = "Collapse slam"
motion = 2
anticipation = &"pre_heavy"
main = &"ground_impact"
impact = &"hit_ground"
aftermath = &"ground_wake"
windup = 0.36
active = 0.16
contact_time = 0.09
ribbon = true
width = 1.39
weight = 1.57
preview_weapon = &"greatsword"

[sub_resource type="Resource" id="Cue21"]
script = ExtResource("2")
id = &"charge_step"
label = "Charge build-up"
motion = 5
anticipation = &"pre_charge"
main = &"charge_ring"
impact = &""
aftermath = &"dash_wake"
windup = 0.22
active = 1.15
contact_time = -1
preview_power = 3

[sub_resource type="Resource" id="Cue22"]
script = ExtResource("2")
id = &"critical"
label = "Critical"
motion = 6
anticipation = &"pre_heavy"
main = &"parry_ring"
impact = &"hit_heavy"
aftermath = &"wake_heavy"
windup = 0.12
active = 0.14
contact_time = 0.04
weight = 1.42

[sub_resource type="Resource" id="Cue23"]
script = ExtResource("2")
id = &"jackpot"
label = "Jackpot"
motion = 6
anticipation = &"pre_heavy"
main = &"ground_impact"
impact = &"hit_ground"
aftermath = &"ground_wake"
windup = 0.12
active = 0.15
contact_time = 0.05
weight = 1.57

[sub_resource type="Resource" id="Layer0"]
script = ExtResource("3")
event = &"pre_fast"
shape = 2
duration = 0.15
size = 0.12
end_size = 0.27
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 1.85
zoom = 0.48

[sub_resource type="Resource" id="Layer1"]
script = ExtResource("3")
event = &"pre_heavy"
shape = 2
duration = 0.2
size = 0.16
end_size = 0.36
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 2.06
zoom = 0.76

[sub_resource type="Resource" id="Layer2"]
script = ExtResource("3")
event = &"pre_heavy"
shape = 1
duration = 0.23
size = 0.14
end_size = 0.53
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 1.15
ring_width = 0.16
extra_layer = true

[sub_resource type="Resource" id="Layer3"]
script = ExtResource("3")
event = &"pre_charge"
shape = 6
duration = 0.29
size = 0.3
end_size = 0.72
color = Color(1, 1, 1, 0.88)
accent = Color(1, 0.64, 0.29, 0.70)
energy = 1.69
zoom = 0.82

[sub_resource type="Resource" id="Layer4"]
script = ExtResource("3")
event = &"pre_flurry"
shape = 3
duration = 0.21
size = 0.33
end_size = 1.08
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 1.83
zoom = 0.65

[sub_resource type="Resource" id="Layer5"]
script = ExtResource("3")
event = &"swing"
shape = 8
duration = 0.18
size = 0.41
end_size = 1.11
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 1.67
offset = Vector3(0, 1.0, 0)
extra_layer = true

[sub_resource type="Resource" id="Layer6"]
script = ExtResource("3")
event = &"swing_finish"
shape = 1
duration = 0.27
size = 0.65
end_size = 1.79
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 1.75
offset = Vector3(0, 1.0, 0)
ring_width = 0.12

[sub_resource type="Resource" id="Layer7"]
script = ExtResource("3")
event = &"swing_heavy"
shape = 8
duration = 0.21
size = 0.5
end_size = 1.58
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
stretch = Vector3(0.82, 1.0, 1.38)
energy = 1.8
offset = Vector3(0, 1.0, 0)
extra_layer = true

[sub_resource type="Resource" id="Layer8"]
script = ExtResource("3")
event = &"main_thrust"
shape = 8
duration = 0.2
size = 0.75
end_size = 1.52
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
stretch = Vector3(0.82, 1.0, 1.38)
energy = 2.07
offset = Vector3(0, 0.88, -0.32)

[sub_resource type="Resource" id="Layer9"]
script = ExtResource("3")
event = &"main_thrust"
shape = 2
duration = 0.15
size = 0.14
end_size = 0.48
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 1.95
offset = Vector3(0, 0.93, -1.34)
extra_layer = true

[sub_resource type="Resource" id="Layer10"]
script = ExtResource("3")
event = &"main_spin"
shape = 1
duration = 0.29
size = 0.62
end_size = 2.14
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 1.94
offset = Vector3(0, 1.0, 0)
ring_width = 0.14

[sub_resource type="Resource" id="Layer11"]
script = ExtResource("3")
event = &"main_charge"
shape = 1
duration = 0.29
size = 0.53
end_size = 2.52
color = Color(1, 1, 1, 0.88)
accent = Color(1, 0.64, 0.29, 0.70)
energy = 2.4
offset = Vector3(0, 0.054, 0)
ring_width = 0.18
dust = true

[sub_resource type="Resource" id="Layer12"]
script = ExtResource("3")
event = &"main_charge"
shape = 4
duration = 0.35
size = 0.41
end_size = 1.27
color = Color(1, 1, 1, 0.88)
accent = Color(1, 0.64, 0.29, 0.70)
energy = 1.7
offset = Vector3(0, 1.0, 0)
extra_layer = true

[sub_resource type="Resource" id="Layer13"]
script = ExtResource("3")
event = &"main_vertical"
shape = 8
duration = 0.23
size = 0.67
end_size = 1.4
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 1.92
offset = Vector3(0, 1.0, 0)
tilt = 0.38

[sub_resource type="Resource" id="Layer14"]
script = ExtResource("3")
event = &"ground_impact"
shape = 1
duration = 0.4
size = 0.55
end_size = 3.12
color = Color(1, 1, 1, 0.88)
accent = Color(1, 0.64, 0.29, 0.70)
energy = 2.02
offset = Vector3(0, 0.054, 0)
ring_width = 0.14
dust = true

[sub_resource type="Resource" id="Layer15"]
script = ExtResource("3")
event = &"dash_lines"
shape = 8
duration = 0.23
size = 0.62
end_size = 1.52
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 1.61
offset = Vector3(0, 0.36, -0.32)
directional_dust = true
dust = true

[sub_resource type="Resource" id="Layer16"]
script = ExtResource("3")
event = &"flurry_lines"
shape = 8
duration = 0.28
size = 0.78
end_size = 1.72
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 2.38
stretch = Vector3(0.82, 1.0, 1.38)
offset = Vector3(0, 1.0, 0)

[sub_resource type="Resource" id="Layer17"]
script = ExtResource("3")
event = &"flurry_lines"
shape = 1
duration = 0.37
size = 0.59
end_size = 1.79
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 1.75
offset = Vector3(0, 1.0, 0)
tilt = 1.57
ring_width = 0.11
extra_layer = true

[sub_resource type="Resource" id="Layer18"]
script = ExtResource("3")
event = &"guard_flare"
shape = 2
duration = 0.23
size = 0.3
end_size = 0.65
color = Color(1, 1, 1, 0.88)
accent = Color(1, 0.64, 0.29, 0.70)
energy = 2.12
offset = Vector3(0, 1.0, 0)

[sub_resource type="Resource" id="Layer19"]
script = ExtResource("3")
event = &"parry_ring"
shape = 1
duration = 0.31
size = 0.33
end_size = 2.28
color = Color(1, 1, 1, 0.88)
accent = Color(1, 0.64, 0.29, 0.70)
energy = 2.18
offset = Vector3(0, 1.0, 0)
tilt = 1.57
ring_width = 0.13

[sub_resource type="Resource" id="Layer20"]
script = ExtResource("3")
event = &"stun_star"
shape = 2
duration = 0.49
size = 0.16
end_size = 0.18
color = Color(1, 1, 1, 0.88)
accent = Color(1, 0.64, 0.29, 0.70)
energy = 1.65
offset = Vector3(0, 2.00, 0)

[sub_resource type="Resource" id="Layer21"]
script = ExtResource("3")
event = &"earth_wave"
shape = 8
duration = 0.43
size = 0.86
end_size = 1.02
color = Color(1, 1, 1, 0.88)
accent = Color(1, 0.64, 0.29, 0.70)
energy = 2.31
offset = Vector3(0, 0.054, 0)
follows_wave = true
stretch = Vector3(0.82, 1.0, 1.38)
dust = true
directional_dust = true

[sub_resource type="Resource" id="Layer22"]
script = ExtResource("3")
event = &"earth_wave"
shape = 5
duration = 0.65
size = 0.73
end_size = 0.82
color = Color(0.14, 0.09, 0.06, 0.55)
offset = Vector3(0, 0.012, 0)
follows_wave = true
extra_layer = true
minimum_quality = 1

[sub_resource type="Resource" id="Layer23"]
script = ExtResource("3")
event = &"charge_ring"
shape = 1
duration = 0.39
size = 0.58
end_size = 1.88
color = Color(1, 1, 1, 0.88)
accent = Color(1, 0.64, 0.29, 0.70)
offset = Vector3(0, 0.054, 0)
energy = 1.92
ring_width = 0.13
dust = true

[sub_resource type="Resource" id="Layer24"]
script = ExtResource("3")
event = &"hit"
shape = 2
duration = 0.029
size = 0.37
end_size = 0.34040000000000004
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 3.2
offset = Vector3(0, 1.0, 0)
shake = 0.084
hitstop = 0.042
zoom = 1.8
blur = 0.035
flash = 0.1

[sub_resource type="Resource" id="Layer25"]
script = ExtResource("3")
event = &"hit"
shape = 3
duration = 0.22
size = 0.2812
end_size = 0.999
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 2.16
offset = Vector3(0, 1.0, 0)
delay = 0.014

[sub_resource type="Resource" id="Layer26"]
script = ExtResource("3")
event = &"hit"
shape = 1
duration = 0.29
size = 0.3182
end_size = 1.147
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 1.73
offset = Vector3(0, 1.0, 0)
tilt = 1.57
ring_width = 0.16
delay = 0.016
extra_layer = true

[sub_resource type="Resource" id="Layer27"]
script = ExtResource("3")
event = &"hit_heavy"
shape = 2
duration = 0.029
size = 0.57
end_size = 0.5244
color = Color(1, 1, 1, 0.88)
accent = Color(1, 0.64, 0.29, 0.70)
energy = 3.2
offset = Vector3(0, 1.0, 0)
shake = 0.19
hitstop = 0.074
zoom = 3.6
blur = 0.065
flash = 0.18

[sub_resource type="Resource" id="Layer28"]
script = ExtResource("3")
event = &"hit_heavy"
shape = 3
duration = 0.22
size = 0.4332
end_size = 1.539
color = Color(1, 1, 1, 0.88)
accent = Color(1, 0.64, 0.29, 0.70)
energy = 2.16
offset = Vector3(0, 1.0, 0)
delay = 0.014

[sub_resource type="Resource" id="Layer29"]
script = ExtResource("3")
event = &"hit_heavy"
shape = 1
duration = 0.29
size = 0.49019999999999997
end_size = 1.767
color = Color(1, 1, 1, 0.88)
accent = Color(1, 0.64, 0.29, 0.70)
energy = 1.73
offset = Vector3(0, 1.0, 0)
tilt = 1.57
ring_width = 0.16
delay = 0.016
extra_layer = true

[sub_resource type="Resource" id="Layer30"]
script = ExtResource("3")
event = &"hit_ground"
shape = 2
duration = 0.029
size = 0.62
end_size = 0.5704
color = Color(1, 1, 1, 0.88)
accent = Color(1, 0.64, 0.29, 0.70)
energy = 3.2
offset = Vector3(0, 1.0, 0)
shake = 0.22
hitstop = 0.083
zoom = 4.5
blur = 0.074
flash = 0.18

[sub_resource type="Resource" id="Layer31"]
script = ExtResource("3")
event = &"hit_ground"
shape = 3
duration = 0.22
size = 0.4712
end_size = 1.6740000000000002
color = Color(1, 1, 1, 0.88)
accent = Color(1, 0.64, 0.29, 0.70)
energy = 2.16
offset = Vector3(0, 1.0, 0)
delay = 0.014

[sub_resource type="Resource" id="Layer32"]
script = ExtResource("3")
event = &"hit_ground"
shape = 1
duration = 0.29
size = 0.5332
end_size = 1.922
color = Color(1, 1, 1, 0.88)
accent = Color(1, 0.64, 0.29, 0.70)
energy = 1.73
offset = Vector3(0, 1.0, 0)
tilt = 1.57
ring_width = 0.16
delay = 0.016
extra_layer = true

[sub_resource type="Resource" id="Layer33"]
script = ExtResource("3")
event = &"hit_guard"
shape = 2
duration = 0.029
size = 0.28
end_size = 0.25760000000000005
color = Color(1, 1, 1, 0.88)
accent = Color(1, 0.64, 0.29, 0.70)
energy = 3.2
offset = Vector3(0, 1.0, 0)
shake = 0.05
hitstop = 0.023
zoom = 0.78
blur = 0.026
flash = 0.18

[sub_resource type="Resource" id="Layer34"]
script = ExtResource("3")
event = &"hit_guard"
shape = 3
duration = 0.22
size = 0.21280000000000002
end_size = 0.7560000000000001
color = Color(1, 1, 1, 0.88)
accent = Color(1, 0.64, 0.29, 0.70)
energy = 2.16
offset = Vector3(0, 1.0, 0)
delay = 0.014

[sub_resource type="Resource" id="Layer35"]
script = ExtResource("3")
event = &"hit_guard"
shape = 1
duration = 0.29
size = 0.24080000000000001
end_size = 0.8680000000000001
color = Color(1, 1, 1, 0.88)
accent = Color(1, 0.64, 0.29, 0.70)
energy = 1.73
offset = Vector3(0, 1.0, 0)
tilt = 1.57
ring_width = 0.16
delay = 0.016
extra_layer = true

[sub_resource type="Resource" id="Layer36"]
script = ExtResource("3")
event = &"hit_parry"
shape = 2
duration = 0.029
size = 0.55
end_size = 0.5060000000000001
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 3.2
offset = Vector3(0, 1.0, 0)
shake = 0.14
hitstop = 0.054
zoom = 2.8
blur = 0.05
flash = 0.18

[sub_resource type="Resource" id="Layer37"]
script = ExtResource("3")
event = &"hit_parry"
shape = 3
duration = 0.22
size = 0.41800000000000004
end_size = 1.4850000000000003
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 2.16
offset = Vector3(0, 1.0, 0)
delay = 0.014

[sub_resource type="Resource" id="Layer38"]
script = ExtResource("3")
event = &"hit_parry"
shape = 1
duration = 0.29
size = 0.47300000000000003
end_size = 1.7050000000000003
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 1.73
offset = Vector3(0, 1.0, 0)
tilt = 1.57
ring_width = 0.16
delay = 0.016
extra_layer = true

[sub_resource type="Resource" id="Layer39"]
script = ExtResource("3")
event = &"wake"
shape = 4
duration = 0.31
size = 0.24
end_size = 0.75
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 1.24
offset = Vector3(0, 1.0, 0)
delay = 0.075
extra_layer = true

[sub_resource type="Resource" id="Layer40"]
script = ExtResource("3")
event = &"wake_heavy"
shape = 6
duration = 0.39
size = 0.27
end_size = 1.21
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 1.25
offset = Vector3(0, 0.054, 0)
delay = 0.1
dust = true
extra_layer = true

[sub_resource type="Resource" id="Layer41"]
script = ExtResource("3")
event = &"wake_metal"
shape = 4
duration = 0.36
size = 0.2
end_size = 0.71
color = Color(1, 1, 1, 0.88)
accent = Color(1, 0.64, 0.29, 0.70)
energy = 1.42
offset = Vector3(0, 1.0, 0)
delay = 0.04
extra_layer = true

[sub_resource type="Resource" id="Layer42"]
script = ExtResource("3")
event = &"dash_wake"
shape = 7
duration = 0.22
size = 0.71
end_size = 0.99
color = Color(0.57, 0.79, 1, 0.18)
accent = Color(0.35, 0.64, 1, 0.16)
energy = 1.09
offset = Vector3(0, 1.0, 0)
delay = 0.045
extra_layer = true

[sub_resource type="Resource" id="Layer43"]
script = ExtResource("3")
event = &"dash_wake"
shape = 7
duration = 0.22
size = 0.57
end_size = 0.89
color = Color(0.46, 0.73, 1, 0.13)
accent = Color(0.29, 0.61, 1, 0.17)
energy = 1.1
offset = Vector3(0, 0.83, -0.54)
delay = 0.091
extra_layer = true
minimum_quality = 2

[sub_resource type="Resource" id="Layer44"]
script = ExtResource("3")
event = &"ground_wake"
shape = 5
duration = 0.82
size = 1.4
end_size = 1.86
color = Color(0.13, 0.085, 0.065, 0.67)
offset = Vector3(0, 0.012, 0)
delay = 0.036
extra_layer = true
minimum_quality = 1

[sub_resource type="Resource" id="Layer45"]
script = ExtResource("3")
event = &"ground_wake"
shape = 4
duration = 0.41
size = 0.51
end_size = 1.9
color = Color(0.72, 0.64, 0.53, 0.38)
accent = Color(1, 0.64, 0.29, 0.70)
energy = 1.18
offset = Vector3(0, 0.054, 0)
dust = true
delay = 0.075
extra_layer = true

[sub_resource type="Resource" id="Layer46"]
script = ExtResource("3")
event = &"enchant_light"
shape = 1
duration = 0.29
size = 0.29
end_size = 1.08
color = Color(1, 1, 1, 0.88)
accent = Color(1, 0.64, 0.29, 0.70)
energy = 1.8
offset = Vector3(0, 1.0, 0)
tilt = 1.57
extra_layer = true

[sub_resource type="Resource" id="Layer47"]
script = ExtResource("3")
event = &"enchant_dark"
shape = 9
duration = 0.37
size = 0.43
end_size = 1.16
color = Color(0.62, 0.42, 0.90, 0.5)
accent = Color(0.45, 0.22, 0.73, 0.46)
energy = 1.31
offset = Vector3(0, 1.0, 0)
extra_layer = true
drift = Vector3(0.0, 0.57, 0.0)

[sub_resource type="Resource" id="Layer48"]
script = ExtResource("3")
event = &"rush_stop"
shape = 1
duration = 0.22
size = 0.32
end_size = 1.11
color = Color(1, 1, 1, 0.88)
accent = Color(0.39, 0.76, 1, 0.58)
energy = 1.3
offset = Vector3(0, 0.054, 0)
ring_width = 0.13

[sub_resource type="Resource" id="Layer49"]
script = ExtResource("3")
event = &"jump_rise"
shape = 7
duration = 0.23
size = 0.74
end_size = 1.05
color = Color(0.39, 0.70, 1, 0.19)
energy = 1.14
offset = Vector3(0, 1.0, 0)
extra_layer = true

[sub_resource type="Resource" id="ChargeThrust"]
script = ExtResource("2")
id = &"charge_thrust"
label = "Charged spear thrust"
motion = 3
anticipation = &"pre_charge"
main = &"main_thrust"
impact = &"hit_heavy"
aftermath = &"wake_heavy"
windup = 0.22
active = 0.19
contact_time = 0.14
ribbon = true
width = 1.08
weight = 1.36
preview_power = 3
preview_weapon = &"spear"

[sub_resource type="Resource" id="FlurryEchoA"]
script = ExtResource("3")
event = &"flurry_lines"
shape = 8
duration = 0.25
size = 0.62
end_size = 1.64
accent = Color(0.33, 0.68, 1, 0.54)
color = Color(0.88, 0.97, 1, 0.65)
offset = Vector3(0.21, 1.02, -0.60)
energy = 1.68
delay = 0.054
extra_layer = true
minimum_quality = 1

[sub_resource type="Resource" id="FlurryEchoB"]
script = ExtResource("3")
event = &"flurry_lines"
shape = 8
duration = 0.22
size = 0.54
end_size = 1.37
accent = Color(0.44, 0.80, 1, 0.48)
color = Color(0.90, 0.96, 1, 0.58)
offset = Vector3(-0.28, 0.91, -0.80)
energy = 1.46
delay = 0.108
extra_layer = true
minimum_quality = 2

[sub_resource type="Resource" id="ShieldBash"]
script = ExtResource("2")
id = &"shield_bash"
label = "Shield bash (preview)"
motion = 4
anticipation = &"pre_fast"
main = &"guard_flare"
impact = &"hit_guard"
aftermath = &"wake_metal"
windup = 0.16
active = 0.17
contact_time = 0.075
weight = 1.12

[resource]
script = ExtResource("1")
cues = Array[ExtResource("2")]([SubResource("Cue0"), SubResource("Cue1"), SubResource("Cue2"), SubResource("Cue3"), SubResource("Cue4"), SubResource("Cue5"), SubResource("Cue6"), SubResource("Cue7"), SubResource("Cue8"), SubResource("Cue9"), SubResource("Cue10"), SubResource("Cue11"), SubResource("Cue12"), SubResource("Cue13"), SubResource("Cue14"), SubResource("Cue15"), SubResource("Cue16"), SubResource("Cue17"), SubResource("Cue18"), SubResource("Cue19"), SubResource("Cue20"), SubResource("Cue21"), SubResource("Cue22"), SubResource("Cue23"), SubResource("ChargeThrust"), SubResource("ShieldBash")])
layers = Array[ExtResource("3")]([SubResource("Layer0"), SubResource("Layer1"), SubResource("Layer2"), SubResource("Layer3"), SubResource("Layer4"), SubResource("Layer5"), SubResource("Layer6"), SubResource("Layer7"), SubResource("Layer8"), SubResource("Layer9"), SubResource("Layer10"), SubResource("Layer11"), SubResource("Layer12"), SubResource("Layer13"), SubResource("Layer14"), SubResource("Layer15"), SubResource("Layer16"), SubResource("Layer17"), SubResource("Layer18"), SubResource("Layer19"), SubResource("Layer20"), SubResource("Layer21"), SubResource("Layer22"), SubResource("Layer23"), SubResource("Layer24"), SubResource("Layer25"), SubResource("Layer26"), SubResource("Layer27"), SubResource("Layer28"), SubResource("Layer29"), SubResource("Layer30"), SubResource("Layer31"), SubResource("Layer32"), SubResource("Layer33"), SubResource("Layer34"), SubResource("Layer35"), SubResource("Layer36"), SubResource("Layer37"), SubResource("Layer38"), SubResource("Layer39"), SubResource("Layer40"), SubResource("Layer41"), SubResource("Layer42"), SubResource("Layer43"), SubResource("Layer44"), SubResource("Layer45"), SubResource("Layer46"), SubResource("Layer47"), SubResource("Layer48"), SubResource("Layer49"), SubResource("FlurryEchoA"), SubResource("FlurryEchoB")])
weapon_colors = {&"sword": Color(0.36, 0.72, 1, 1), &"greatsword": Color(0.37, 0.68, 1, 1), &"spear": Color(0.37, 0.91, 0.76, 1)}
enchant_colors = {&"light": Color(1, 0.76, 0.30, 1), &"dark": Color(0.67, 0.36, 1, 1)}
tier_scale = 0.032
tier_energy = 0.085
brightness_cap = 3.7
camera_trauma_decay = 2.45
camera_shake = Vector2(0.20, 0.12)
camera_push = 0.26
flash_time = 0.029
light_time = 0.095
light_energy = 1.12
light_range = 2.9
cull_distance = 24.0
view_margin = 0.11
impact_particle_counts = PackedInt32Array(0, 10, 18)
impact_emitter_limit = 3
rock_counts = PackedInt32Array(0, 4, 8)
rock_limit = 20
spark_lifetime = 0.31
spark_velocity = Vector2(3.1, 6.4)
spark_drag = 3.6
spark_gravity = 3.9
rock_lifetime = 0.47
rock_gravity = 13.5
stone_tint = Color(0.58, 0.49, 0.38, 1)
dark_dust_tint = Color(0.42, 0.18, 0.61, 1)
impact_slow_rate = 0.08
charge_inflow_speed = 3.5
charge_inflow_radius = 0.46
flurry_screen_time = 0.25
contact_offset = 0.38
````

## `effects/ribbon_settings.gd`

````gdscript
extends Resource

@export var span: float
@export var sample_limit: int
@export var subdivisions: PackedInt32Array
@export var min_sample_distance: float
@export var core_width: float
@export var bloom_width: float
@export var smear_speed: float
@export var smear_gain: float
@export var brightness: float
@export var opacity: float
@export var noise: NoiseTexture2D
````

## `network/duel_session.gd`

````gdscript
extends Node

const Player = preload("res://player/player.gd")
const Combat = preload("res://combat/fighter_combat.gd")
const State = Combat.State
const Command = Combat.Command
const PORT_BASE := 20000
const PORT_SPAN := 40000
const NETWORK_STRIDE := 2
const INPUT_TIMEOUT_TICKS := 30

signal visual(kind: StringName, point: Vector3, direction: Vector3, power: int, fighter: int, tier: int)
@onready var first: Player = $"../Player"
@onready var second: Player = $"../Dummy"

@export var preview_mode := false

var local: Player
var _presentation_loadout: Array = []
var guest := false
var host := false
var connected := false
var practice_enemy := false
var status := "Practice"
var room := ""
var score := Vector2i.ZERO
var round_status := ""
var _next_round := 0
var latest_host_tick := 0
var server_ack := 0
var sent_input := 0
var _clock := 0
var _remote_id := 0
var _guest_weapon: StringName = &"sword"
var _practice_rival: StringName = &"sword"
var _last_client_tick := 0
var _practice_clock := 0
var _spawn_a: Vector3
var _spawn_b: Vector3

func _ready() -> void:
	process_physics_priority = 100
	_spawn_a = first.position
	_spawn_b = second.position
	local = first
	first.combat.opponent = second
	second.combat.opponent = first
	first.combat.effect.connect(_relay_effect.bind(0))
	second.combat.effect.connect(_relay_effect.bind(1))
	_reset()
	if preview_mode:
		first.simulated = false
		second.simulated = false
		first.set_physics_process(false)
		second.set_physics_process(false)
		first.set_process(false)
		second.set_process(false)
		set_physics_process(false)
		return
	var args := _arguments()
	if not get_tree().has_meta("presentation_lab_launched"):
		var lab := ""
		if args.has("vfx-lab"):
			lab = "res://effects/lab/vfx_lab.tscn"
		elif args.has("character-lab"):
			lab = "res://characters/lab/character_lab.tscn"
		if not lab.is_empty():
			get_tree().set_meta("presentation_lab_launched", true)
			get_tree().call_deferred("change_scene_to_file", lab)
			return
	first.combat.equip(StringName(args.get("weapon", "sword")))
	second.combat.equip(StringName(args.get("rival-weapon", "sword")))
	_practice_rival = second.combat.weapon.id
	if args.has("tier"):
		_set_loadout(int(args["tier"]), StringName(args.get("enchant", "none")))
	if args.has("trace"):
		first.combat.trace = true
		second.combat.trace = true
	if args.has("host"):
		start_host(args["host"], String(args.get("bind", "127.0.0.1")))
	elif args.has("join"):
		start_guest(args["join"], String(args.get("ip", "127.0.0.1")))

func _arguments() -> Dictionary:
	var args: Dictionary = {}
	for arg in OS.get_cmdline_user_args():
		var entry := arg.trim_prefix("--").split("=", true, 1)
		args[entry[0]] = entry[1] if entry.size() > 1 else ""
	return args

func _set_loadout(tier: int, enchant: StringName) -> void:
	for fighter: Player in [first, second]:
		fighter.combat.tier = clampi(tier, 0, fighter.combat.rules.tier_damage_gain.size() - 1)
		fighter.combat.enchant = enchant if enchant in [&"light", &"dark"] else &"none"

func select_weapon(id: StringName, rival := false) -> void:
	if host or guest:
		return
	var fighter := second if rival else first
	if fighter.combat.equip(id):
		if rival:
			_practice_rival = id
		_reset()

func _cycle_weapon(rival: bool) -> void:
	var fighter := second if rival else first
	var ids := Combat.WEAPONS.keys()
	select_weapon(ids[(ids.find(fighter.combat.weapon.id) + 1) % ids.size()], rival)

func _valid_code(code: String) -> bool:
	if code.length() != 6:
		return false
	for i in range(code.length()):
		if code.unicode_at(i) < 48 or code.unicode_at(i) > 57:
			return false
	return true

func _port(code: String) -> int:
	return PORT_BASE + int(code) % PORT_SPAN

func start_host(code: String, address := "127.0.0.1") -> void:
	if host or guest:
		return
	if not _valid_code(code):
		status = "Enter a six-digit room code"
		return
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(address)
	var error := peer.create_server(_port(code), 1, 3)
	if error != OK:
		status = "Host failed (%s)" % error
		return
	room = code
	host = true
	practice_enemy = false
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_disconnected.connect(_peer_left)
	status = "Host · %s · waiting" % room
	print(status)

func start_guest(code: String, address: String) -> void:
	if host or guest:
		return
	if not _valid_code(code):
		status = "Enter a six-digit room code"
		return
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, _port(code), 3)
	if error != OK:
		status = "Join failed (%s)" % error
		return
	room = code
	_guest_weapon = first.combat.weapon.id
	guest = true
	first.local_control = false
	second.local_control = true
	first.ui_open = false
	second.ui_open = false
	latest_host_tick = 0
	sent_input = 0
	first.simulated = false
	second.simulated = false
	local = second
	second.yaw.rotation.y = PI
	second.activate_camera()
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(_join)
	multiplayer.connection_failed.connect(_leave_guest)
	multiplayer.server_disconnected.connect(_leave_guest)
	status = "Connecting · %s" % room

func _join() -> void:
	_request_room.rpc_id(1, room, _guest_weapon)

@rpc("any_peer", "call_remote", "reliable", 0)
func _request_room(code: String, weapon_id: StringName) -> void:
	if not host:
		return
	var sender := multiplayer.get_remote_sender_id()
	if code != room or _remote_id != 0 or not Combat.WEAPONS.has(weapon_id):
		_room_response.rpc_id(sender, false)
		return
	second.combat.equip(weapon_id)
	_remote_id = sender
	connected = true
	server_ack = 0
	_last_client_tick = _clock
	_reset_match()
	_room_response.rpc_id(sender, true)
	status = "Host · %s · connected" % room
	print(status)

@rpc("authority", "call_remote", "reliable", 0)
func _room_response(allowed: bool) -> void:
	if not guest:
		return
	if not allowed:
		_leave_guest()
		return
	connected = true
	status = "Client · %s · connected" % room
	print(status)

func _peer_left(id: int) -> void:
	if id != _remote_id:
		return
	_remote_id = 0
	connected = false
	status = "Host · %s · opponent left" % room
	server_ack = 0
	second.combat.equip(_practice_rival)
	_reset_match()

func _leave_guest() -> void:
	if not guest:
		return
	guest = false
	connected = false
	multiplayer.multiplayer_peer = null
	first.local_control = true
	first.ui_open = false
	second.local_control = false
	second.ui_open = false
	first.simulated = true
	second.simulated = true
	local = first
	first.combat.equip(_guest_weapon)
	second.combat.equip(_practice_rival)
	first.activate_camera()
	_reset_match()
	status = "Disconnected · practice"

func _physics_process(_delta: float) -> void:
	_clock += 1
	if Input.is_action_just_pressed(&"trace_combat"):
		local.combat.trace = not local.combat.trace
		if not guest:
			second.combat.trace = local.combat.trace
	if guest:
		if connected:
			var edges := local.drain_edges()
			if not edges.is_empty() or _clock % NETWORK_STRIDE == 0:
				var levels := local.input_levels()
				sent_input += 1
				_receive_input.rpc_id(1, sent_input, levels[0], levels[1], levels[2], edges)
		else:
			local.drain_edges()
		return
	if Input.is_action_just_pressed(&"reset_practice") and not local.ui_open:
		_reset_match()
	if not host:
		_update_practice()
	elif connected and _clock - _last_client_tick == INPUT_TIMEOUT_TICKS:
		second.receive_levels(Vector2.ZERO, PI, false, [[Command.CANCEL, Vector2.ZERO, PI, false]])
	first.combat.resolve_hits()
	second.combat.resolve_hits()
	if host and connected:
		_update_round()
	latest_host_tick = _clock
	if connected and _clock % NETWORK_STRIDE == 0:
		_receive_world.rpc_id(_remote_id, _clock, server_ack, first.snapshot(), second.snapshot(), score, round_status)

func _update_practice() -> void:
	if not local.ui_open:
		if Input.is_action_just_pressed(&"select_weapon"):
			_cycle_weapon(false)
		if Input.is_action_just_pressed(&"select_dummy_weapon"):
			_cycle_weapon(true)
	if Input.is_action_just_pressed(&"practice_enemy"):
		practice_enemy = not practice_enemy
		_practice_clock = 0
		if not practice_enemy:
			second.receive_levels(Vector2.ZERO, PI, false, [[Command.CANCEL, Vector2.ZERO, PI, false]])
	if Input.is_action_just_pressed(&"practice_tier"):
		_set_loadout((first.combat.tier + 1) % first.combat.rules.tier_damage_gain.size(), first.combat.enchant)
	if Input.is_action_just_pressed(&"practice_enchant"):
		_set_loadout(first.combat.tier, &"dark" if first.combat.enchant == &"light" else &"light")
	if not practice_enemy or second.combat.state == State.DEAD:
		return
	_practice_clock += 1
	var distance := second.global_position.distance_to(first.global_position)
	var approach := Vector2.UP if distance > 1.50 else Vector2.ZERO
	var edges: Array = []
	if _practice_clock % 105 == 65 and distance < 2.7:
		edges.append([Command.ATTACK_DOWN, Vector2.ZERO, PI, true])
	elif _practice_clock % 105 == 68:
		edges.append([Command.ATTACK_UP, Vector2.ZERO, PI, true])
	second.receive_levels(approach, PI, true, edges)

func _update_round() -> void:
	if _next_round > _clock:
		return
	if _next_round != 0:
		_next_round = 0
		round_status = ""
		_reset()
	if not round_status.is_empty():
		return
	var blue_down := first.combat.state == State.DEAD
	var red_down := second.combat.state == State.DEAD
	if not blue_down and not red_down:
		return
	first.combat.finish_round()
	second.combat.finish_round()
	first.simulated = false
	second.simulated = false
	if blue_down and red_down:
		round_status = "Draw"
	elif blue_down:
		score.y += 1
		round_status = "Red takes the round"
	else:
		score.x += 1
		round_status = "Blue takes the round"
	_present_round_result(round_status)
	if maxi(score.x, score.y) >= first.combat.rules.wins_required:
		round_status = "Blue wins the match" if score.x > score.y else "Red wins the match"
	else:
		_next_round = _clock + ceili(first.combat.rules.round_pause * Engine.physics_ticks_per_second)

func _present_round_result(label: String) -> void:
	if label.begins_with("Blue"):
		first.show_victory()
	elif label.begins_with("Red"):
		second.show_victory()

func _reset_match() -> void:
	score = Vector2i.ZERO
	round_status = ""
	_next_round = 0
	_reset()

func _reset() -> void:
	first.simulated = not guest
	second.simulated = not guest
	first.reset_at(_spawn_a, Vector3.FORWARD)
	second.reset_at(_spawn_b, Vector3.BACK)
	if not preview_mode:
		first.begin_round_presentation()
		second.begin_round_presentation()

@rpc("any_peer", "call_remote", "reliable", 0)
func _receive_input(sequence: int, move: Vector2, angle: float, locked: bool, edges: Array) -> void:
	if not host or not connected or multiplayer.get_remote_sender_id() != _remote_id:
		return
	if sequence <= server_ack or not move.is_finite() or not is_finite(angle) or edges.size() > Player.EDGE_LIMIT:
		return
	var validated: Array = []
	for edge in edges:
		if not edge is Array or edge.size() != 4:
			return
		if not edge[0] is int or not edge[1] is Vector2 or not edge[2] is float or not edge[3] is bool:
			return
		if edge[0] < 0 or edge[0] >= Command.size() or not edge[1].is_finite() or not is_finite(edge[2]):
			return
		validated.append([edge[0], edge[1].limit_length(), wrapf(edge[2], -PI, PI), edge[3]])
	_last_client_tick = _clock
	server_ack = sequence
	second.receive_levels(move.limit_length(), wrapf(angle, -PI, PI), locked, validated)

# Snapshots carry authoritative position, facing, state, damage results, attack phase,
# gear, consumed input sequence, armor state and cooldowns. The client does not decrement cooldown.
@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _receive_world(tick: int, ack: int, a: Array, b: Array, round_score: Vector2i, round_label: String) -> void:
	if not guest or not connected or tick <= latest_host_tick:
		return
	latest_host_tick = tick
	server_ack = ack
	score = round_score
	if round_label != round_status:
		if round_label.is_empty():
			first.begin_round_presentation()
			second.begin_round_presentation()
		else:
			_present_round_result(round_label)
	round_status = round_label
	first.observe(a)
	second.observe(b)

func _relay_effect(kind: StringName, point: Vector3, direction: Vector3, power: int, fighter: int) -> void:
	var fight := first.combat if fighter == 0 else second.combat
	var gear := [fight.weapon.id, fight.enchant]
	if host and connected and (kind != &"parry_denied" or fighter == 1):
		_receive_effect.rpc_id(_remote_id, kind, point, direction, power, fighter, fight.tier, gear)
	_emit_visual(kind, point, direction, power, fighter, fight.tier, gear)

@rpc("authority", "call_remote", "reliable", 2)
func _receive_effect(kind: StringName, point: Vector3, direction: Vector3, power: int, fighter: int, tier: int, gear: Array) -> void:
	if guest and connected:
		_emit_visual(kind, point, direction, power, fighter, tier, gear)

func _emit_visual(kind: StringName, point: Vector3, direction: Vector3, power: int, fighter: int, tier: int, gear: Array) -> void:
	_presentation_loadout = [fighter, gear]
	visual.emit(kind, point, direction, power, fighter, tier)
	_presentation_loadout.clear()

func effect_loadout(fighter: int) -> Array:
	if not _presentation_loadout.is_empty() and _presentation_loadout[0] == fighter:
		return _presentation_loadout[1]
	var fight := first.combat if fighter == 0 else second.combat
	return [fight.weapon.id, fight.enchant]

func ping_ms() -> int:
	if not connected:
		return 0
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var transport := peer.get_peer(1 if guest else _remote_id)
	return int(transport.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)) if transport != null else 0
````

## `player/duelist_model.gd`

````gdscript
extends Node3D

const Meshes = preload("res://characters/duelist_meshes.gd")
const Palette = preload("res://characters/duelist_palette.gd")
const Kit = preload("res://characters/duelist_kit.gd")
const KITS = [preload("res://characters/data/knight.tres"), preload("res://characters/data/heavy.tres"),
	preload("res://characters/data/scout.tres")]
const PALETTES = [preload("res://characters/data/azure.tres"), preload("res://characters/data/garnet.tres")]
const WEAPONS = [&"sword", &"greatsword", &"spear"]
const Animator = preload("res://characters/duelist_animator.gd")
const Style = preload("res://characters/duelist_style.gd")
const TOON = preload("res://characters/duelist_toon.gdshader")
const OUTLINE = preload("res://characters/duelist_outline.gdshader")
const BLOB = preload("res://characters/blob_shadow.gdshader")
@export var settings: Style = preload("res://characters/data/duelist_style.tres")
var studio_ground := false

var outlines := true
var shadows := true
var secondary_motion := true
var _blob: MeshInstance3D
var _hit := 0.0
var _shown_hit := 0.0
var _line_tint := Color.TRANSPARENT
var _line_light := -1.0
var _charge := -1

var rig: Skeleton3D
var animator: Animator
var _spring_angle := 0.0
var _spring_velocity := 0.0
var _attachments: Dictionary = {}
var _indices: Dictionary = {}
var _parts: Array[MeshInstance3D] = []
var _outline_parts: Array[MeshInstance3D] = []
var _trim: Array[MeshInstance3D] = []
var _jewels: Array[MeshInstance3D] = []
var _materials: Dictionary = {}
var _overrides: Dictionary = {}
var _outline: ShaderMaterial
var _armored := false
var _weapon: StringName = &"sword"
var _team := 0
var _base := 0
var _rank := 0
var _enchant: StringName = &"none"

func _ready() -> void:
	_make_rig()
	_setup_surface()
	_rebuild()
	animator = Animator.new()
	animator.name = "Presentation"
	animator.rig = rig
	add_child(animator)

func _make_rig() -> void:
	rig = Skeleton3D.new()
	rig.name = "Rig"
	add_child(rig)
	_bone(&"hips", &"", Vector3(0, 0.86, 0))
	_bone(&"chest", &"hips", Vector3(0, 0.27, 0))
	_bone(&"head", &"chest", Vector3(0, 0.46, 0))
	_bone(&"cape", &"chest", Vector3(0, 0.23, 0.22))
	_bone(&"cape_tip", &"cape", Vector3(0, -0.43, 0.04))
	_bone(&"scarf", &"head", Vector3(-0.12, -0.08, 0.13))
	for direction in [-1, 1]:
		var suffix := "r" if direction > 0 else "l"
		_bone(StringName("upper_arm_" + suffix), &"chest", Vector3(direction * 0.36, 0.19, 0))
		_bone(StringName("forearm_" + suffix), StringName("upper_arm_" + suffix), Vector3(0, -0.25, -0.018))
		_bone(StringName("hand_" + suffix), StringName("forearm_" + suffix), Vector3(0, -0.20, -0.02))
		_bone(StringName("thigh_" + suffix), &"hips", Vector3(direction * 0.138, -0.055, 0))
		_bone(StringName("calf_" + suffix), StringName("thigh_" + suffix), Vector3(0, -0.366, 0))
		_bone(StringName("foot_" + suffix), StringName("calf_" + suffix), Vector3(0, -0.339, 0))
	rig.reset_bone_poses()

func _bone(label: StringName, parent: StringName, point: Vector3) -> void:
	var index := rig.get_bone_count()
	rig.add_bone(label)
	if not parent.is_empty():
		rig.set_bone_parent(index, _indices[parent])
	rig.set_bone_rest(index, Transform3D(Basis.IDENTITY, point))
	_indices[label] = index
	var socket := BoneAttachment3D.new()
	socket.name = "Socket_" + str(label)
	rig.add_child(socket)
	socket.bone_idx = index
	_attachments[label] = socket

func mount_weapon(socket: Node3D) -> void:
	socket.reparent(_attachments[&"hand_r"], false)
	socket.position = Vector3(0, -0.037, -0.045)

func set_cloth(color: Color) -> void:
	set_cosmetics(_weapon, 1 if color.r > color.b else 0, 0, _rank, _enchant)

func set_cosmetics(weapon_id: StringName, team: int, equipment: int, tier: int, enchant_id: StringName) -> void:
	var base := clampi(equipment - 1 if equipment > 0 else WEAPONS.find(weapon_id), 0, KITS.size() - 1)
	team = clampi(team, 0, PALETTES.size() - 1)
	var rebuild := base != _base or team != _team or weapon_id != _weapon
	_base = base
	_team = team
	_weapon = weapon_id
	var upgrade_changed := tier != _rank or enchant_id != _enchant
	_rank = tier
	_enchant = enchant_id
	if rebuild:
		_rebuild()
	elif upgrade_changed:
		_update_upgrade_parts()

func preview_part(slot: int, variant: int) -> void:
	if int(_overrides.get(slot, 0)) == variant:
		return
	if variant == 0:
		_overrides.erase(slot)
	else:
		_overrides[slot] = variant
	_rebuild()

func preview_part_variant(slot: int) -> int:
	return _overrides.get(slot, 0)

func _kit(slot: int) -> Kit:
	var variant := preview_part_variant(slot)
	return KITS[_base if variant == 0 or variant == 4 else variant - 1]

func _visible_slot(slot: int) -> bool:
	return _overrides.get(slot, 0) != 4

func _rebuild() -> void:
	for part in _parts:
		part.get_parent().remove_child(part)
		part.queue_free()
	_parts.clear()
	_outline_parts.clear()
	_trim.clear()
	_jewels.clear()
	_materials.clear()
	_build_materials(PALETTES[_team])
	if _visible_slot(0):
		_body(_kit(0))
	if _visible_slot(1):
		_helmet(_kit(1))
	if _visible_slot(2):
		_shoulders(_kit(2))
	if _visible_slot(3):
		_chest_plate(_kit(3))
	if _visible_slot(4):
		_bracers(_kit(4))
	if _visible_slot(5):
		_greaves(_kit(5))
	if _visible_slot(6):
		_cape(_kit(6))
	if _visible_slot(7):
		_belt(_kit(7))
	if _weapon == &"sword":
		_shield()
	_update_upgrade_parts()
	_shown_hit = -1.0

func _setup_surface() -> void:
	_outline = ShaderMaterial.new()
	_outline.shader = OUTLINE
	_outline.set_shader_parameter("thickness", settings.line_width)
	_blob = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = settings.shadow_size
	_blob.mesh = plane
	var material := ShaderMaterial.new()
	material.shader = BLOB
	material.set_shader_parameter("opacity", settings.shadow_opacity)
	_blob.material_override = material
	_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_blob)
	_blob.top_level = true

func _build_materials(palette: Palette) -> void:
	for key in [&"cloth", &"cloth_shadow", &"metal", &"edge", &"leather", &"lining", &"skin", &"emblem", &"enamel", &"ink"]:
		var material := ShaderMaterial.new()
		material.shader = TOON
		material.set_shader_parameter("base_tint", palette.get(key))
		material.set_shader_parameter("rim_tint", settings.rim_color)
		material.set_shader_parameter("rim_power", settings.rim_strength)
		material.set_shader_parameter("low_band", settings.low_band)
		material.set_shader_parameter("high_band", settings.high_band)
		material.set_shader_parameter("softness", settings.softness)
		material.set_shader_parameter("shadow_value", settings.shadow_value)
		material.set_shader_parameter("metal_grade", 0.86 if key in [&"metal", &"edge"] else (0.30 if key == &"enamel" else 0.08))
		material.set_shader_parameter("metal_gloss", settings.metal_gloss)
		_materials[key] = material


func _body(kit: Kit) -> void:
	_round(&"chest", Vector3(0, 0.02, 0), kit.torso_scale, &"cloth")
	_round(&"chest", Vector3(0, 0.29, 0), Vector3(0.31, 0.15, 0.29), &"cloth_shadow")
	_round(&"hips", Vector3(0, 0.027, 0), Vector3(kit.belt_width, 0.28, 0.33), &"cloth_shadow")
	var skirt := Vector3(kit.tabard_width, 0.38, 0.074)
	_plate(&"hips", Vector3(0, -0.147, -0.16), skirt, &"cloth", &"chest")
	_part(&"hips", Meshes.cube(), Vector3(0, -0.23, -0.205), Vector3(kit.tabard_width * 0.74, 0.045, 0.012), &"emblem")
	for suffix in ["l", "r"]:
		_round(StringName("upper_arm_" + suffix), Vector3(0, -0.12, 0), Vector3(0.20, 0.34, 0.22), &"cloth_shadow")
		_round(StringName("forearm_" + suffix), Vector3(0, -0.085, 0), Vector3(0.16, 0.27, 0.17), &"leather")
		_round(StringName("hand_" + suffix), Vector3(0, -0.038, -0.028), Vector3(0.155, 0.17, 0.148), &"leather")
		_round(StringName("thigh_" + suffix), Vector3(0, -0.16, 0.01), Vector3(0.235, 0.44, 0.27), &"cloth_shadow")
		_round(StringName("calf_" + suffix), Vector3(0, -0.13, 0.014), Vector3(0.16, 0.39, 0.21), &"leather")
		_round(StringName("foot_" + suffix), Vector3(0, 0.004, -0.087), Vector3(0.196, 0.143, 0.34), &"leather")
		_round(StringName("foot_" + suffix), Vector3(0, -0.019, -0.159), Vector3(0.19, 0.10, 0.21), &"metal")

func _helmet(kit: Kit) -> void:
	var kind := kit.helmet_variant
	var scale := Vector3(0.38, 0.41, 0.37) if kind == 0 else (Vector3(0.44, 0.45, 0.41) if kind == 1 else Vector3(0.37, 0.40, 0.36))
	_round(&"head", Vector3(0, 0.048, 0.018), scale, &"cloth_shadow" if kind == 2 else &"metal")
	if kind == 2:
		_round(&"head", Vector3(0, 0.027, -0.148), Vector3(0.247, 0.251, 0.127), &"skin")
		_round(&"head", Vector3(0, -0.10, -0.082), Vector3(0.316, 0.15, 0.285), &"cloth")
		for direction in [-1, 1]:
			_round(&"head", Vector3(direction * 0.058, 0.056, -0.205), Vector3(0.041, 0.036, 0.022), &"ink")
		_part(&"scarf", Meshes.cloth_piece(false), Vector3.ZERO, Vector3(0.26, 0.34, 0.25), &"cloth")
		_round(&"head", Vector3(0.035, 0.183, 0.057), Vector3(0.31, 0.15, 0.27), &"cloth")
	else:
		_plate(&"head", Vector3(0, 0.04, -0.157), Vector3(scale.x * 0.85, 0.30, 0.12), &"ink", &"chest")
		_plate(&"head", Vector3(0, -0.028, -0.186), Vector3(scale.x * 0.75, 0.173, 0.11), &"metal", &"chest")
		_round(&"head", Vector3(0, 0.111, -0.16), Vector3(scale.x * 0.88, 0.092, 0.15), &"edge")
		for direction in [-1, 1]:
			_round(&"head", Vector3(direction * scale.x * 0.47, 0.006, -0.015), Vector3(0.074, 0.20, 0.198), &"metal",
				Vector3(0, direction * 0.13, direction * 0.25))
		if kind == 1:
			_plate(&"head", Vector3(0, 0.139, 0.021), Vector3(0.09, 0.25, 0.32), &"cloth", &"diamond")
		else:
			_round(&"head", Vector3(0, 0.217, 0.05), Vector3(0.089, 0.094, 0.16), &"edge")
		_jewels.append(_plate(&"head", Vector3(0, 0.113, -0.239), Vector3(0.059, 0.085, 0.052), &"enamel", &"diamond"))

func _shoulders(kit: Kit) -> void:
	for direction in [-1, 1]:
		var arm := &"upper_arm_r" if direction > 0 else &"upper_arm_l"
		var point := Vector3(direction * 0.028, 0.01, 0.01)
		_round(arm, point, kit.shoulder_scale, &"metal", Vector3(0, 0, direction * 0.25))
		var rim := kit.shoulder_scale * Vector3(1.02, 0.31, 0.96)
		_round(arm, point + Vector3(direction * 0.019, -0.069, -0.015), rim, &"edge", Vector3(0, 0, direction * 0.26))
		if kit.chest_layers >= 2:
			_round(arm, point + Vector3(direction * 0.014, -0.12, 0.014),
				kit.shoulder_scale * Vector3(0.82, 0.55, 0.85), &"metal", Vector3(0, 0, direction * 0.15))
		_trim.append(_plate(arm, point + Vector3(direction * 0.028, 0.017, -kit.shoulder_scale.z * 0.51),
			Vector3(0.076, 0.086, 0.035), &"edge", &"diamond"))

func _chest_plate(kit: Kit) -> void:
	var size := kit.torso_scale * Vector3(0.88, 0.91, 0.58)
	var z := -kit.torso_scale.z * 0.37
	_plate(&"chest", Vector3(0, 0.025, z), size, &"edge", &"chest")
	_plate(&"chest", Vector3(0, 0.030, z - 0.025), size * Vector3(0.91, 0.91, 0.91), &"metal", &"chest")
	for i in range(kit.chest_layers - 1):
		_plate(&"chest", Vector3(0, -0.144 - i * 0.052, z - 0.026),
			Vector3(size.x * (0.80 - i * 0.09), 0.135, 0.088), &"metal", &"chest")
	_emblem(&"chest", Vector3(0, 0.055, z - size.z * 0.52 - 0.039), 0.155)
	_jewels.append(_plate(&"chest", Vector3(0, 0.172, z - size.z * 0.45 - 0.025),
		Vector3(0.052, 0.065, 0.045), &"enamel", &"diamond"))

func _bracers(kit: Kit) -> void:
	for arm in [&"forearm_l", &"forearm_r"]:
		_round(arm, Vector3(0, -0.121, -0.036), kit.bracer_scale, &"metal")
		_round(arm, Vector3(0, -0.188, -0.036), kit.bracer_scale * Vector3(1.04, 0.23, 1.04), &"edge")
		_trim.append(_plate(arm, Vector3(0, -0.11, -0.145), Vector3(0.078, 0.107, 0.029), &"edge", &"diamond"))

func _greaves(kit: Kit) -> void:
	for leg in [&"calf_l", &"calf_r"]:
		_round(leg, Vector3(0, -0.128, -0.076), kit.greave_scale, &"metal")
		_plate(leg, Vector3(0, -0.012, -0.145), Vector3(kit.greave_scale.x * 0.94, 0.15, 0.063), &"edge", &"chest")

func _cape(kit: Kit) -> void:
	if not kit.has_cape:
		return
	_part(&"cape", Meshes.cloth_piece(false), Vector3(0, 0, 0), Vector3(kit.cape_span, 0.43, 0.42), &"cloth_shadow")
	_part(&"cape_tip", Meshes.cloth_piece(true), Vector3(0, 0.005, -0.038),
		Vector3(kit.cape_span, 0.51 if kit.wide_cape else 0.43, 0.42), &"cloth")
	for direction in [-1, 1]:
		_round(&"chest", Vector3(direction * 0.21, 0.22, -0.106), Vector3(0.079, 0.082, 0.071), &"edge")

func _belt(kit: Kit) -> void:
	_round(&"hips", Vector3(0, 0.012, 0), Vector3(kit.belt_width + 0.031, 0.116, 0.389), &"leather")
	_plate(&"hips", Vector3(0, 0.012, -0.201), Vector3(0.17, 0.126, 0.08), &"edge", &"chest")
	_plate(&"hips", Vector3(0, 0.007, -0.241), Vector3(0.087, 0.068, 0.033), &"cloth_shadow", &"diamond")
	_round(&"hips", Vector3(-kit.belt_width * 0.45, -0.09, 0.075), Vector3(0.178, 0.21, 0.15), &"leather")

func _shield() -> void:
	_plate(&"forearm_l", Vector3(-0.062, -0.081, -0.20), Vector3(0.49, 0.72, 0.18), &"edge", &"shield")
	_plate(&"forearm_l", Vector3(-0.062, -0.076, -0.242), Vector3(0.433, 0.63, 0.15), &"cloth", &"shield")
	_emblem(&"forearm_l", Vector3(-0.062, -0.079, -0.328), 0.255)
	_jewels.append(_plate(&"forearm_l", Vector3(-0.06, 0.145, -0.297), Vector3(0.072, 0.084, 0.04), &"enamel", &"diamond"))

func _emblem(parent: StringName, position: Vector3, size: float) -> void:
	var diamond: bool = PALETTES[_team].emblem_shape == 1
	var kind := &"diamond" if diamond else &"chevron"
	_plate(parent, position, Vector3(size, size * 0.64, 0.018), &"emblem", kind)
	if not diamond:
		_plate(parent, position + Vector3(0, -size * 0.27, 0.003),
			Vector3(size, size * 0.64, 0.018), &"emblem", kind)

func _update_upgrade_parts() -> void:
	for part in _trim:
		part.visible = _rank >= settings.upgrade_trim
	for part in _jewels:
		part.visible = _rank >= settings.upgrade_jewel
	var enchanted := _rank >= settings.enchant_rank and _enchant in [&"light", &"dark"]
	var tint := settings.light_color if _enchant == &"light" else settings.dark_color
	for key in [&"enamel", &"emblem"]:
		var material := _materials[key] as ShaderMaterial
		material.set_shader_parameter("crest_glow", tint if enchanted else Color.BLACK)
		material.set_shader_parameter("crest_energy",
			(settings.ornament_energy if key == &"enamel" else settings.ornament_energy * 0.31) if enchanted else 0.0)
	_update_line_color()

func _round(parent: StringName, position: Vector3, scale: Vector3, color: StringName, turn := Vector3.ZERO) -> MeshInstance3D:
	return _part(parent, Meshes.rounded(), position, scale, color, turn)

func _plate(parent: StringName, position: Vector3, scale: Vector3, color: StringName, kind: StringName) -> MeshInstance3D:
	return _part(parent, Meshes.plate(kind), position, scale, color)

func _part(parent: StringName, mesh: Mesh, position: Vector3, scale: Vector3, color: StringName, turn := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _materials[color]
	node.position = position
	node.scale = scale
	node.rotation = turn
	if color not in [&"emblem", &"ink", &"enamel"] and mesh != Meshes.cloth_piece(true) and mesh != Meshes.cloth_piece(false):
		_outline_parts.append(node)
		if outlines:
			node.material_overlay = _outline
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_attachments[parent].add_child(node)
	_parts.append(node)
	return node

func set_armor_outline(active: bool, _previous_settings, _simplified: bool) -> void:
	if _armored != active:
		_armored = active
		_update_line_color()

func set_cosmetic_quality(show_outline: bool, show_shadow: bool, show_secondary: bool) -> void:
	secondary_motion = show_secondary
	if shadows != show_shadow:
		shadows = show_shadow
		_blob.visible = shadows
		for part in _parts:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if outlines != show_outline:
		outlines = show_outline
		for part in _outline_parts:
			part.material_overlay = _outline if outlines else null

func hit_flash() -> void:
	_hit = settings.hit_strength
	_update_line_color()

func update_surface(delta: float, charge: int) -> void:
	_charge = charge
	_hit *= exp(-settings.hit_decay * delta)
	if _hit < 0.002:
		_hit = 0.0
	if not is_equal_approx(_shown_hit, _hit):
		_shown_hit = _hit
		for material: ShaderMaterial in _materials.values():
			material.set_shader_parameter("hit_flash", _hit)
	_update_line_color()
	if shadows:
		var ground := 0.001 if studio_ground else settings.ground_y
		var floor_distance := maxf(0.0, global_position.y - ground)
		_blob.global_position = Vector3(global_position.x, ground, global_position.z)
		_blob.scale = Vector3(1.0 + floor_distance * 0.65, 1.0, 1.0 + floor_distance * 0.65)
		(_blob.material_override as ShaderMaterial).set_shader_parameter("opacity",
			settings.shadow_opacity / (1.0 + floor_distance * 3.5))

func _update_line_color() -> void:
	var tint := settings.line_ink
	if _rank >= settings.enchant_rank and _enchant in [&"light", &"dark"]:
		tint = tint.lerp(settings.light_color if _enchant == &"light" else settings.dark_color, 0.53)
	if _charge >= 0:
		tint = tint.lerp(settings.charge_colors[clampi(_charge, 0, settings.charge_colors.size() - 1)], 0.76)
	if _armored:
		tint = tint.lerp(settings.armor_tint, 0.46)
	tint = tint.lerp(Color.WHITE, _hit)
	if not tint.is_equal_approx(_line_tint):
		_line_tint = tint
		_outline.set_shader_parameter("line_color", tint)
	var light := 0.40 if _charge >= 0 or _armored else 0.0
	if not is_equal_approx(light, _line_light):
		_line_light = light
		_outline.set_shader_parameter("outline_light", light)


func preview_animation(clip: StringName, time: float, delta: float) -> void:
	animator.preview(clip, time)
	_apply_stance(clip)
	_animate_secondary(delta, 0.56 if clip in [&"Move", &"Strafe", &"Dodge", &"Rush"] else 0.0, time)
	_ground_feet(clip in [&"Idle", &"Move", &"Strafe", &"Guard"])
	if get_parent().has_method("preview_weapon_pose"):
		get_parent().preview_weapon_pose(clip, animator.phase_marker)

func pose_animation(clip: StringName, position: float, delta: float, speed: float, clock: float) -> void:
	animator.sample(clip, position)
	_apply_stance(clip)
	_animate_secondary(delta, speed, clock)
	_ground_feet(clip in [&"Idle", &"Move", &"Strafe", &"Guard", &"Charge"])

func _apply_stance(clip: StringName) -> void:
	if clip not in [&"Idle", &"Move", &"Strafe"]:
		return
	if _weapon == &"sword":
		_add_bone_rotation(&"upper_arm_l", Vector3(0.44, 0.10, -0.12))
	elif _weapon == &"greatsword":
		_add_bone_rotation(&"upper_arm_r", Vector3(0.27, -0.22, 0.24))
		_add_bone_rotation(&"forearm_r", Vector3(0.43, -0.12, 0.09))
	else:
		_add_bone_rotation(&"upper_arm_r", Vector3(0.50, 0.21, 0.09))
		_add_bone_rotation(&"upper_arm_l", Vector3(0.62, -0.30, -0.04))

func _add_bone_rotation(bone: StringName, angles: Vector3) -> void:
	var index: int = _indices[bone]
	rig.set_bone_pose_rotation(index, rig.get_bone_pose_rotation(index) * Quaternion.from_euler(angles))

func _animate_secondary(delta: float, motion: float, clock: float) -> void:
	if not secondary_motion:
		_spring_angle = 0.0
		_spring_velocity = 0.0
		return
	var dt := clampf(delta, 0.0, 1.0 / 24.0)
	var target := sin(clock * 5.1) * (0.048 + motion * 0.10) - motion * 0.37
	_spring_velocity += ((target - _spring_angle) * settings.spring_strength - _spring_velocity * settings.spring_damping) * dt
	_spring_angle += _spring_velocity * dt
	_add_bone_rotation(&"cape", Vector3(_spring_angle, 0, sin(clock * 4.7) * 0.048))
	_add_bone_rotation(&"cape_tip", Vector3(_spring_angle * 0.62, 0, sin(clock * 5.5) * 0.09))
	_add_bone_rotation(&"scarf", Vector3(_spring_angle * 0.67, 0, sin(clock * 6.3) * 0.11))

func _ground_feet(enabled: bool) -> void:
	for bone in [&"foot_l", &"foot_r"]:
		var index: int = _indices[bone]
		rig.set_bone_pose_position(index, rig.get_bone_rest(index).origin)
	if not enabled:
		return
	rig.force_update_all_bone_transforms()
	for bone in [&"foot_l", &"foot_r"]:
		var index: int = _indices[bone]
		var foot := rig.get_bone_global_pose(index)
		var height := rig.to_global(foot.origin).y
		var desired := maxf(global_position.y, settings.ground_y) + 0.062
		var adjust := desired - height
		if absf(adjust) > settings.foot_limit:
			continue
		var parent := rig.get_bone_global_pose(rig.get_bone_parent(index))
		var rig_offset := rig.global_basis.inverse() * Vector3.UP * adjust
		var pos := rig.get_bone_rest(index).origin + parent.basis.inverse() * rig_offset
		rig.set_bone_pose_position(index, pos)
````

## `player/dummy.tscn`

````ini
[gd_scene load_steps=2 format=3]

[ext_resource type="PackedScene" path="res://player/player.tscn" id="1"]

[node name="Dummy" instance=ExtResource("1")]
local_control = false
banner_slot = 1
costume = Color(0.62, 0.22, 0.19, 1)
````

## `player/player.gd`

````gdscript
extends CharacterBody3D

const ActorAnimator = preload("res://characters/duelist_animator.gd")
const Motion = preload("res://characters/data/duelist_motion.tres")
const PlayerTuning = preload("res://player/player_tuning.gd")
const Combat = preload("res://combat/fighter_combat.gd")
const Command = Combat.Command
const State = Combat.State
const Phase = Combat.Phase
const ARENA_MASK := 1 << 0
const EDGE_LIMIT := 32
const SKILL_INPUTS := {
	&"skill_shoulder": Command.SHOULDER,
	&"skill_sweep": Command.SWEEP,
	&"skill_earth": Command.EARTH,
	&"skill_collapse": Command.COLLAPSE,
}

@export var tuning: PlayerTuning
@export var local_control := true
signal footstep(point: Vector3)

@export var banner_slot := 0
@export var costume := Color("#345d79")
@onready var model: Node3D = $Model
@onready var socket: Marker3D = $Model/WeaponSocket
@onready var armament: Node3D = $Model/WeaponSocket/IronSword
@onready var combat: Combat = $Combat
@onready var yaw: Node3D = $CameraYaw
@onready var pitch: Node3D = $CameraYaw/Pitch
@onready var spring_arm: SpringArm3D = $CameraYaw/Pitch/SpringArm3D
@onready var camera: Camera3D = $CameraYaw/Pitch/SpringArm3D/Camera3D

var simulated := true
var ui_open := false
var lock_target: Node3D
var last_local_edge := "-"
var view_impulse := Vector3.ZERO
var view_push := 0.0
var _visual_stop := 0.0
var _visual_slow := 1.0
var _held_pose: Transform3D
var _presentation_anchor := Vector3.ZERO
var _visual_attack_id := -1
var _visual_phase := -1
var _visual_progress := 0.0
var _visual_locked := false
var _actor_clock := 0.0
var _stride := 0.0
var _stride_beat := -1
var _intro_left := 0.0
var _victory_left := 0.0
var _death_clock := 0.0
var _weapon_dropped := false
var _drop_position := Vector3.ZERO
var _drop_velocity := Vector3.ZERO
var _drop_roll := 0.0
var _mouse_delta := Vector2.ZERO
var _free_pitch: float
var _edges: Array = []
var _attack_sources := {}
var _remote_edges: Array = []
var _remote_move := Vector2.ZERO
var _remote_yaw := 0.0
var _remote_lock := false
var _snapshot_position := Vector3.ZERO
var _snapshot_heading := 0.0
var _has_snapshot := false
var _planar_movement := Vector3.ZERO

func _ready() -> void:
	_free_pitch = deg_to_rad(tuning.initial_pitch_degrees)
	yaw.position.y = tuning.camera_height
	pitch.rotation.x = _free_pitch
	camera.fov = tuning.field_of_view
	spring_arm.spring_length = tuning.arm_length
	spring_arm.margin = tuning.wall_margin
	model.set_cloth(costume)
	model.mount_weapon(socket)
	if local_control:
		activate_camera()

func activate_camera() -> void:
	camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and local_control and is_node_ready():
		_release_mouse()

func _release_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_mouse_delta = Vector2.ZERO
	_attack_sources.clear()
	_edges.clear()
	_queue_edge(Command.CANCEL)

func _input(event: InputEvent) -> void:
	if not local_control or ui_open:
		return
	if event.is_action_pressed(&"release_mouse"):
		_release_mouse()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_delta += event.relative
	if event.is_action(&"attack") and not event.is_echo():
		_capture_attack(event)
	elif event.is_action_pressed(&"dodge"):
		_queue_edge(Command.DODGE)
	elif event.is_action_pressed(&"guard"):
		_queue_edge(Command.GUARD_DOWN)
	elif event.is_action_released(&"guard"):
		_queue_edge(Command.GUARD_UP)
	elif event.is_action_pressed(&"parry"):
		_queue_edge(Command.PARRY)
	elif event.is_action_released(&"parry"):
		_queue_edge(Command.PARRY_UP)
	elif event.is_action_pressed(&"jump_attack"):
		_queue_edge(Command.JUMP)
	else:
		for action in SKILL_INPUTS:
			if event.is_action_pressed(action):
				_queue_edge(SKILL_INPUTS[action])
				break

func _capture_attack(event: InputEvent) -> void:
	var code := 0
	if event is InputEventKey:
		code = event.physical_keycode
	elif event is InputEventJoypadButton:
		code = event.button_index
	var source := "%s/%s/%s" % [event.get_class(), event.device, code]
	var was_held := not _attack_sources.is_empty()
	if event.is_pressed():
		_attack_sources[source] = true
	else:
		_attack_sources.erase(source)
	var held := not _attack_sources.is_empty()
	if held != was_held:
		_queue_edge(Command.ATTACK_DOWN if held else Command.ATTACK_UP)

func _queue_edge(command: int) -> void:
	last_local_edge = Combat.Command.keys()[command]
	# Keep the move and free-look direction observed at this very edge.
	var edge_yaw := yaw.rotation.y
	if not is_instance_valid(lock_target):
		edge_yaw -= _mouse_delta.x * tuning.mouse_sensitivity
	if _edges.size() >= EDGE_LIMIT:
		_edges.clear()
		_edges.append([Command.CANCEL, Vector2.ZERO, edge_yaw, false])
		return
	_edges.append([command, _read_move(), edge_yaw, is_instance_valid(lock_target)])

func drain_edges() -> Array:
	var pending := _edges
	_edges = []
	return pending

func input_levels() -> Array:
	return [_read_move(), yaw.rotation.y, is_instance_valid(lock_target)]

func receive_levels(move: Vector2, heading: float, lock_requested: bool, commands: Array) -> void:
	_remote_move = move
	_remote_yaw = heading
	_remote_lock = lock_requested
	for edge in commands:
		if _remote_edges.size() >= EDGE_LIMIT:
			_remote_edges = [[Command.CANCEL, Vector2.ZERO, heading, false]]
			break
		_remote_edges.append(edge)

func _read_move() -> Vector2:
	if ui_open:
		return Vector2.ZERO
	return Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")

func _physics_process(delta: float) -> void:
	if local_control and not ui_open:
		_update_view(delta)
	if not simulated:
		return
	var levels := input_levels() if local_control else [_remote_move, _remote_yaw, _remote_lock]
	_visual_locked = levels[2]
	var move: Vector2 = levels[0]
	var movement := _world_move(move, levels[1], levels[2])
	var pending := drain_edges() if local_control else _remote_edges.duplicate()
	_remote_edges.clear()
	var commands: Array = []
	for edge in pending:
		var enemy := _target_heading(edge[3])
		var free_forward := Basis(Vector3.UP, edge[2]) * Vector3.FORWARD
		var input_move := _world_move(edge[1], edge[2], edge[3])
		var aim := enemy
		if edge[0] == Command.DODGE or aim.is_zero_approx():
			aim = input_move.normalized()
		if aim.is_zero_approx():
			aim = free_forward
		commands.append([edge[0], edge[1], aim])
	combat.tick(commands, movement, is_on_floor())

	var speed := tuning.strafe_speed if levels[2] else tuning.move_speed
	var scale: float = 1.0 if combat.state == State.CHARGE else combat.weapon.movement_scale
	var desired := movement * speed * combat.movement_scale * scale
	var planar := _planar_movement
	if combat.dash_velocity.is_zero_approx():
		planar = planar.move_toward(desired, tuning.acceleration * delta)
	else:
		planar = combat.dash_velocity
	_planar_movement = planar
	velocity.x = planar.x + combat.knockback.x
	velocity.z = planar.z + combat.knockback.z
	if combat.launch_speed > 0.0:
		velocity.y = combat.launch_speed
	elif not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()
	combat.after_move(is_on_floor())
	if combat.state == State.IDLE or combat.state == State.MOVE:
		var heading := _target_heading(levels[2])
		if heading.is_zero_approx():
			heading = movement
		if not heading.is_zero_approx():
			combat.facing = heading.normalized()

func _process(delta: float) -> void:
	if not simulated and _has_snapshot:
		global_position = global_position.lerp(_snapshot_position, 1.0 - exp(-21.0 * delta))
	model.set_cosmetics(combat.weapon.id, banner_slot, 0, combat.tier, combat.enchant)
	model.update_surface(delta, combat.charge_level if combat.state == State.CHARGE else -1)
	advance_presentation(delta)

func visual_hitstop(seconds: float, slow: float) -> void:
	if _visual_stop <= 0.0:
		_held_pose = model.global_transform
	_visual_stop = maxf(_visual_stop, seconds)
	_visual_slow = slow

func advance_presentation(delta: float) -> void:
	var rate := visual_rate(delta)
	if rate < 1.0:
		_presentation_anchor = _presentation_anchor.lerp(_held_pose.origin - global_position, 1.0 - exp(-80.0 * delta))
	else:
		_presentation_anchor = _presentation_anchor.lerp(Vector3.ZERO, 1.0 - exp(-45.0 * delta))
	model.position = _presentation_anchor
	model.rotation.y = lerp_angle(model.rotation.y, _heading(combat.facing),
		1.0 - exp(-tuning.turn_response * delta * rate)) if simulated else lerp_angle(model.rotation.y,
		_snapshot_heading, 1.0 - exp(-tuning.turn_response * delta * rate))
	var progress := combat.visual_phase_fraction()
	if combat.attack_id != _visual_attack_id or combat.phase != _visual_phase:
		_visual_attack_id = combat.attack_id
		_visual_phase = combat.phase
		if rate >= 1.0:
			_visual_progress = progress
	_visual_progress = lerpf(_visual_progress, progress, 1.0 - exp(-Motion.pose_blend * delta * rate))
	_drive_actor(delta * rate)
	if rate >= 1.0 or combat.phase == Combat.Phase.ACTIVE:
		_update_pose(_visual_progress)
	if combat.state == State.DEAD:
		_advance_drop(delta * Motion.death_visual_rate)
	elif _weapon_dropped:
		_reset_drop()

func visual_rate(delta: float) -> float:
	var rate := _visual_slow if _visual_stop > 0.0 else 1.0
	_visual_stop = maxf(0.0, _visual_stop - delta)
	return rate

func _drive_actor(delta: float) -> void:
	_actor_clock += delta
	_intro_left = maxf(_intro_left - delta, 0.0)
	_victory_left = maxf(_victory_left - delta, 0.0)
	var state := combat.state
	if state not in [State.IDLE, State.MOVE]:
		_intro_left = 0.0
	var clip: StringName
	var t: float
	var stride_gain := 0.0
	match state:
		State.IDLE:
			if _victory_left > 0.0:
				clip = &"Victory"
				t = 1.0 - _victory_left / Motion.result_length
			elif _intro_left > 0.0:
				clip = &"Draw"
				t = 1.0 - _intro_left / Motion.intro_length
			else:
				clip = &"Idle"
				t = fposmod(_actor_clock / Motion.draw_lengths[&"Idle"], 1.0)
				_stride = 0.0
				_stride_beat = -1
		State.MOVE:
			clip = &"Strafe" if _visual_locked else &"Move"
			_stride += delta * Motion.stride_hz * combat.weapon.movement_scale
			t = fposmod(_stride, 1.0)
			stride_gain = 0.76
			var beat := floori(_stride * 2.0)
			if beat > _stride_beat:
				_stride_beat = beat
				footstep.emit(global_position)
		State.CHARGE:
			clip = &"Charge"
			t = fposmod(_actor_clock / Motion.draw_lengths[&"Charge"], 1.0)
		State.DODGE:
			clip = &"Dodge"
			t = clampf(combat.elapsed / combat.rules.dodge_duration, 0.0, 1.0)
			stride_gain = 1.0
		State.GUARD:
			clip = &"Guard"
			t = fposmod(_actor_clock / Motion.draw_lengths[&"Guard"], 1.0)
		State.PARRY:
			clip = &"Parry"
			t = clampf(combat.elapsed / (combat.rules.parry_window + combat.rules.parry_recovery), 0.0, 1.0)
		State.STUN:
			clip = &"Stun"
			t = clampf(combat.elapsed / combat.rules.stun_duration, 0.0, 1.0)
		State.HITSTUN:
			clip = &"Hitstun"
			t = clampf(combat.elapsed / combat.rules.hitstun_duration, 0.0, 1.0)
		State.GUARD_BREAK:
			clip = &"GuardBreak"
			t = clampf(combat.elapsed / combat.rules.guard_break_duration, 0.0, 1.0)
		State.DEAD:
			clip = &"Dead"
			_death_clock += delta * Motion.death_visual_rate
			t = minf(_death_clock / Motion.draw_lengths[&"Dead"], 1.0)
		_:
			clip = ActorAnimator.cue_clip(combat.presentation_cue())
			if state == State.LIGHT_ATTACK and combat.combo == 1 and combat.weapon.id != &"spear":
				clip = &"Light2"
			t = presentation_clip_position(combat.phase, _visual_progress)
			stride_gain = 0.60 if state == State.RUSH_ATTACK else 0.28
	model.pose_animation(clip, t, delta, stride_gain, _actor_clock)

func presentation_clip_position(phase: int, progress: float) -> float:
	if phase == Phase.STARTUP:
		return lerpf(0.0, Motion.startup_end, progress)
	if phase == Phase.ACTIVE:
		return lerpf(Motion.startup_end, Motion.active_end, progress)
	if phase == Phase.RECOVERY:
		return lerpf(Motion.active_end, 1.0, progress)
	return Motion.startup_end

func preview_weapon_pose(clip: StringName, t: float) -> void:
	var progress := clampf(inverse_lerp(Motion.startup_end, Motion.active_end, t), 0.0, 1.0)
	if clip in ActorAnimator.VERTICAL:
		socket.rotation = Vector3(lerpf(-0.8, 1.78, progress), 0.0, -0.26)
	elif clip in ActorAnimator.POINTS:
		socket.rotation = Vector3(lerpf(-0.36, -1.62, progress), 0.0, -0.14)
	elif clip in ActorAnimator.STRIKES:
		socket.rotation = Vector3(0.33, 0.18 + progress * 2.52, -0.86)
	elif clip == &"Charge":
		socket.rotation = Vector3(0.26, -0.61, -0.78)
	elif clip == &"Draw":
		socket.rotation = Vector3(0.23, 0.75 * sin(PI * t), -1.48)
	else:
		socket.rotation_degrees = combat.weapon.rest_rotation_degrees
	if clip == &"Dead" and t > 0.31:
		armament.global_position = global_position + Vector3(0.55, 0.065, -0.19)
		armament.global_rotation = Vector3(1.28, 0.62, 0.0)
	else:
		armament.position = Vector3.ZERO
		armament.rotation = Vector3.ZERO

func begin_round_presentation() -> void:
	_intro_left = Motion.intro_length
	_victory_left = 0.0

func show_victory() -> void:
	_victory_left = Motion.result_length

func _advance_drop(delta: float) -> void:
	if not _weapon_dropped:
		_weapon_dropped = true
		model.rig.force_update_all_bone_transforms()
		_drop_position = armament.global_position
		_drop_velocity = model.global_basis * Motion.drop_velocity
		_drop_roll = 0.35
	_drop_velocity.y -= 9.81 * delta
	_drop_position += _drop_velocity * delta
	var floor: float = model.settings.ground_y + 0.072
	if _drop_position.y <= floor:
		_drop_position.y = floor
		_drop_velocity.y = absf(_drop_velocity.y) * Motion.drop_bounce
		_drop_velocity.x *= 0.47
		_drop_velocity.z *= 0.47
	_drop_roll = move_toward(_drop_roll, 1.54, delta * 6.2)
	armament.global_position = _drop_position
	armament.global_rotation = Vector3(1.47, _heading(combat.facing), _drop_roll)

func _reset_drop() -> void:
	_weapon_dropped = false
	_death_clock = 0.0
	armament.position = Vector3.ZERO
	armament.rotation = Vector3.ZERO

func _update_pose(shown_progress: float) -> void:
	var pose: Vector3 = combat.weapon.rest_rotation_degrees * (PI / 180.0)
	model.rotation.x = 0.0
	var state := combat.state
	var phase := combat.phase
	var progress := shown_progress
	if state == State.CHARGE:
		pose = Vector3(0.3, -0.60, -0.80)
	elif state == State.JUMP_ATTACK and phase == Phase.STARTUP:
		pose = Vector3(-0.35, 0.0, -0.16)
	elif phase == Phase.STARTUP:
		pose = Vector3(0.25, -1.22, -0.82)
	elif phase == Phase.ACTIVE:
		var vertical := state == State.JUMP_ATTACK or combat.back_variant or combat.action_event() == &"earth"
		var sweep := TAU if state == State.CHARGE_ATTACK and combat.tier >= combat.rules.directional_charge_tier and not vertical else 2.65
		if combat.action_event() == &"sweep":
			model.rotation.y = _heading(combat.facing) + TAU * progress
		pose = Vector3(lerpf(-0.8, 2.28, progress), 0.0, -0.32) if vertical else Vector3(
			0.49, 0.26 + sweep * progress, -0.87)
		if not vertical and (combat.weapon.id == &"spear" or state == State.RUSH_ATTACK):
			pose = Vector3(lerpf(-0.4, -1.67, sin(progress * PI * 0.5)), 0.0, -0.09)
	elif state == State.GUARD or state == State.PARRY:
		pose = Vector3(0.55, -0.65, -0.90)
	if combat.action_event() == &"shoulder" and phase != Phase.RECOVERY:
		model.rotation.x = -0.24
		pose = Vector3(0.55, -0.4, -0.9)
	socket.rotation = pose

func _update_view(delta: float) -> void:
	_update_lock()
	var stick := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	var look := _mouse_delta * tuning.mouse_sensitivity + stick * tuning.stick_speed * delta
	_mouse_delta = Vector2.ZERO
	var heading := _target_heading(is_instance_valid(lock_target))
	var target_pitch := _free_pitch
	var weight := 1.0 - exp(-tuning.turn_response * delta)
	if heading.is_zero_approx():
		yaw.rotation.y = wrapf(yaw.rotation.y - look.x, -PI, PI)
		_free_pitch = clampf(_free_pitch - look.y,
			deg_to_rad(tuning.min_pitch_degrees), deg_to_rad(tuning.max_pitch_degrees))
		target_pitch = _free_pitch
	else:
		yaw.rotation.y = lerp_angle(yaw.rotation.y, _heading(heading), weight)
		var distance_weight := clampf(global_position.distance_to(lock_target.global_position) / tuning.far_pitch_distance, 0.0, 1.0)
		target_pitch = deg_to_rad(lerpf(tuning.close_pitch_degrees, tuning.far_pitch_degrees, distance_weight))
	pitch.rotation.x = lerpf(pitch.rotation.x, target_pitch, weight)
	var intro := _intro_left / Motion.intro_length
	camera.h_offset = view_impulse.x + intro * intro * 0.52
	camera.v_offset = view_impulse.y + intro * 0.10
	camera.fov = tuning.field_of_view - view_impulse.z + Motion.intro_fov * intro
	spring_arm.spring_length = tuning.arm_length + view_push

func _target_heading(lock_requested: bool) -> Vector3:
	var target := lock_target if local_control else combat.opponent
	if not lock_requested or not is_instance_valid(target):
		return Vector3.ZERO
	var offset := target.global_position - global_position
	offset.y = 0.0
	return offset.normalized() if offset.length() <= tuning.release_range else Vector3.ZERO

func _world_move(move: Vector2, free_yaw: float, lock_requested: bool) -> Vector3:
	var direction := _target_heading(lock_requested)
	var angle := free_yaw if direction.is_zero_approx() else _heading(direction)
	return Basis(Vector3.UP, angle) * Vector3(move.x, 0, move.y)

func _update_lock() -> void:
	if Input.is_action_just_pressed(&"toggle_lock"):
		lock_target = null if is_instance_valid(lock_target) else _find_target()
	elif is_instance_valid(lock_target) and (global_position.distance_to(lock_target.global_position) > tuning.release_range
			or lock_target.combat.state == State.DEAD):
		lock_target = null

func _heading(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)

func _find_target() -> Node3D:
	var closest: Node3D
	var best_distance := tuning.acquire_range
	for candidate in get_tree().get_nodes_in_group(&"lock_targets"):
		var target := candidate as Node3D
		if target == null or target == self or target.combat.state == State.DEAD:
			continue
		var distance := global_position.distance_to(target.global_position)
		var aim := target.global_position + Vector3.UP * tuning.aim_height
		if distance > best_distance or not camera.is_position_in_frustum(aim):
			continue
		var query := PhysicsRayQueryParameters3D.create(camera.global_position, aim, ARENA_MASK)
		if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			continue
		best_distance = distance
		closest = target
	return closest

func snapshot() -> Array:
	# Presentation fields follow the authoritative movement and combat snapshot.
	return [global_position, _heading(combat.facing), combat.snapshot(), banner_slot, _visual_locked]

func observe(data: Array) -> void:
	_snapshot_position = data[0]
	_snapshot_heading = data[1]
	combat.observe(data[2])
	banner_slot = data[3]
	_visual_locked = data[4]
	if not _has_snapshot:
		global_position = _snapshot_position
		_has_snapshot = true

func reset_at(point: Vector3, heading: Vector3) -> void:
	global_position = point
	_visual_stop = 0.0
	_presentation_anchor = Vector3.ZERO
	model.position = Vector3.ZERO
	_reset_drop()
	_visual_locked = false
	velocity = Vector3.ZERO
	_planar_movement = Vector3.ZERO
	_remote_move = Vector2.ZERO
	_remote_edges.clear()
	_edges.clear()
	_attack_sources.clear()
	lock_target = null
	combat.reset_fighter(heading)
````

## `ui/lock_hud.gd`

````gdscript
extends CanvasLayer

const Player = preload("res://player/player.gd")
const Session = preload("res://network/duel_session.gd")
const Effects = preload("res://effects/duel_effects.gd")
const Combat = preload("res://combat/fighter_combat.gd")

@export var player: Player
@onready var marker: Label = $Marker
@onready var mode: Label = $Panel/Margin/Rows/Mode
@onready var rows: VBoxContainer = $Panel/Margin/Rows
@onready var duel: Session = $"../Session"
@onready var effects: Effects = $"../Effects"

var _stats: Label
var _status: Label
var _skills: Label
var _weapon: OptionButton
var _trace: Label
var _bar: ProgressBar
var _badge: Label
var _options: PanelContainer
var _lab_button: Button
var _character_lab_button: Button
var _quality: OptionButton
var _simple: CheckButton
var _cosmetic_buttons: Array[CheckBox] = []
var _jitter_until := 0

func _ready() -> void:
	_stats = Label.new()
	rows.add_child(_stats)
	_status = Label.new()
	rows.add_child(_status)
	_skills = Label.new()
	rows.add_child(_skills)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(124, 24)
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.show_percentage = false
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_theme_stylebox_override("fill", _style(Color("#5e778d")))
	_bar.add_theme_stylebox_override("background", _style(Color("#302c32")))
	rows.add_child(_bar)
	_badge = Label.new()
	_badge.text = "⬟  PARRY"
	_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bar.add_child(_badge)
	_badge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_trace = Label.new()
	_trace.add_theme_font_size_override("font_size", 13)
	_trace.add_theme_color_override("font_color", Color("#f9d99b"))
	rows.add_child(_trace)
	_make_options()
	duel.visual.connect(_on_effect)

func _apply_cosmetic_quality() -> void:
	for fighter in [duel.first, duel.second]:
		fighter.model.set_cosmetic_quality(_cosmetic_buttons[0].button_pressed,
			_cosmetic_buttons[1].button_pressed, _cosmetic_buttons[2].button_pressed)

func _style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(4)
	return style

func _make_options() -> void:
	_options = PanelContainer.new()
	_options.add_theme_stylebox_override("panel", _style(Color("#222025")))
	add_child(_options)
	_options.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_options.offset_left = -265
	_options.offset_right = -24
	_options.offset_top = 24
	_options.offset_bottom = 24
	var controls := VBoxContainer.new()
	_options.add_child(controls)
	var title := Label.new()
	title.text = "Combat effects"
	controls.add_child(title)
	_quality = OptionButton.new()
	for name in ["Low", "Medium", "High"]:
		_quality.add_item(name)
	_quality.select(effects.quality)
	_quality.item_selected.connect(func(index: int): effects.quality = index)
	controls.add_child(_quality)
	_simple = CheckButton.new()
	_simple.text = "Simplified effects"
	_simple.toggled.connect(func(value: bool): effects.simplified = value)
	controls.add_child(_simple)
	for label in ["Character outlines", "Character shadows", "Cloth motion"]:
		var check := CheckBox.new()
		check.text = label
		check.button_pressed = true
		check.toggled.connect(func(_value: bool): _apply_cosmetic_quality())
		controls.add_child(check)
		_cosmetic_buttons.append(check)
	_weapon = OptionButton.new()
	for id in Combat.WEAPONS:
		var data = Combat.WEAPONS[id]
		_weapon.add_item(data.label)
		_weapon.set_item_metadata(_weapon.item_count - 1, id)
	_weapon.item_selected.connect(func(index: int): duel.select_weapon(_weapon.get_item_metadata(index)))
	controls.add_child(_weapon)
	var code := LineEdit.new()
	code.placeholder_text = "6-digit room code"
	code.max_length = 6
	controls.add_child(code)
	var address := LineEdit.new()
	address.placeholder_text = "Host IP"
	address.text = "127.0.0.1"
	controls.add_child(address)
	var room_buttons := HBoxContainer.new()
	controls.add_child(room_buttons)
	var host_button := Button.new()
	host_button.text = "Host"
	host_button.pressed.connect(func():
		duel.start_host(code.text.strip_edges())
		if duel.host:
			_toggle_options())
	room_buttons.add_child(host_button)
	var join_button := Button.new()
	join_button.text = "Join"
	join_button.pressed.connect(func():
		duel.start_guest(code.text.strip_edges(), address.text.strip_edges())
		if duel.guest:
			_toggle_options())
	room_buttons.add_child(join_button)
	_lab_button = Button.new()
	_lab_button.text = "VFX Lab"
	_lab_button.pressed.connect(func(): get_tree().change_scene_to_file("res://effects/lab/vfx_lab.tscn"))
	controls.add_child(_lab_button)
	_character_lab_button = Button.new()
	_character_lab_button.text = "Character Lab"
	_character_lab_button.pressed.connect(func(): get_tree().change_scene_to_file("res://characters/lab/character_lab.tscn"))
	controls.add_child(_character_lab_button)
	var desktop := Button.new()
	desktop.text = "Resume"
	desktop.pressed.connect(_toggle_options)
	controls.add_child(desktop)
	_options.hide()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"effect_quality"):
		effects.quality = (effects.quality + 1) % _quality.item_count
		_quality.select(effects.quality)
	elif event.is_action_pressed(&"effect_simple"):
		effects.simplified = not effects.simplified
		_simple.set_pressed_no_signal(effects.simplified)
	elif event.is_action_pressed(&"effect_menu"):
		_toggle_options()

func _toggle_options() -> void:
	_options.visible = not _options.visible
	duel.local.ui_open = _options.visible
	if _options.visible:
		_lab_button.disabled = duel.host or duel.guest
		_character_lab_button.disabled = duel.host or duel.guest
		_weapon.disabled = duel.host or duel.guest
		for i in range(_weapon.item_count):
			if _weapon.get_item_metadata(i) == duel.local.combat.weapon.id:
				_weapon.select(i)
				break
		duel.local._release_mouse()
	else:
		duel.local.activate_camera()

func _on_effect(kind: StringName, _point: Vector3, _direction: Vector3, _power: int, actor: int, _tier: int) -> void:
	var own := 1 if duel.local == duel.second else 0
	if kind == &"parry_denied" and actor == own:
		_jitter_until = Time.get_ticks_msec() + 170

func _process(_delta: float) -> void:
	player = duel.local
	var fight := player.combat
	var opponent := duel.second if player == duel.first else duel.first
	var target: Node3D = player.lock_target
	var locked := is_instance_valid(target)
	mode.text = "LOCKED ON" if locked else "FREE CAMERA"
	marker.hide()
	if locked:
		var anchor := target.get_node_or_null("LockMarker") as Node3D
		if anchor != null and player.camera.is_position_in_frustum(anchor.global_position):
			marker.position = player.camera.unproject_position(anchor.global_position) - marker.size * 0.5
			marker.show()

	_stats.text = "HP %d  ·  ST %d  ·  SH %d   |   Rival HP %d" % [
		ceili(fight.hp), ceili(fight.stamina), ceili(fight.shield), ceili(opponent.combat.hp)]
	if fight.flurry_left > 0.0:
		_stats.text += "   ·  FLURRY"
	_status.text = "%s  |  %s +%d %s%s" % [duel.status, fight.weapon.label, fight.tier, fight.enchant,
		("  ·  %d ms" % duel.ping_ms()) if duel.connected else ""]
	if duel.connected:
		_status.text += "  ·  %d–%d" % [duel.score.x, duel.score.y]
		if not duel.round_status.is_empty():
			_status.text += "   " + duel.round_status
	_skills.visible = not fight.weapon.skills.is_empty()
	if _skills.visible:
		var parts := PackedStringArray()
		for i in range(fight.weapon.skills.size()):
			var skill = fight.weapon.skills[i]
			var remaining_time := fight.skill_cooldowns[i] if i < fight.skill_cooldowns.size() else 0.0
			var availability := "ready"
			if fight.tier < skill.unlock_tier:
				availability = "+%d" % skill.unlock_tier
			elif remaining_time > 0.0:
				availability = "%.1fs" % remaining_time
			parts.append("%s %s" % [["U", "I", "O", "P"][i], availability])
		_skills.text = "   ".join(parts)
		if fight.armor_active():
			_skills.text += "   ·  ARMOR"
	var cd := fight.parry_cooldown
	_bar.value = 1.0 - cd / maxf(0.001, fight.parry_cooldown_total)
	_badge.text = "⬟  %.2fs" % cd if cd > 0.0001 else "⬟  PARRY"
	var remaining := _jitter_until - Time.get_ticks_msec()
	_badge.position.x = sin(remaining * 0.24) * 3.0 if remaining > 0 else 0.0
	_trace.visible = fight.trace
	if fight.trace:
		var state_name: String = Combat.State.keys()[fight.state]
		var phase_name: String = Combat.Phase.keys()[fight.phase]
		_trace.text = "%s / %s  %.3fs charge:%d  back:%s\n" % [
			state_name, phase_name, maxf(fight.hold, fight.release_hold), maxi(fight.charge_level, fight.used_level), fight.back_variant]
		_trace.text += "local edge:%s  authority edge:%s  hitbox:%s\n" % [
			player.last_local_edge, fight.last_input, fight.phase == Combat.Phase.ACTIVE]
		_trace.text += "move ×%.2f  time_scale %.2f  parry %.3fs / %.2fs\n" % [
			fight.movement_scale, Engine.time_scale, cd, fight.parry_cooldown_total]
		_trace.text += "host tick:%d  sent/ack:%d/%d  role:%s" % [
			duel.latest_host_tick, duel.sent_input, duel.server_ack, "replica" if duel.guest else "authority"]
````

## `weapons/data/greatsword.tres`

````ini
[gd_resource type="Resource" load_steps=14 format=3]

[ext_resource type="Script" path="res://weapons/weapon_data.gd" id="1"]
[ext_resource type="Script" path="res://combat/attack_data.gd" id="2"]

[sub_resource type="Resource" id="Light1"]
script = ExtResource("2")
damage = 17.0
startup = 0.26
active = 0.14
recovery = 0.39
reach = 1.83
width = 1.49
height = 1.38
lunge = 2.4
stamina_cost = 0.0
startup_armor = PackedVector2Array(0.06, 0.20)

[sub_resource type="Resource" id="Light2"]
script = ExtResource("2")
damage = 20.0
startup = 0.205
active = 0.13
recovery = 0.43
reach = 1.94
width = 1.52
height = 1.4
lunge = 2.6
stamina_cost = 0.0
startup_armor = PackedVector2Array(0.04, 0.16)

[sub_resource type="Resource" id="Light3"]
script = ExtResource("2")
damage = 22.0
startup = 0.29
active = 0.14
recovery = 0.45
reach = 2.04
width = 1.68
height = 1.4
lunge = 2.7
stamina_cost = 0.0
startup_armor = PackedVector2Array(0.08, 0.24)

[sub_resource type="Resource" id="Charge"]
script = ExtResource("2")
damage = 24.0
startup = 0.3
active = 0.15
recovery = 0.66
reach = 2.05
width = 1.46
height = 1.62
lunge = 4.4
stamina_cost = 0.0
armor_break_charge_level = 3
guard_break_with_shield = true
startup_armor = PackedVector2Array(0.08, 0.24)

[sub_resource type="Resource" id="Back"]
script = ExtResource("2")
damage = 25.0
startup = 0.35
active = 0.15
recovery = 0.7
reach = 2.17
width = 1.36
height = 1.65
lunge = 3.9
stamina_cost = 0.0
armor_break_charge_level = 3
guard_break_with_shield = true
startup_armor = PackedVector2Array(0.09, 0.26)

[sub_resource type="Resource" id="Jump"]
script = ExtResource("2")
damage = 20.0
startup = 0.34
active = 0.22
recovery = 0.62
reach = 2.01
width = 1.41
height = 1.58
lunge = 3.2
stamina_cost = 17.0
light_impact = false
startup_armor = PackedVector2Array(0.08, 0.25)

[sub_resource type="Resource" id="Rush"]
script = ExtResource("2")
damage = 18.0
startup = 0.2
active = 0.15
recovery = 0.38
reach = 2.11
width = 1.37
height = 1.4
lunge = 6.1
stamina_cost = 20.0

[sub_resource type="Resource" id="Shoulder"]
script = ExtResource("2")
damage = 7.0
startup = 0.17
active = 0.1
recovery = 0.25
reach = 1.17
width = 0.98
height = 1.28
lunge = 7.3
stamina_cost = 12.0
cooldown = 2.2
stamina_damage = 9.0
knockback_speed = 4.3
shove_through_guard = true
event = &"shoulder"

[sub_resource type="Resource" id="Sweep"]
script = ExtResource("2")
damage = 21.0
startup = 0.43
active = 0.17
recovery = 0.45
reach = 2.06
width = 1.0
height = 1.47
lunge = 0.0
stamina_cost = 23.0
geometry = 1
unlock_tier = 1
cooldown = 4.2
block_recovery = 0.82
light_impact = false
startup_armor = PackedVector2Array(0.13, 0.31)
event = &"sweep"

[sub_resource type="Resource" id="Earth"]
script = ExtResource("2")
damage = 16.0
startup = 0.39
active = 0.38
recovery = 0.53
reach = 4.95
width = 0.85
height = 1.04
lunge = 0.0
stamina_cost = 24.0
geometry = 2
unlock_tier = 2
cooldown = 5.4
parryable = false
light_impact = false
wave_speed = 13.0
wave_depth = 0.54
startup_armor = PackedVector2Array(0.12, 0.30)
event = &"earth"

[sub_resource type="Resource" id="Collapse"]
script = ExtResource("2")
damage = 17.0
startup = 0.4
active = 0.1
recovery = 0.85
reach = 2.52
width = 1.0
height = 1.24
lunge = 2.3
stamina_cost = 34.0
geometry = 1
unlock_tier = 4
cooldown = 7.2
landing_only = true
light_impact = false
breaks_armor = true
knockback_speed = 3.8
startup_armor = PackedVector2Array(0.12, 0.29)
event = &"collapse"

[resource]
script = ExtResource("1")
id = &"greatsword"
label = "Greatsword"
movement_scale = 0.87
guard_unlock = 3
parry_unlock = 3
parry_counter_damage = 5.0
combo_unlock = PackedInt32Array(0, 0, 1)
charge_armor = PackedVector2Array(0.10, 0.41)
blade_scale = Vector3(1.72, 1.43, 1.28)
glow_color = Color(0.40, 0.79, 1, 1)
trail_event = &"heavy_trail"
charge_event = &"heavy_charge"
hit_event = &"heavy_hit"
light_attacks = Array[ExtResource("2")]([SubResource("Light1"), SubResource("Light2"), SubResource("Light3")])
charge_forward = SubResource("Charge")
charge_back = SubResource("Back")
jump = SubResource("Jump")
rush = SubResource("Rush")
skills = Array[ExtResource("2")]([SubResource("Shoulder"), SubResource("Sweep"), SubResource("Earth"), SubResource("Collapse")])
rest_rotation_degrees = Vector3(-18, 0, -64)
````

## `weapons/data/sword.tres`

````ini
[gd_resource type="Resource" load_steps=2 format=3]

[ext_resource type="Script" path="res://weapons/weapon_data.gd" id="1"]

[resource]
script = ExtResource("1")
id = &"sword"
label = "Sword & Shield"
movement_scale = 1.0
has_shield = true
combo_unlock = PackedInt32Array(0, 0, 0)
blade_scale = Vector3(1, 1, 1)
glow_color = Color(0.37, 0.73, 1, 1)
rest_rotation_degrees = Vector3(20, 0, -124)
````

## `weapons/visuals/iron_sword.gd`

````gdscript
extends Node3D

const Weapon = preload("res://weapons/weapon_data.gd")
const GlowData = preload("res://weapons/visuals/glow_data.gd")
const EDGE := Color("#a6aab0")
const FACE := Color("#777d84")
const FITTINGS := Color("#62666d")
const LEATHER := Color("#4b302a")
@export var settings: GlowData = preload("res://weapons/visuals/default_glow.tres")

var light_tint := Color.WHITE
var light_energy := 0.0
var _sword: Node3D
var _spear: Node3D
var _active: Node3D
var _weapon_id: StringName
var _blade: StandardMaterial3D
var _fuller: StandardMaterial3D
var _gem: StandardMaterial3D
var _fittings: StandardMaterial3D
var _tip_height := 0.98
var _wide_glow := 0.0
var _energy := 1.0

func _ready() -> void:
	_blade = _material(Color.WHITE, 0.45, 0.70)
	_blade.vertex_color_use_as_albedo = true
	_fuller = _material(Color("#29374c"), 0.48, 0.51)
	_gem = _material(Color("#385d80"), 0.13, 0.24)
	_fittings = _material(FITTINGS, 0.38, 0.78)
	var grip := _material(LEATHER, 0.0, 0.93)
	_sword = Node3D.new()
	_spear = Node3D.new()
	add_child(_sword)
	add_child(_spear)
	_make_blade(_sword, _ring(0.12, 0.064, 0.021), _ring(0.77, 0.049, 0.015), _ring(0.98, 0, 0))
	_box(_sword, Vector3(0.075, 0.22, 0.066), Vector3(0, -0.022, 0), grip)
	_box(_sword, Vector3(0.29, 0.048, 0.082), Vector3(0, 0.107, 0), _fittings)
	_box(_sword, Vector3(0.104, 0.061, 0.092), Vector3(0, -0.147, 0), _fittings)
	var shaft := CylinderMesh.new()
	shaft.height = 1.39
	shaft.top_radius = 0.028
	shaft.bottom_radius = 0.030
	shaft.radial_segments = 9
	_add_mesh(_spear, shaft, grip, Vector3(0, 0.44, 0))
	_make_blade(_spear, _ring(1.08, 0.032, 0.014), _ring(1.26, 0.083, 0.026), _ring(1.56, 0, 0))
	_box(_spear, Vector3(0.083, 0.085, 0.081), Vector3(0, 1.105, 0), _fittings)
	for side in [-1.0, 1.0]:
		_box(_sword, Vector3(0.018, 0.54, 0.010), Vector3(0, 0.405, 0.021 * side), _fuller)
		_box(_spear, Vector3(0.021, 0.16, 0.009), Vector3(0, 1.25, 0.020 * side), _fuller)
		_add_gem(_sword, Vector3(0, 0.108, 0.046 * side))
		_add_gem(_spear, Vector3(0, 1.105, 0.046 * side))
	_spear.hide()
	_active = _sword

func show_weapon(weapon: Weapon) -> void:
	if weapon.id == _weapon_id:
		return
	_weapon_id = weapon.id
	var spear := weapon.id == &"spear"
	_sword.visible = not spear
	_spear.visible = spear
	_active = _spear if spear else _sword
	_active.scale = weapon.blade_scale
	_tip_height = 1.56 if spear else 0.98

func tip_position() -> Vector3:
	return _active.to_global(Vector3(0, _tip_height, 0))

func update_glow(weapon: Weapon, tier: int, enchant: StringName, enchanted: bool,
		charge_stage: int, striking: bool, armored: bool, time: float, delta: float, simple: bool) -> void:
	show_weapon(weapon)
	var level := clampi(tier, 0, settings.tier_energy.size() - 1)
	var gray := Color(weapon.glow_color.get_luminance(), weapon.glow_color.get_luminance(),
		weapon.glow_color.get_luminance())
	var tint := gray.lerp(weapon.glow_color, settings.tier_saturation[level])
	var power := settings.tier_energy[level] + sin(time * settings.pulse_frequency) * settings.idle_pulse
	var widen := 1.0 if striking or charge_stage >= 3 else 0.0
	if charge_stage >= 0:
		tint = settings.charge_colors[charge_stage]
		power = settings.charge_energy[charge_stage]
	if striking:
		power = settings.strike_energy
	if enchanted:
		if enchant == &"light":
			tint = settings.light_override
		elif enchant == &"dark":
			tint = settings.dark_override
	var blend := 1.0 - exp(-settings.response * delta)
	_wide_glow = lerpf(_wide_glow, widen, blend)
	_energy = lerpf(_energy, power, blend)
	var reduced := settings.simplified_gain if simple else 1.0
	_emit(_blade, tint * lerpf(settings.idle_blade_mix, 1.0, _wide_glow) * reduced, _energy)
	_emit(_fuller, tint * lerpf(settings.idle_fuller_mix, 1.0, _wide_glow) * reduced, _energy)
	_emit(_gem, tint * reduced, _energy)
	_emit(_fittings, settings.fitting_color * reduced if armored else Color.BLACK, settings.fitting_energy)
	light_tint = tint
	light_energy = clampf(_energy * settings.light_intensity * reduced, 0.0, settings.light_max)

func _emit(material: StandardMaterial3D, color: Color, energy: float) -> void:
	material.emission = color
	material.emission_energy_multiplier = maxf(1.0, energy)

func _material(color: Color, metal: float, rough: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metal
	material.roughness = rough
	material.emission_enabled = true
	material.emission = Color.BLACK
	return material

func _make_blade(parent: Node3D, low: PackedVector3Array, mid: PackedVector3Array, tip: PackedVector3Array) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	_join(surface, low, mid)
	_join(surface, mid, tip)
	surface.generate_normals()
	_add_mesh(parent, surface.commit(), _blade, Vector3.ZERO)

func _add_gem(parent: Node3D, point: Vector3) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.036
	mesh.height = 0.075
	mesh.radial_segments = 6
	mesh.rings = 3
	_add_mesh(parent, mesh, _gem, point)

func _ring(y: float, width: float, depth: float) -> PackedVector3Array:
	var shoulder := width * 0.60
	return PackedVector3Array([
		Vector3(-width, y, 0), Vector3(-shoulder, y, depth),
		Vector3(shoulder, y, depth), Vector3(width, y, 0),
		Vector3(shoulder, y, -depth), Vector3(-shoulder, y, -depth)
	])

func _join(mesh: SurfaceTool, lower: PackedVector3Array, upper: PackedVector3Array) -> void:
	var pointed := upper[0].is_equal_approx(upper[1])
	for i in range(lower.size()):
		var next := (i + 1) % lower.size()
		mesh.set_color(FACE if i % 3 == 1 else EDGE)
		# Godot mesh faces use clockwise winding when viewed from outside.
		mesh.add_vertex(lower[i])
		mesh.add_vertex(upper[i])
		mesh.add_vertex(lower[next])
		if not pointed:
			mesh.add_vertex(lower[next])
			mesh.add_vertex(upper[i])
			mesh.add_vertex(upper[next])

func _box(parent: Node3D, size: Vector3, point: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add_mesh(parent, mesh, material, point)

func _add_mesh(parent: Node3D, mesh: Mesh, material: Material, point: Vector3) -> void:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = material
	piece.position = point
	parent.add_child(piece)

func trail_base() -> Vector3:
	return _active.to_global(Vector3(0, 1.09 if _weapon_id == &"spear" else 0.15, 0))
````

