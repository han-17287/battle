extends RefCounted

const MATCH_TEXT := {
	"Practice": "연습",
	"Web sparring": "AI 대련",
	"Set the multiplayer server URL": "대전 서버 주소를 입력하세요",
	"Connecting to match server…": "대전 서버에 연결 중…",
	"Invalid server URL or connection failed": "서버 주소 또는 연결을 확인하세요",
	"Enter a six-digit room code": "6자리 방 코드를 입력하세요",
	"Disconnected · practice": "연결 종료 · 연습",
	"Returned to practice": "연습으로 돌아왔습니다",
	"Connection lost · practice": "연결이 끊겼습니다 · 연습",
	"Server timed out · practice": "서버 응답이 늦습니다 · 연습",
	"Too many messages": "서버 요청이 너무 많습니다",
	"Unsupported client": "게임을 새로고침해 주세요",
	"Server is full · try later": "서버가 가득 찼습니다 · 다시 시도해 주세요",
	"Choose a free six-digit code": "사용할 수 있는 6자리 방 코드를 입력하세요",
	"Room unavailable · check the code": "참가할 수 없는 방입니다 · 코드를 확인하세요",
	"Unsupported request": "지원하지 않는 연결 요청입니다",
	"Room expired · create another": "방이 만료되었습니다 · 새 방을 만드세요",
	"Opponent left · practice": "상대가 나갔습니다 · 연습",
	"Match finished": "대전 종료",
	"Draw": "무승부",
	"Blue takes the round": "청팀 라운드 승리",
	"Red takes the round": "홍팀 라운드 승리",
	"Blue wins the match": "청팀 최종 승리",
	"Red wins the match": "홍팀 최종 승리",
}

const MOTION_NAMES := {
	&"Idle": "대기", &"Move": "이동", &"Strafe": "옆걸음", &"Draw": "무기 뽑기",
	&"Light1": "연속 베기 1", &"Light2": "연속 베기 2", &"Light3": "연속 베기 3",
	&"Charge": "모으기", &"ChargeRelease": "모아 베기", &"Spin": "회전 베기",
	&"Thrust": "찌르기", &"Jump": "점프 베기", &"Dodge": "회피", &"Rush": "돌진",
	&"Flurry": "연속 돌격", &"Guard": "가드", &"Parry": "패링", &"Stun": "기절",
	&"Hitstun": "피격", &"GuardBreak": "가드 붕괴", &"Shoulder": "어깨 밀치기",
	&"Sweep": "휩쓸기", &"Earth": "대지 가르기", &"Collapse": "붕괴 강타",
	&"Victory": "승리", &"Defeat": "패배", &"Dead": "쓰러짐"
}

static func match_text(value: String) -> String:
	if value.begins_with("Room "):
		var room := value.get_slice(" ", 1)
		return "방 %s · %s" % [room, "친구 대기 중" if value.ends_with("waiting for friend") else "대전 중"]
	if value.begins_with("Connecting · "):
		return "방 %s 접속 중…" % value.get_slice(" · ", 1)
	if value.begins_with("Host · ") or value.begins_with("Client · "):
		var parts := value.split(" · ")
		if parts.size() == 3:
			var state: String = {"waiting": "친구 대기 중", "connected": "대전 중", "opponent left": "상대 나감"}.get(parts[2], parts[2])
			return "방 %s · %s" % [parts[1], state]
	if value.begins_with("Host failed") or value.begins_with("Join failed"):
		return "대전 연결에 실패했습니다"
	return MATCH_TEXT.get(value, value)

static func motion(id: StringName) -> String:
	return MOTION_NAMES.get(id, str(id))

static func enchant(id: StringName) -> String:
	match id:
		&"light": return "빛"
		&"dark": return "어둠"
		_: return ""
