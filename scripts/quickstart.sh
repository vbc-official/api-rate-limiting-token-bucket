#!/usr/bin/env bash
set -euo pipefail

SKILL_ID="030"
SKILL_SLUG="api-rate-limiting-token-bucket"
REPO_URL="https://github.com/vbc-official/api-rate-limiting-token-bucket.git"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

show_help() {
  cat <<EOF
Usage: bash scripts/quickstart.sh [--info | --inputs | --checklist | --template FILE | --validate FILE | --install DIR]
Skill: [${SKILL_ID}] ${SKILL_SLUG}
EOF
}

show_info() {
  printf 'Skill ID: %s\n' "${SKILL_ID}"
  printf 'Slug:     %s\n' "${SKILL_SLUG}"
  printf 'Repo:     %s\n' "${REPO_URL}"
}

show_inputs() {
  printf 'Required inputs for %s:\n' "${SKILL_SLUG}"
  printf '  - %s: %s\n' "Limit Tiers" "Requests per second/minute/hour and burst capacity per plan or route sensitivity."
  printf '  - %s: %s\n' "Identity Extractors" "How callers are identified (API key, JWT sub/tenant_id, or trusted X-Forwarded-For IP)."
  printf '  - %s: %s\n' "Redis Topology" "Single Redis, Sentinel, or Cluster setup and acceptable network latency budget (< 2ms)."
  printf '  - %s: %s\n' "Failure Mode" "Fail-open (allow with alert) or fail-closed (503) policy when Redis is unreachable."
}

show_checklist() {
  printf 'Verification checklist for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. [ ] Atomic Redis Lua script for token bucket / sliding window rate limiting."
  printf '%s\n' "2. [ ] Middleware extracting verified caller identity and injecting RateLimit-* and Retry-After headers."
  printf '%s\n' "3. [ ] Configurable fail-open/fail-closed circuit breaker for Redis outages."
  printf '%s\n' "4. [ ] Load test verifying distributed accuracy and 429 response format."
}

MODE="${1:---info}"
case "${MODE}" in
  --help|-h) show_help ;;
  --info) show_info ;;
  --inputs) show_inputs ;;
  --checklist) show_checklist ;;
  --template)
    OUT_FILE="${2:-input-template.json}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --template "${OUT_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --template "${OUT_FILE}"; fi
    ;;
  --validate)
    IN_FILE="${2:?Missing input JSON file path}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --validate "${IN_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --validate "${IN_FILE}"; fi
    ;;
  --install)
    TARGET_DIR="${2:-.agents/skills/${SKILL_SLUG}}"
    git clone "${REPO_URL}" "${TARGET_DIR}"
    ;;
  *)
    show_help
    exit 1
    ;;
esac
