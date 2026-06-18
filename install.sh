#!/usr/bin/env bash
#
# install.sh — 집 맥북(또는 항상 켜진 Mac)에 GLANCE 모닝 브리핑 루틴을 설치한다.
#
#   bash install.sh          # 전체 설치 (node24 → openclaw → 채널 → 게이트웨이 → cron)
#   bash install.sh cron     # 기기 페어링 승인 후, cron 등록만 재시도
#
# 사전 준비:
#   1) Claude Code(claude) 설치 + 로그인  →  claude --version 이 동작해야 함
#   2) 같은 폴더에 .env 작성 ( .env.example 복사 후 값 채우기 )
#        TELEGRAM_BOT_TOKEN=...
#        TELEGRAM_CHAT_ID=...
#        TZ=Asia/Seoul                 # (선택) 기본 Asia/Seoul
#        SCHEDULE="0 7 * * *"          # (선택) 기본 매일 07:00
#        TIMEOUT_SECONDS=360           # (선택) 브리핑 실행 제한시간
#
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NODE_MAJOR=24
JOB_NAME="GLANCE morning brief"
log(){ printf "\033[36m[install]\033[0m %s\n" "$*"; }
err(){ printf "\033[31m[install]\033[0m %s\n" "$*" >&2; }

# ---------- .env 로드 ----------
if [ ! -f "$DIR/.env" ]; then
  err ".env 가 없습니다. 'cp .env.example .env' 후 값을 채우세요."; exit 1
fi
set -a; . "$DIR/.env"; set +a
: "${TELEGRAM_BOT_TOKEN:?TELEGRAM_BOT_TOKEN 미설정}"
: "${TELEGRAM_CHAT_ID:?TELEGRAM_CHAT_ID 미설정}"
TZNAME="${TZ:-Asia/Seoul}"
SCHEDULE="${SCHEDULE:-0 7 * * *}"
TIMEOUT_SECONDS="${TIMEOUT_SECONDS:-360}"

# ---------- nvm + Node 24 ----------
export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
if [ ! -s "$NVM_DIR/nvm.sh" ]; then
  log "nvm 설치"; curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh | bash
fi
. "$NVM_DIR/nvm.sh"
if ! nvm which "$NODE_MAJOR" >/dev/null 2>&1; then
  log "Node $NODE_MAJOR 설치 (openclaw 네이티브 모듈 호환)"; nvm install "$NODE_MAJOR"
fi
nvm use "$NODE_MAJOR" >/dev/null
NODE_BIN_DIR="$(dirname "$(nvm which "$NODE_MAJOR")")"
export PATH="$NODE_BIN_DIR:$PATH"
log "node $(node -v) / npm $(npm -v)"

# ---------- claude 확인 ----------
if ! command -v claude >/dev/null 2>&1 && ! ls "$HOME"/.nvm/versions/node/*/bin/claude >/dev/null 2>&1; then
  err "claude CLI 가 없습니다. Claude Code 설치 후 로그인하세요. (그래도 진행은 계속합니다)"
fi

# ---------- openclaw ----------
if ! command -v openclaw >/dev/null 2>&1; then
  log "openclaw 설치"; npm install -g openclaw@latest
fi
log "openclaw $(openclaw --version 2>&1 | head -1)"

# ---------- 텔레그램 채널 ----------
log "텔레그램 채널 등록"
openclaw channels add --channel telegram --token "$TELEGRAM_BOT_TOKEN" --name "GLANCE Brief" || true

# ---------- 게이트웨이 (loopback + 토큰 인증) ----------
TOKEN_FILE="$HOME/.openclaw/gateway.token"
if [ ! -f "$TOKEN_FILE" ]; then
  mkdir -p "$HOME/.openclaw"; openssl rand -hex 24 > "$TOKEN_FILE"; chmod 600 "$TOKEN_FILE"
fi
TOKEN="$(cat "$TOKEN_FILE")"
export OPENCLAW_GATEWAY_TOKEN="$TOKEN"
log "게이트웨이 설정(local + token auth)"
openclaw config set gateway.mode local       >/dev/null 2>&1 || true
openclaw config set gateway.auth.token "$TOKEN"   >/dev/null 2>&1 || true
openclaw config set gateway.remote.token "$TOKEN" >/dev/null 2>&1 || true
openclaw gateway install --token "$TOKEN" >/dev/null 2>&1 || true
openclaw gateway restart >/dev/null 2>&1 || openclaw gateway start >/dev/null 2>&1 || true
for i in $(seq 1 20); do openclaw gateway probe >/dev/null 2>&1 && break; sleep 1; done
log "게이트웨이 상태: $(openclaw gateway status 2>&1 | grep -i 'Service:' | head -1)"

# ---------- cron 등록 ----------
register_cron(){
  openclaw cron create "$SCHEDULE" \
    --name "$JOB_NAME" \
    --command "bash $DIR/glance-brief.sh" \
    --command-cwd "$DIR" \
    --tz "$TZNAME" \
    --timeout-seconds "$TIMEOUT_SECONDS" \
    --no-output-timeout-seconds 180 \
    --announce --channel telegram --to "$TELEGRAM_CHAT_ID" \
    --token "$TOKEN" 2>&1
}

log "cron 등록 시도"
OUT="$(register_cron || true)"
if echo "$OUT" | grep -qi "nextRunAtMs\|created\|\"id\""; then
  log "✅ cron 등록 완료. 매일 ${SCHEDULE} @ ${TZNAME} 에 브리핑 발송."
  openclaw cron list --token "$TOKEN" 2>&1 | tail -5
elif echo "$OUT" | grep -qi "scope upgrade\|pairing required"; then
  cat <<EOF

\033[33m[!] 기기 권한 승인이 필요합니다 (openclaw 알려진 페어링 절차).\033[0m
  1) 새 터미널에서:  openclaw dashboard
  2) 브라우저 Control UI > Devices 에서 'cli' 기기의 Pending 요청을 Approve
  3) 다시:  bash install.sh cron
EOF
  exit 2
else
  err "cron 등록 응답을 해석 못 했습니다. 출력:"; echo "$OUT" | tail -8
  exit 1
fi
