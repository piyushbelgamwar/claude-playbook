#!/usr/bin/env bash
# SessionStart hook: runs when a Claude Code session opens.
# Whatever it prints is added to Claude's context, so Claude knows where it is
# before your first question. It only reads, and it always exits 0.
set -u

# 1. Is jq working? The installer and the hooks depend on it.
if ! jq --version >/dev/null 2>&1; then
  echo "Warning: jq is not working on this machine. Tell the user to install it."
fi

# 2. Outside a git repository there is nothing more to report.
cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || exit 0
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

# 3. Current branch and number of changed files.
branch=$(git branch --show-current 2>/dev/null)
changed=$(git --no-optional-locks status --porcelain 2>/dev/null | wc -l | tr -d ' ')
echo "Git branch: ${branch:-none (detached HEAD)}"
echo "Uncommitted files: ${changed}"

# 4. Remind Claude not to work directly on a shared branch.
case "${branch}" in
  main | master | develop)
    echo "This is a shared branch. Suggest a feature branch before changing code."
    ;;
esac

exit 0
