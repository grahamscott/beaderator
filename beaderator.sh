#!/bin/bash
# beaderator - Autonomous epic execution loop for beads
#
# Usage: beaderator <epic-id>

set -euo pipefail

# Configuration
MAX_REVIEW_CYCLES=3
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CLAUDE_CMD="${CLAUDE_CMD:-devx claude -- --dangerously-skip-permissions}"
LOG_DIR="${LOG_DIR:-$SCRIPT_DIR/logs}"

# Minimal output helpers
info() { printf "\033[0;34m▶\033[0m %s\n" "$1"; }
ok() { printf "\033[0;32m✓\033[0m %s\n" "$1"; }
warn() { printf "\033[0;33m⚠\033[0m %s\n" "$1"; }
fail() { printf "\033[0;31m✗\033[0m %s\n" "$1"; }

# Validate arguments
if [[ $# -lt 1 ]]; then
  echo "Usage: beaderator <epic-id>"
  exit 2
fi

EPIC_ID="$1"
WORKDIR="$(pwd)"
mkdir -p "$LOG_DIR"

render_prompt() {
  cat "$SCRIPT_DIR/prompts/$1" \
    | sed "s/{{EPIC_ID}}/$EPIC_ID/g" \
    | sed "s/{{ISSUE_ID}}/${2:-}/g" \
    | sed "s|{{WORKDIR}}|$WORKDIR|g"
}

validate_epic() {
  if ! bd show "$EPIC_ID" &>/dev/null; then
    fail "Epic not found: $EPIC_ID"
    exit 2
  fi

  local validation
  validation=$(bd swarm validate "$EPIC_ID" 2>&1)

  if echo "$validation" | grep -q "has no children"; then
    fail "Epic has no children"
    exit 3
  fi

  if ! echo "$validation" | grep -q "Swarmable: YES"; then
    warn "Epic structure warning (continuing anyway)"
  fi
}

get_next_issue() {
  bd ready --parent="$EPIC_ID" --limit=1 --json 2>/dev/null | jq -r '.[0].id // empty'
}

is_epic_closed() {
  [[ "$(bd show "$EPIC_ID" --json 2>/dev/null | jq -r '.[0].status')" == "closed" ]]
}

run_claude() {
  local phase="$1"
  local issue_id="${2:-review}"
  local prompt="$3"
  local timestamp=$(date +%Y%m%d_%H%M%S)
  local log_file="$LOG_DIR/${EPIC_ID}_${issue_id}_${timestamp}.log"

  $CLAUDE_CMD --print "$prompt" > "$log_file" 2>&1
  local exit_code=$?

  if [[ $exit_code -ne 0 ]]; then
    warn "Claude exited with code $exit_code (see $log_file)"
  fi

  return $exit_code
}

main() {
  info "Beaderator: $EPIC_ID"
  validate_epic

  for cycle in $(seq 1 $MAX_REVIEW_CYCLES); do
    info "Cycle $cycle/$MAX_REVIEW_CYCLES"

    # Implementation loop
    local issue_count=0
    while true; do
      local issue_id
      issue_id=$(get_next_issue)
      [[ -z "$issue_id" ]] && break

      printf "  Implementing %s... " "$issue_id"
      if run_claude "implement" "$issue_id" "$(render_prompt implement.md "$issue_id")"; then
        ok "done"
      else
        warn "check log"
      fi
      ((issue_count++))
    done

    [[ $issue_count -eq 0 ]] && warn "No ready issues"

    # Review phase
    printf "  Review phase... "
    run_claude "review" "review" "$(render_prompt review.md)" || true

    if is_epic_closed; then
      ok "done"
      ok "Epic completed!"
      exit 0
    fi
    ok "continuing"
  done

  warn "Max cycles reached - manual review needed"
  exit 1
}

main
