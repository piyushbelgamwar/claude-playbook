#!/usr/bin/env bash
# Shared helpers for the hook scripts. Sourced, never executed directly.

# --- JSON ------------------------------------------------------------------

_cs_json_tool=""

# cs_json_tool: prints jq, python3, python or none. A tool counts only if it
# actually RUNS: the Windows Store python3 stub exists on PATH but exits with
# an error, and a broken jq would otherwise look like "bad JSON".
cs_json_tool() {
  if [[ -z "${_cs_json_tool}" ]]; then
    if command -v jq >/dev/null 2>&1 && jq --version >/dev/null 2>&1; then
      _cs_json_tool=jq
    elif command -v python3 >/dev/null 2>&1 && python3 -c 'import json, sys' >/dev/null 2>&1; then
      _cs_json_tool=python3
    elif command -v python >/dev/null 2>&1 && python -c 'import json, sys; sys.exit(0 if sys.version_info[0] >= 3 else 1)' >/dev/null 2>&1; then
      _cs_json_tool=python
    else
      _cs_json_tool=none
    fi
  fi
  printf '%s' "${_cs_json_tool}"
}

# cs_json_get JSON DOTTED.PATH
# Prints the string value at the path (empty when absent). Exit status:
#   0 ok   3 no working JSON tool   4 the input is not valid JSON
cs_json_get() {
  local json=$1 path=$2 tool
  tool=$(cs_json_tool)
  case "${tool}" in
    jq)
      printf '%s' "${json}" | jq -r --arg p "${path}" \
        '((try getpath($p | split(".")) catch null) // empty) | if type == "string" then . else tostring end' 2>/dev/null \
        || return 4
      ;;
    python3|python)
      printf '%s' "${json}" | "${tool}" -c '
import json, sys
d = json.load(sys.stdin)
for k in sys.argv[1].split("."):
    d = d.get(k) if isinstance(d, dict) else None
if isinstance(d, str):
    sys.stdout.write(d)
elif d is not None:
    sys.stdout.write(json.dumps(d))
' "${path}" 2>/dev/null || return 4
      ;;
    *) return 3 ;;
  esac
}

# cs_json_get_lax JSON DOTTED.PATH: like cs_json_get, but falls back to a sed
# match for a simple top-level or tool_input string field when no JSON tool
# works. Never fails; for hooks that should degrade rather than block.
cs_json_get_lax() {
  local json=$1 path=$2 key out
  if out=$(cs_json_get "${json}" "${path}" 2>/dev/null); then
    printf '%s' "${out}"
    return 0
  fi
  key=${path##*.}
  printf '%s' "${json}" | sed -n "s/.*\"${key}\"[[:space:]]*:[[:space:]]*\"\\([^\"]*\\)\".*/\\1/p" | head -n1 | sed 's/\\\\/\//g'
}

# --- Where am I running? ---------------------------------------------------

cs_realdir() {
  (cd -- "$1" 2>/dev/null && pwd -P)
}

# cs_is_module_copy SCRIPT PROJECT_DIR: true when SCRIPT is a copy
# committed in PROJECT_DIR/.claude/hooks.
cs_is_module_copy() {
  local self_dir proj_hooks
  self_dir=$(cs_realdir "$(dirname -- "$1")")
  proj_hooks=$(cs_realdir "$2/.claude/hooks")
  [[ -n "${proj_hooks}" && "${self_dir}" == "${proj_hooks}" ]]
}

# cs_normalize_remote URL -> host/group/project
cs_normalize_remote() {
  local u=$1
  u=${u#*://}
  u=${u#*@}
  u=${u%.git}
  u=${u%/}
  # host:path (scp-like) -> host/path ; host:8443/path -> host/path
  if [[ "${u}" =~ ^([^/:]+):([0-9]+)/(.*)$ ]]; then
    u="${BASH_REMATCH[1]}/${BASH_REMATCH[3]}"
  elif [[ "${u}" =~ ^([^/:]+):(.*)$ ]]; then
    u="${BASH_REMATCH[1]}/${BASH_REMATCH[2]}"
  fi
  printf '%s' "${u}"
}

# cs_team_patterns SCRIPT: active patterns, one per line. Environment first,
# then config/team-remotes.conf next to the clone's hooks directory.
cs_team_patterns() {
  local conf
  if [[ -n "${CLAUDE_STANDARDS_REMOTES:-}" ]]; then
    printf '%s\n' "${CLAUDE_STANDARDS_REMOTES}" | tr ', ' '\n' | sed '/^$/d'
    return 0
  fi
  conf="$(cs_realdir "$(dirname -- "$1")/..")/config/team-remotes.conf"
  [[ -f "${conf}" ]] || return 0
  sed -e 's/#.*$//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' "${conf}" | sed '/^$/d'
}

# cs_repo_in_team PROJECT_DIR PATTERNS(newline separated)
cs_repo_in_team() {
  local project=$1 patterns=$2 remote url pat matched=1
  command -v git >/dev/null 2>&1 || return 1
  local had_nocase=0
  shopt -q nocasematch && had_nocase=1
  shopt -s nocasematch
  while IFS= read -r remote; do
    [[ -n "${remote}" ]] || continue
    url=$(git -C "${project}" remote get-url "${remote}" 2>/dev/null) || continue
    url=$(cs_normalize_remote "${url}")
    while IFS= read -r pat; do
      [[ -n "${pat}" ]] || continue
      # shellcheck disable=SC2053  # glob match is the point
      if [[ "${url}" == ${pat} ]]; then
        matched=0
        break 2
      fi
    done <<< "${patterns}"
  done < <(git -C "${project}" remote 2>/dev/null)
  [[ ${had_nocase} -eq 1 ]] || shopt -u nocasematch
  return ${matched}
}

# cs_should_skip SCRIPT PROJECT_DIR [nogate]
# True (exit 0) when this hook invocation should do nothing:
#  - it is the user-level copy and the project carries its own synced copy
#    (.claude/.standards-manifest), so the module copy handles it, and
#  - for the user-level copy, a team-remotes allowlist is active and the
#    project's git remotes match none of it.
# With the word "nogate" (or "secrets") as third argument the team allowlist is
# not applied (the secret guard and the reviewer guard work in every repo).
cs_should_skip() {
  local script=$1 project=$2 patterns
  cs_is_module_copy "${script}" "${project}" && return 1
  [[ -f "${project}/.claude/.standards-manifest" ]] && return 0
  [[ "${3:-}" == "secrets" || "${3:-}" == "nogate" ]] && return 1
  patterns=$(cs_team_patterns "${script}")
  [[ -n "${patterns}" ]] || return 1
  cs_repo_in_team "${project}" "${patterns}" && return 1
  return 0
}

# --- per-session edit marker ----------------------------------------------

# cs_state_dir: a private per-user temp directory for hook state.
cs_state_dir() {
  local uid d
  uid=$(id -u 2>/dev/null || echo user)
  d="${TMPDIR:-/tmp}/claude-standards-${uid}"
  mkdir -p "${d}" 2>/dev/null && chmod 700 "${d}" 2>/dev/null
  printf '%s' "${d}"
}

# cs_safe_session SESSION_ID -> filename-safe id (default: "default")
cs_safe_session() {
  local s
  s=$(printf '%s' "$1" | tr -c 'A-Za-z0-9_-' '_' | cut -c1-64)
  printf '%s' "${s:-default}"
}
