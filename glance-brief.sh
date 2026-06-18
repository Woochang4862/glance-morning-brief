#!/usr/bin/env bash
#
# glance-brief.sh — 매일 아침 기술 브리핑 생성기
#
# 동작: Claude(claude CLI, headless)가 GeekNews + Hacker News 상위 글을 직접
#       가져와 woochang 스타일로 요약·질문을 생성하고 그 결과를 stdout 으로 출력한다.
#       openclaw 는 이 스크립트를 cron 으로 실행하고 stdout 을 텔레그램으로 전달만 한다.
#       (소식 수집·요약은 openclaw 가 아니라 Claude 루틴이 담당)
#
# 사용: openclaw cron 의 --command 에 "bash <이 파일 경로>" 를 지정.
# 단독 테스트: bash glance-brief.sh
#
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROMPT_FILE="$DIR/daily-briefing-prompt.md"

# --- claude CLI 탐색 (cron/launchd 환경은 PATH 가 빈약할 수 있어 여러 위치 보강) ---
find_claude() {
  command -v claude 2>/dev/null && return 0
  local c
  for c in \
    "$HOME"/.nvm/versions/node/*/bin/claude \
    "$HOME"/.local/bin/claude \
    /opt/homebrew/bin/claude \
    /usr/local/bin/claude; do
    [ -x "$c" ] && { echo "$c"; return 0; }
  done
  return 1
}

CLAUDE_BIN="$(find_claude || true)"
if [ -z "${CLAUDE_BIN:-}" ]; then
  echo "ERROR: claude CLI 를 찾을 수 없습니다. Claude Code 를 설치하고 로그인하세요 (claude --version)." >&2
  exit 1
fi

PROMPT="$(cat "$PROMPT_FILE")"

# 웹 읽기 전용 도구만 허용(allowlist). 모든 권한을 우회하는 --dangerously-skip-permissions
# 는 쓰지 않는다 — 브리핑은 웹만 읽으면 되므로 WebFetch/WebSearch 만 사전 승인한다.
# 모델을 고정하려면 --model claude-sonnet-4-6 (비용 절감) 또는 --model opus 추가.
"$CLAUDE_BIN" -p "$PROMPT" \
  --allowedTools "WebFetch" "WebSearch" \
  --output-format text
