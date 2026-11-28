#!/usr/bin/env bash
set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${REPO_ROOT}" || exit 1

MAX_CYCLES="${MAX_CYCLES:-1000}"
FILES=()

usage() {
  cat <<'EOF'
Usage: scripts/run_regression.sh [--max-cycles N] [FILE_OR_DIR ...]

Runs `make test PROGRAM=<file>` for one or more `.s` assembly programs,
checks for Verilator warnings and PASS/FAIL status, and prints a summary table.

If no FILE_OR_DIR arguments are given, runs all `.s` files in `tb/programs/`.
Returns non-zero exit status if any test fails or if build fails.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help)
      usage
      exit 0
      ;;
    --max-cycles)
      if [[ $# -lt 2 ]]; then
        echo "ERROR: --max-cycles requires a numeric argument" >&2
        exit 2
      fi
      MAX_CYCLES="$2"
      shift 2
      ;;
    *)
      if [[ -d "$1" ]]; then
        while IFS= read -r -d '' f; do
          FILES+=("$f")
        done < <(find "$1" -maxdepth 1 -type f -name '*.s' -print0 | sort -z)
      elif [[ -f "$1" ]]; then
        FILES+=("$1")
      else
        echo "ERROR: path not found: $1" >&2
        exit 2
      fi
      shift
      ;;
  esac
done

if [[ ${#FILES[@]} -eq 0 ]]; then
  while IFS= read -r -d '' f; do
    FILES+=("${f#./}")
  done < <(find tb/programs -maxdepth 1 -type f -name '*.s' -print0 | sort -z)
fi

if [[ ${#FILES[@]} -eq 0 ]]; then
  echo "ERROR: no .s test files found." >&2
  exit 1
fi

declare -a RES_PROG=()
declare -a RES_STATUS=()
declare -a RES_WARNS=()
declare -a RES_NOTE=()

PASS_COUNT=0
FAIL_COUNT=0
TOTAL_WARNS=0

for prog in "${FILES[@]}"; do
  echo "============================================================"
  echo "Running: ${prog} (MAX_CYCLES=${MAX_CYCLES})"
  echo "============================================================"

  tmp_log="$(mktemp)"
  make test PROGRAM="${prog}" MAX_CYCLES="${MAX_CYCLES}" 2>&1 | tee "${tmp_log}"
  rc=${PIPESTATUS[0]}

  warn_count=$(grep -cE '%Warning' "${tmp_log}" || true)
  TOTAL_WARNS=$((TOTAL_WARNS + warn_count))

  note=""
  if [[ ${rc} -eq 0 ]] && grep -q '^PASS:' "${tmp_log}"; then
    status="PASS"
    PASS_COUNT=$((PASS_COUNT + 1))
    note=$(grep -m1 '^PASS:' "${tmp_log}" | sed -E 's/.*\((.*)\).*/\1/')
  else
    status="FAIL"
    FAIL_COUNT=$((FAIL_COUNT + 1))
    if grep -q '^FAIL:' "${tmp_log}"; then
      note="trace mismatch"
    elif grep -q 'reached MAX_CYCLES' "${tmp_log}"; then
      note="timeout (MAX_CYCLES)"
    elif grep -q '%Error' "${tmp_log}"; then
      note="Verilator/build error"
    else
      note="exit code ${rc}"
    fi
  fi

  rm -f "${tmp_log}"

  RES_PROG+=("${prog}")
  RES_STATUS+=("${status}")
  RES_WARNS+=("${warn_count}")
  RES_NOTE+=("${note}")
done

echo ""
echo "==================== REGRESSION SUMMARY ===================="
printf "%-36s | %-6s | %-8s | %s\n" "Program" "Status" "Warnings" "Details"
printf "%-36s-+-%-6s-+-%-8s-+-%s\n" "------------------------------------" "------" "--------" "------------------------"
for i in "${!RES_PROG[@]}"; do
  printf "%-36s | %-6s | %-8s | %s\n" \
    "${RES_PROG[$i]}" "${RES_STATUS[$i]}" "${RES_WARNS[$i]}" "${RES_NOTE[$i]}"
done
echo "------------------------------------------------------------"
echo "Total: ${#RES_PROG[@]} | Passed: ${PASS_COUNT} | Failed: ${FAIL_COUNT} | Verilator Warnings: ${TOTAL_WARNS}"
echo "============================================================"

if [[ ${FAIL_COUNT} -ne 0 ]]; then
  exit 1
fi
exit 0
