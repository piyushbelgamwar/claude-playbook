#!/usr/bin/env bash
# PreToolUse hook for Bash: keep the reviewer subagents read-only.
#
# Claude Code adds "agent_type" to the hook input when a hook fires inside a
# subagent. For the review agents (code-reviewer, aws-security-reviewer, event-flow-reviewer) only
# plain read-only git commands are allowed; everything else is blocked with
# exit 2. Other agents and the main session are not affected.
#
# Their file tools are already read-only (tools: Read, Glob, Grep, Bash).
# This hook closes the Bash gap. It is a guardrail, not a sandbox.
set -u

input=$(cat || true)

printf '%s' "${input}" | grep -Eq '"agent_type"[[:space:]]*:[[:space:]]*"(code-reviewer|aws-security-reviewer|event-flow-reviewer)"' || exit 0

deny() {
  printf 'readonly-reviewer: reviewers are read-only. %s Use Read/Grep/Glob for files and plain git status/diff/log/show for history.\n' "$1" >&2
  exit 2
}

# shellcheck source=_common.sh
source "$(dirname -- "$0")/_common.sh"

# The user-level copy stands down when the project carries its own copy.
if cs_should_skip "$0" "${CLAUDE_PROJECT_DIR:-$(pwd)}" nogate; then
  exit 0
fi

cmd=$(cs_json_get "${input}" tool_input.command); rc=$?
case ${rc} in
  0) ;;
  3) deny "No working JSON tool (jq --version or python3 must run) to inspect the command." ;;
  *) deny "Could not read the command (invalid hook input)." ;;
esac

[[ -n "${cmd}" ]] || exit 0

# shellcheck disable=SC2016  # the $( below is a literal pattern
# One simple command only: no chaining, redirects, substitution, or newlines.
case "${cmd}" in
  *';'*|*'&'*|*'|'*|*'>'*|*'<'*|*'`'*|*'$('*|*$'\n'*) deny "Chaining, pipes, redirects and substitution are not allowed." ;;
esac

read_only_git='^git[[:space:]]+(--no-pager[[:space:]]+)?(status|diff|log|show|blame|ls-files|rev-parse|merge-base|rev-list|cat-file|shortlog|diff-tree|describe)([[:space:]]|$)'
if [[ ! "${cmd}" =~ ${read_only_git} ]]; then
  deny "Command not allowed: ${cmd%% *}."
fi
# Options that write files or run external programs.
if [[ "${cmd}" =~ (^|[[:space:]])(--output|--ext-diff|--textconv|-c|--exec-path|--open-files-in-pager)([=[:space:]]|$) ]]; then
  deny "That git option can write files or run programs."
fi

exit 0
