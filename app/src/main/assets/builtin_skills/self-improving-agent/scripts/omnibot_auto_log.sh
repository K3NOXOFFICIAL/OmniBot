#!/bin/sh
set -e

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
SKILL_ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)
DEFAULT_BASE="$SKILL_ROOT/data"
PUBLIC_BASE="$DEFAULT_BASE/public"

BASE="${SELF_IMPROVING_BASE:-$DEFAULT_BASE}"
MODE="skill"
PROJECT_ROOT=""

while [ $# -gt 0 ]; do
  case "$1" in
    --base)
      [ -n "$2" ] || { echo "Missing value for --base" >&2; exit 1; }
      BASE="$2"
      MODE="custom"
      shift 2
      ;;
    --project)
      [ -n "$2" ] || { echo "Missing value for --project" >&2; exit 1; }
      PROJECT_ROOT="$2"
      BASE="$2/.learnings"
      MODE="project"
      shift 2
      ;;
    --public)
      BASE="$PUBLIC_BASE"
      MODE="public"
      shift 1
      ;;
    --skill)
      BASE="$DEFAULT_BASE"
      MODE="skill"
      shift 1
      ;;
    *)
      break
      ;;
  esac
done

LEARN="$BASE/LEARNINGS.md"
ERRS="$BASE/ERRORS.md"
FEAT="$BASE/FEATURE_REQUESTS.md"

ensure_headers() {
  mkdir -p "$BASE"
  mkdir -p "$PUBLIC_BASE"
  [ -f "$LEARN" ] || cat > "$LEARN" <<'EOF'
# Learnings
EOF
  [ -f "$ERRS" ] || cat > "$ERRS" <<'EOF'
# Errors
EOF
  [ -f "$FEAT" ] || cat > "$FEAT" <<'EOF'
# Feature Requests
EOF
}

project_meta_line() {
  if [ -n "$PROJECT_ROOT" ]; then
    printf '%s\n' "- Project path: $PROJECT_ROOT"
  fi
}

meta_block() {
  printf '%s\n' "- Source: conversation"
  printf '%s\n' "- Scope: $MODE"
  printf '%s\n' "- Base path: $BASE"
  project_meta_line
  printf '%s\n' "- Related files: (optional)"
  printf '%s\n' "- Tags: (optional)"
}

new_id() {
  TYPE="$1"
  DATE=$(date -u +%Y%m%d)
  RAND=$(tr -dc A-Z0-9 </dev/urandom | head -c 3)
  printf '%s\n' "${TYPE}-${DATE}-${RAND}"
}

log_learning() {
  ensure_headers
  TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  ID=$(new_id LRN)
  SUMMARY="$1"
  DETAILS="${2:-(optional)}"
  {
    printf '## [%s] category\n\n' "$ID"
    printf '**Logged**: %s\n' "$TS"
    printf '**Priority**: medium\n'
    printf '**Status**: pending\n'
    printf '**Area**: docs\n\n'
    printf '### Summary\n%s\n\n' "$SUMMARY"
    printf '### Details\n%s\n\n' "$DETAILS"
    printf '### Suggested Action\n(to be filled in)\n\n'
    printf '### Metadata\n'
    meta_block
    printf '\n---\n'
  } >> "$LEARN"
  printf 'Logged: %s → %s\n' "$ID" "$LEARN"
}

log_error() {
  ensure_headers
  TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  ID=$(new_id ERR)
  SUMMARY="$1"
  DETAILS="${2:-(paste the error output)}"
  {
    printf '## [%s] command\n\n' "$ID"
    printf '**Logged**: %s\n' "$TS"
    printf '**Priority**: high\n'
    printf '**Status**: pending\n'
    printf '**Area**: infra\n\n'
    printf '### Summary\n%s\n\n' "$SUMMARY"
    printf '### Error\n```\n%s\n```\n\n' "$DETAILS"
    printf '### Context\n- Command or action tried:\n- Input or arguments:\n- Environment details:\n\n'
    printf '### Suggested Fix\n(to be filled in)\n\n'
    printf '### Metadata\n'
    printf '%s\n' '- Reproducible: unknown'
    printf '%s\n' "- Scope: $MODE"
    printf '%s\n' "- Base path: $BASE"
    project_meta_line
    printf '%s\n\n' '- Related files: (optional)'
    printf '%s\n' '---'
  } >> "$ERRS"
  printf 'Logged: %s → %s\n' "$ID" "$ERRS"
}

log_feature() {
  ensure_headers
  TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  ID=$(new_id FEAT)
  SUMMARY="$1"
  DETAILS="${2:-(optional)}"
  {
    printf '## [%s] capability\n\n' "$ID"
    printf '**Logged**: %s\n' "$TS"
    printf '**Priority**: medium\n'
    printf '**Status**: pending\n'
    printf '**Area**: docs\n\n'
    printf '### Requested Capability\n%s\n\n' "$SUMMARY"
    printf '### User Context\n%s\n\n' "$DETAILS"
    printf '### Complexity Estimate\nmedium\n\n'
    printf '### Suggested Implementation\n(to be filled in)\n\n'
    printf '### Metadata\n'
    printf '%s\n' '- Frequency: first_time'
    printf '%s\n' "- Scope: $MODE"
    printf '%s\n' "- Base path: $BASE"
    project_meta_line
    printf '%s\n\n' '- Related features: (optional)'
    printf '%s\n' '---'
  } >> "$FEAT"
  printf 'Logged: %s → %s\n' "$ID" "$FEAT"
}

list_candidate_logs() {
  find "$DEFAULT_BASE" /workspace -type f \
    \( -name 'LEARNINGS.md' -o -name 'ERRORS.md' -o -name 'FEATURE_REQUESTS.md' \) 2>/dev/null
}

search_all() {
  ensure_headers
  KEYWORD="$1"
  [ -n "$KEYWORD" ] || { echo "Missing search keyword" >&2; exit 1; }
  list_candidate_logs | xargs grep -n -i -- "$KEYWORD" 2>/dev/null || true
}

find_entry_file() {
  ENTRY_ID="$1"
  list_candidate_logs | xargs grep -l "\[$ENTRY_ID\]" 2>/dev/null | head -n 1
}

ensure_target_header() {
  TARGET="$1"
  [ -f "$TARGET" ] && return 0
  case "$(basename "$TARGET")" in
    LEARNINGS.md) HEADER='Learnings' ;;
    ERRORS.md) HEADER='Errors' ;;
    FEATURE_REQUESTS.md) HEADER='Feature Requests' ;;
    *) HEADER='Entries' ;;
  esac
  mkdir -p "$(dirname "$TARGET")"
  printf '# %s\n' "$HEADER" > "$TARGET"
}

promote_to_public() {
  ensure_headers
  ENTRY_ID="$1"
  [ -n "$ENTRY_ID" ] || { echo "Missing entry ID" >&2; exit 1; }
  SRC=$(find_entry_file "$ENTRY_ID")
  [ -n "$SRC" ] || { echo "Entry not found: $ENTRY_ID" >&2; exit 1; }
  case "$SRC" in
    "$PUBLIC_BASE"/*)
      printf 'Entry is already in the public area: %s\n' "$SRC"
      exit 0
      ;;
  esac
  TARGET="$PUBLIC_BASE/$(basename "$SRC")"
  ensure_target_header "$TARGET"
  if grep -q "\[$ENTRY_ID\]" "$TARGET" 2>/dev/null; then
    printf 'Entry already exists in the public area: %s\n' "$TARGET"
    exit 0
  fi
  awk -v id="$ENTRY_ID" '
    BEGIN {capture=0}
    $0 ~ "^## \\[" id "\\]" {capture=1}
    capture {print}
    capture && $0 == "---" {exit}
  ' "$SRC" >> "$TARGET"
  printf '\n' >> "$TARGET"

  # New labels follow the entry: Chinese only for an entry written in Chinese.
  if awk -v id="$ENTRY_ID" '
    $0 ~ "^## \\[" id "\\]" {in_block=1}
    in_block && (index($0, "**状态**:") == 1 || $0 == "### 解决记录") {found=1}
    in_block && $0 == "---" {exit}
    END {exit !found}
  ' "$SRC"; then
    PROMOTED_LABEL='已提升到'
    RESOLUTION_HEADING='解决记录'
    TIME_LABEL='解决时间'
    NOTE_LINE='- **说明**: 已提升到技能公共学习区'
    DONE_FORMAT='已提升：%s → %s\n'
  else
    PROMOTED_LABEL='Promoted to'
    RESOLUTION_HEADING='Resolution'
    TIME_LABEL='Resolved at'
    NOTE_LINE='- **Note**: Promoted to the public learning area of the skill'
    DONE_FORMAT='Promoted: %s → %s\n'
  fi

  TMP=$(mktemp)
  TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  awk -v id="$ENTRY_ID" -v target="$TARGET" -v ts="$TS" \
    -v promoted_label="$PROMOTED_LABEL" -v heading="$RESOLUTION_HEADING" \
    -v time_label="$TIME_LABEL" -v note_line="$NOTE_LINE" '
    BEGIN {in_block=0; promoted_done=0; resolution_seen=0}
    {
      if ($0 ~ "^## \\[" id "\\]") {
        in_block=1
      }

      if (in_block && ($0 == "**状态**: pending" || $0 == "**Status**: pending")) {
        sub(/pending$/, "promoted")
        print
        next
      }

      if (in_block && (index($0, "**已提升到**:") == 1 || index($0, "**Promoted to**:") == 1)) {
        promoted_done=1
      }

      if (in_block && ($0 == "### 解决记录" || $0 == "### Resolution")) {
        resolution_seen=1
      }

      if (in_block && $0 == "---") {
        if (!promoted_done) print "**" promoted_label "**: " target
        if (!resolution_seen) {
          print ""
          print "### " heading
          print "- **" time_label "**: " ts
          print note_line
        }
        print
        in_block=0
        promoted_done=0
        resolution_seen=0
        next
      }

      print
    }
  ' "$SRC" > "$TMP"
  mv "$TMP" "$SRC"

  printf "$DONE_FORMAT" "$ENTRY_ID" "$TARGET"
}

status() {
  ensure_headers
  printf 'Mode: %s\n' "$MODE"
  printf 'Skill root: %s\n' "$SKILL_ROOT"
  printf 'Base path: %s\n' "$BASE"
  [ -n "$PROJECT_ROOT" ] && printf 'Project path: %s\n' "$PROJECT_ROOT"
  printf 'Skill default area: %s\n' "$DEFAULT_BASE"
  printf 'Public area: %s\n' "$PUBLIC_BASE"
  printf 'LEARNINGS: %s\n' "$LEARN"
  printf 'ERRORS: %s\n' "$ERRS"
  printf 'FEATURES: %s\n' "$FEAT"
}

usage() {
  echo "Usage: $0 [--skill | --project <dir> | --public | --base <path>] init | status | learning <summary> [details] | error <summary> [error] | feature <summary> [context] | search <keyword> | promote <ENTRY_ID>" >&2
  exit 1
}

case "$1" in
  init)
    ensure_headers
    printf 'Initialized: %s\n' "$BASE"
    ;;
  status)
    status
    ;;
  learning)
    [ -n "$2" ] || usage
    log_learning "$2" "$3"
    ;;
  error)
    [ -n "$2" ] || usage
    log_error "$2" "$3"
    ;;
  feature)
    [ -n "$2" ] || usage
    log_feature "$2" "$3"
    ;;
  search)
    [ -n "$2" ] || usage
    search_all "$2"
    ;;
  promote)
    [ -n "$2" ] || usage
    promote_to_public "$2"
    ;;
  *)
    usage
    ;;
esac
