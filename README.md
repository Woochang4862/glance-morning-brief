# GLANCE 모닝 브리핑

매일 아침 7시, **GeekNews(news.hada.io)** 와 **Hacker News** 의 주요 글을 Claude 가 직접 수집·요약하고,
"생각해볼 질문"을 덧붙여 **텔레그램**으로 보내주는 루틴. 받은 브리핑에 답장으로 인사이트를 남겨 GLANCE 피드로 잇는 것이 목표.

## 구조

```
매일 07:00 (Asia/Seoul)
  openclaw cron ── 스케줄러 + 텔레그램 전달
      └─ bash glance-brief.sh
            └─ claude (headless) 가 두 사이트 수집·요약·질문 생성 → stdout
      └─ --announce --channel telegram → 📱 텔레그램
나: 답장으로 인사이트 ─→ (2단계) GLANCE 피드 초안
```

- **수집·요약 = Claude 루틴** (`glance-brief.sh`). openclaw 내장 LLM 은 쓰지 않는다.
- **openclaw = 스케줄러 + 메신저**. 스크립트 stdout 을 텔레그램으로 흘려보낸다.
- **항상 켜진 Mac** 에서 돌려야 매일 발송됨(노트북이 꺼지면 그날은 발송 안 됨).

## 빠른 시작 (항상 켜진 Mac 에서)

```bash
# 0) Claude Code 설치 + 로그인 (claude --version 동작 확인)
# 1) 클론
git clone https://github.com/Woochang4862/glance-morning-brief.git
cd glance-morning-brief

# 2) 비밀값 입력
cp .env.example .env && $EDITOR .env     # 봇 토큰 / chat id 채우기

# 3) 설치 (node24 → openclaw → 채널 → 게이트웨이 → cron)
bash install.sh

# 4) 기기 권한 승인 요청이 뜨면:
#    openclaw dashboard  →  Devices 에서 'cli' Pending Approve  →  bash install.sh cron
```

## 파일

| 파일 | 역할 |
|------|------|
| `daily-briefing-prompt.md` | 브리핑 스타일·질문 규칙 (톤 바꾸려면 여기만 수정) |
| `glance-brief.sh` | `claude -p` 로 브리핑을 stdout 출력 |
| `install.sh` | 한 번에 셋업 |
| `.env.example` | 비밀값 템플릿 (`.env` 로 복사) |
| `SETUP.md` | 상세 런북 / 운영·트러블슈팅 |

## 테스트 / 운영

```bash
export PATH="$HOME/.nvm/versions/node/v24*/bin:$PATH"
export OPENCLAW_GATEWAY_TOKEN=$(cat ~/.openclaw/gateway.token)

bash glance-brief.sh                       # 브리핑만 콘솔 출력(텔레그램 전송 X)
openclaw cron list                         # 등록된 작업
openclaw cron run "<job-id>" --wait        # 즉시 발송 테스트
openclaw cron edit "<job-id>" --schedule "0 8 * * *"   # 시간 변경
```

## 보안

- 봇 토큰·게이트웨이 토큰은 레포에 **절대 들어가지 않는다** (`.env`, `~/.openclaw/` 에만 존재, `.gitignore` 처리됨).
- 게이트웨이는 loopback + 토큰 인증.
- 브리핑은 웹 읽기 전용(`--allowedTools WebFetch WebSearch`). `--dangerously-skip-permissions` 미사용.
