# 셋업 & 운영 런북

`README.md` 의 빠른 시작이 막힐 때 참고하는 상세 가이드.

## 1. 사전 준비

- **항상 켜진 Mac** (집 맥북 등). 노트북이 꺼지거나 잠들면 그 시각 브리핑은 실행되지 않는다.
- **Claude Code** 설치 + 로그인: `claude --version` 이 동작해야 함. (브리핑 요약을 담당)
- **텔레그램 봇**: @BotFather → `/newbot` → 토큰 발급. 봇과 대화 시작(아무 메시지).
- **chat id**: 봇에 메시지 전송 후
  ```bash
  curl -s "https://api.telegram.org/bot<TOKEN>/getUpdates" | grep -o '"chat":{"id":[0-9-]*'
  ```

## 2. 설치

```bash
cp .env.example .env      # 토큰 / chat id 입력
bash install.sh
```

`install.sh` 가 하는 일:
1. nvm + **Node 24** 설치 (openclaw 네이티브 sqlite 모듈이 Node 23 등 홀수 버전과 충돌하므로 필수)
2. openclaw 전역 설치 (Node 24 기준)
3. 텔레그램 채널 등록 (`channels add`)
4. 게이트웨이 loopback + 토큰 인증 설치·기동 (토큰은 `~/.openclaw/gateway.token`)
5. cron 작업 등록 (`--timeout-seconds 360` 포함)

## 3. 기기 페어링 (한 번만, 수동)

openclaw 는 cron 등록 시 로컬 CLI 기기에 `operator.write/admin` 권한을 요구한다.
CLI 가 자기 자신을 승인하지 못하는 [알려진 페어링 교착](https://github.com/openclaw/openclaw/issues/22062)이 있어, **대시보드에서 한 번 승인**해야 한다.

```bash
openclaw dashboard          # 브라우저 Control UI (토큰 자동 포함)
# Devices 패널 → 'cli' 기기의 Pending 요청 Approve
bash install.sh cron        # 승인 후 cron 등록 재시도
```

## 4. 검증

```bash
export PATH="$HOME/.nvm/versions/node/v24*/bin:$PATH"
export OPENCLAW_GATEWAY_TOKEN=$(cat ~/.openclaw/gateway.token)

openclaw cron list
openclaw cron run "<job-id>" --wait --wait-timeout 7m   # 즉시 1회 발송 → 텔레그램 확인
```

## 5. 운영

| 작업 | 명령 |
|------|------|
| 브리핑 톤/형식 수정 | `daily-briefing-prompt.md` 편집 (다음 실행부터 반영) |
| 발송 시간 변경 | `openclaw cron edit <id> --schedule "0 8 * * *"` |
| 실행 제한시간 변경 | `openclaw cron edit <id> --timeout-seconds 480` |
| 일시 중지 / 재개 | `openclaw cron edit <id> --disable` / `--enable` |
| 실행 이력 | `openclaw cron runs --id <id> --limit 10` |
| 모델 고정(비용↓) | `glance-brief.sh` 에 `--model claude-sonnet-4-6` 추가 |

## 6. 트러블슈팅

- **`job execution timed out`**: 시스템 부하로 브리핑 생성이 제한시간 초과.
  `--timeout-seconds` 를 늘리거나(예: 480), 한가한 시각으로 옮기거나, 전용/항상-켜진 호스트로 이전.
- **`statement.columns is not a function`**: Node 버전 비호환. Node 24 로 `nvm use 24` 후 openclaw 재설치.
- **`token mismatch`**: `gateway.auth.token` 과 `gateway.remote.token` 이 다름.
  둘 다 `~/.openclaw/gateway.token` 값으로 맞추고 `openclaw gateway restart`.
- **`scope upgrade pending approval` 반복**: 3번(대시보드 승인) 참고.
- **그날 브리핑이 안 옴**: Mac 이 그 시각에 켜져 있었는지 확인. 꺼짐/잠자기면 미발송이며 자동 보충되지 않음.

## 7. 한계 & 향후

- **항상 켜진 호스트 의존**: 노트북이 꺼지면 미발송. 24시간 보장이 필요하면 NAS/VPS/클라우드 cron 으로 이전 고려.
- **2단계(답장→GLANCE 피드)**: 게이트웨이가 텔레그램 답장을 받지만, 에이전트용 LLM 모델 설정이 추가로 필요. (미구현)
