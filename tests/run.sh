#!/usr/bin/env bash
# Test suite for claude-standards. Needs bash, git, jq, python3, coreutils.
# Run:  bash tests/run.sh        (exit 0 = all passed)
# shellcheck disable=SC2016,SC2012,SC2088,SC2086,SC2043  # test fixtures quote shell on purpose
set -u

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "${TMP}"' EXIT
pass=0
failed=0

ok()  { pass=$((pass + 1)); printf 'ok   - %s\n' "$1"; }
bad() { failed=$((failed + 1)); printf 'FAIL - %s\n' "$1"; [[ -z "${2:-}" ]] || printf '       %s\n' "$2"; }

# expect DESC WANT_STATUS CMD...   (stdout/stderr go to $TMP/out)
expect() {
  local desc=$1 want=$2
  shift 2
  "$@" > "${TMP}/out" 2>&1
  local got=$?
  if [[ ${got} -eq ${want} ]]; then ok "${desc}"; else bad "${desc}" "exit ${got}, wanted ${want}: $(head -c 300 "${TMP}/out")"; fi
}
out_has() { if grep -Eq -- "$2" "${TMP}/out"; then ok "$1"; else bad "$1" "output lacked /$2/: $(head -c 300 "${TMP}/out")"; fi; }
is_true() { local d=$1; shift; if "$@" >/dev/null 2>&1; then ok "${d}"; else bad "${d}"; fi; }
is_false() { local d=$1; shift; if "$@" >/dev/null 2>&1; then bad "${d}"; else ok "${d}"; fi; }

# mkbin DIR CMD... : a PATH directory exposing only the named commands.
mkbin() {
  local dir=$1 c p
  shift
  mkdir -p "${dir}"
  for c in "$@"; do
    p=$(type -P "${c}") || continue
    ln -sf "${p}" "${dir}/${c}"
  done
}
BASICS="bash cat mktemp rm tr basename grep head printf dirname sed wc cut tail sort env sh timeout"

# copy_standards DEST : working-tree copy without .git
copy_standards() {
  mkdir -p "$1"
  (cd "${ROOT}" && tar --exclude=.git -cf - .) | (cd "$1" && tar xf -)
}

new_module() {  # new_module DIR
  mkdir -p "$1"
  git -C "$1" init -q
  git -C "$1" config user.email t@example.com
  git -C "$1" config user.name t
}

printf '== static checks ==\n'
for f in settings.json; do
  expect "${f} is valid JSON" 0 jq -e . "${ROOT}/${f}"
done
is_false "CLAUDE.md typo .claude/settings.local.md is gone" grep -q 'settings\.local\.md' "${ROOT}/CLAUDE.md"
lines=$(wc -l < "${ROOT}/CLAUDE.md" | tr -d ' ')
is_true "CLAUDE.md is slim (${lines} lines <= 90)" test "${lines}" -le 90
for r in "${ROOT}"/rules/*.md "${ROOT}"/projects/*/rules/*.md; do
  [[ "${r##*/}" == README.md ]] && continue
  is_true "rules/$(basename "${r}") has paths: frontmatter" bash -c "head -1 '${r}' | grep -qx -- '---' && sed -n '2p' '${r}' | grep -qx 'paths:'"
done
for r in "${ROOT}"/rules/*.md "${ROOT}"/projects/*/rules/*.md; do
  [[ "${r##*/}" == README.md ]] && continue
  is_true "rules/$(basename "${r}"): frontmatter closes and every paths entry is a quoted glob" bash -c "
    awk 'NR==1{ok=(\$0==\"---\"); next} NR==2{ok=ok&&(\$0==\"paths:\"); next} !closed&&/^---\$/{closed=1; next} !closed{n++; if (\$0 !~ /^  - \".+\"\$/) ok=0} END{exit !(ok&&closed&&n>=1)}' '${r}'"
done
for n in aws-lambda-events step-functions; do
  is_true "rules/${n}.md exists (generic event-driven rule)" test -f "${ROOT}/rules/${n}.md"
done
is_true "event-flow-reviewer treats an unknown writer as a question, not a blocker" bash -c "grep -qi 'unknown' '${ROOT}/agents/event-flow-reviewer.md' && grep -qi 'question for the team, not a blocker' '${ROOT}/agents/event-flow-reviewer.md'"
is_true "example overlay denies the AWS CLI, curl to amazonaws.com, and sam/cdk/terraform deploys" jq -e '.permissions.deny | index("Bash(aws *)") and index("Bash(curl *amazonaws.com*)") and index("Bash(awscurl *)") and index("Bash(sam deploy *)") and index("Bash(cdk deploy *)") and index("Bash(terraform apply *)") and index("Bash(terraform destroy *)")' "${ROOT}/projects/example/settings.json"
is_true "example CLAUDE template denies sam/cdk/terraform and says read-only aws is denied deliberately" bash -c "grep -q 'sam deploy' '${ROOT}/projects/example/CLAUDE.template.md' && grep -q 'terraform apply' '${ROOT}/projects/example/CLAUDE.template.md' && grep -qi 'cannot be approved' '${ROOT}/projects/example/CLAUDE.template.md' && grep -qi 'run those reads yourself' '${ROOT}/projects/example/CLAUDE.template.md'"
is_true "security-limits records Jenkins deploy jobs and the Jenkins CLI or curl as a gap" bash -c "grep -qi 'Jenkins deploy' '${ROOT}/docs/security-limits.md' && grep -qi 'Jenkins CLI' '${ROOT}/docs/security-limits.md'"
is_true "README and onboarding link to the pilot checklist" bash -c "grep -q 'docs/pilot-checklist.md' '${ROOT}/README.md' && grep -q 'pilot-checklist.md' '${ROOT}/docs/onboarding.md'"
is_true "pilot checklist covers setup, reviewer guard, context, AWS, verify, secrets, session start, Windows, cost, feedback and go/no-go" bash -c "
  grep -q 'claude --version' '${ROOT}/docs/pilot-checklist.md' &&
  grep -q 'agent_type' '${ROOT}/docs/pilot-checklist.md' &&
  grep -q 'git push' '${ROOT}/docs/pilot-checklist.md' &&
  grep -q '/context' '${ROOT}/docs/pilot-checklist.md' &&
  grep -q 'aws s3 ls' '${ROOT}/docs/pilot-checklist.md' &&
  grep -q 'sam deploy' '${ROOT}/docs/pilot-checklist.md' &&
  grep -q 'password: hunter2' '${ROOT}/docs/pilot-checklist.md' &&
  grep -q 'application.yml' '${ROOT}/docs/pilot-checklist.md' &&
  grep -qi 'Windows' '${ROOT}/docs/pilot-checklist.md' &&
  grep -q '\$70' '${ROOT}/docs/pilot-checklist.md' &&
  grep -q '3.2' '${ROOT}/docs/pilot-checklist.md' &&
  grep -q 'Gotchas' '${ROOT}/docs/pilot-checklist.md' &&
  grep -qi 'go / no-go' '${ROOT}/docs/pilot-checklist.md' &&
  grep -qi 'Results' '${ROOT}/docs/pilot-checklist.md'
"
is_true "project README documents install-project.sh and standards-project" bash -c "grep -q 'install-project.sh' '${ROOT}/projects/example/README.md' && grep -q 'standards-project' '${ROOT}/projects/example/README.md'"
is_true "security-limits lists the remaining AWS gaps" bash -c "grep -qi 'bash -c' '${ROOT}/docs/security-limits.md' && grep -qi 'boto3' '${ROOT}/docs/security-limits.md'"
for a in "${ROOT}"/agents/*.md; do
  [[ "${a##*/}" == README.md ]] && continue
  is_true "agents/$(basename "${a}"): name matches the file name" grep -qx "name: $(basename "${a}" .md)" "${a}"
done
is_true "event-flow-reviewer is read-only (no edit tools)" grep -q '^disallowedTools: .*Edit.*Write' "${ROOT}/agents/event-flow-reviewer.md"
is_true "event-flow-reviewer checks clearance and idempotency" bash -c "grep -qi 'clearance' '${ROOT}/agents/event-flow-reviewer.md' && grep -qi 'idempoten' '${ROOT}/agents/event-flow-reviewer.md' && grep -qi 'DLQ' '${ROOT}/agents/event-flow-reviewer.md'"
is_true "aws-security-reviewer covers cross-account and bucket policies" bash -c "grep -qi 'cross-account' '${ROOT}/agents/aws-security-reviewer.md' && grep -qi 'bucket polic' '${ROOT}/agents/aws-security-reviewer.md'"
is_true "example repo template has a Gotchas section" grep -qx '## Gotchas' "${ROOT}/projects/example/CLAUDE.template.md"
is_true "settings.json asks before every aws command, awscurl and curl/wget to amazonaws.com" jq -e '.permissions.ask | index("Bash(aws *)") and index("Bash(awscurl *)") and index("Bash(curl *amazonaws.com*)") and index("Bash(wget *amazonaws.com*)") and index("Bash(terraform apply *)")' "${ROOT}/settings.json"
is_false "settings.json keeps no per-verb aws patterns (they missed batch-write, purge-queue ...)" jq -e '[.permissions.ask[] | select(test("^Bash\\(aws [^*]"))] | length > 0' "${ROOT}/settings.json"
is_true "CLAUDE.md says every aws command needs approval" grep -q 'Every `aws`' "${ROOT}/CLAUDE.md"
is_true "no AWS write pattern is in the allow list" jq -e '[.permissions.allow[] | select(test("^Bash\\(aws "))] | length == 0' "${ROOT}/settings.json"
is_true "plan.md removes edit tools (disallowed-tools)" grep -q '^disallowed-tools: .*Edit.*Write.*Bash' "${ROOT}/commands/plan.md"
is_true "review-mr runs forked in code-reviewer" bash -c "grep -q '^context: fork' '${ROOT}/commands/review-mr.md' && grep -q '^agent: code-reviewer' '${ROOT}/commands/review-mr.md'"
is_true "reviewer agents have no edit tools" bash -c "grep -q '^disallowedTools: .*Edit.*Write' '${ROOT}/agents/code-reviewer.md' && grep -q '^disallowedTools: .*Edit.*Write' '${ROOT}/agents/aws-security-reviewer.md'"
is_false "settings.json does not reference MultiEdit (not a Claude Code tool)" grep -q MultiEdit "${ROOT}/settings.json"
for h in $(jq -r '.. | .command? // empty' "${ROOT}/settings.json" | sed 's|.*/hooks/||'); do
  is_true "hook ${h} exists and is executable" test -x "${ROOT}/hooks/${h}"
done

is_false "angular rule no longer matches every **/*.ts (Node repos)" grep -qx '  - "\*\*/\*\.ts"' "${ROOT}/rules/angular.md"
is_true "angular rule is scoped to Angular file kinds" grep -q 'component.ts' "${ROOT}/rules/angular.md"
is_true "hooks/_common.sh is shipped" test -f "${ROOT}/hooks/_common.sh"
for f in "${ROOT}"/hooks/*.sh "${ROOT}"/install.sh "${ROOT}"/scripts/*.sh; do
  is_true "$(basename "${f}") passes bash -n" bash -n "${f}"
done

printf '== block-secrets.sh ==\n'
bs() {  # bs DESC WANT PATH CONTENT [FIELD]
  local field=${5:-content}
  jq -nc --arg p "$3" --arg c "$4" --arg f "${field}" '{tool_name:"Write",tool_input:({file_path:$p}+{($f):$c})}' \
    | "${ROOT}/hooks/block-secrets.sh" > "${TMP}/out" 2>&1
  local got=$?
  if [[ ${got} -eq $2 ]]; then ok "$1"; else bad "$1" "exit ${got}, wanted $2: $(head -c 200 "${TMP}/out")"; fi
}
bs "yml datasource password blocked"            2 src/application.yml $'spring:\n  datasource:\n    password: Sup3rS3cret!'
bs "properties spring.datasource.password blocked" 2 src/application.properties 'spring.datasource.password=hunter22'
bs "quoted client-secret blocked"               2 src/a.yml 'client-secret: "abcd1234efgh"'
bs "jwt secret in application-prod.yml blocked" 2 src/application-prod.yml $'jwt:\n  secret: bXlzZWNyZXRrZXk='
bs "\${...} placeholder allowed (yml)"          0 src/application.yml $'spring:\n  datasource:\n    password: ${DB_PASSWORD}'
bs "\${...:default} placeholder allowed (properties)" 0 src/application.properties 'spring.datasource.password=${DB_PASSWORD:}'
bs "<changeme> placeholder allowed"             0 src/a.yml 'password: <changeme>'
bs "prose mentioning password allowed"          0 src/a.yml 'description: the password must be rotated'
bs "numeric token lifetime allowed"             0 src/a.yml 'refresh-token: 86400000'
bs "key that merely starts with token allowed"  0 src/a.yml 'tokenValidity: abcdefgh'
bs "comment line allowed"                       0 src/a.yml '# password: abcdefgh1'
bs "java source with password variable allowed" 0 src/X.java 'class X { String password = "abc"; }'
bs "real-looking account id in ARN blocked"     2 infra/main.tf 'resource = "arn:aws:iam::210987654321:role/x"'
bs "example account id in ARN allowed"          0 infra/main.tf 'resource = "arn:aws:iam::123456789012:role/x"'
bs "account_id key with 12 digits blocked"      2 infra/vars.tfvars 'account_id = "210987654321"'
bs "12-digit number without account context allowed" 0 src/X.java 'long id = 210987654321L; // order number 210987654321'
bs "AWS access key id blocked"                  2 src/X.java 'String k = "AKIA0123456789ABCDEF";'
bs "AWS documentation example key allowed"      0 docs/a.md 'AKIAIOSFODNN7EXAMPLE'
bs "AWS secret key blocked"                     2 src/a.py 'aws_secret_access_key = "abcdEFGH1234abcdEFGH1234abcdEFGH1234abcd"'
bs "PEM private key blocked"                    2 src/a.txt $'-----BEGIN RSA PRIVATE KEY-----\nabc'
bs ".env blocked"                               2 app/.env 'A=1'
bs ".env.local blocked"                         2 app/.env.local 'A=1'
bs ".env.example allowed"                       0 app/.env.example 'A='
bs "~/.aws/credentials blocked"                 2 /home/u/.aws/credentials '[default]'
bs "Edit new_string is scanned"                 2 src/application.yml 'password: Sup3rS3cret!' new_string
bs "normal TypeScript allowed"                  0 src/app.component.ts 'export class AppComponent {}'
# fail-closed: neither jq nor python3
mkbin "${TMP}/bin-none" ${BASICS}
echo '{"tool_input":{"file_path":"x.ts","content":"a"}}' | PATH="${TMP}/bin-none" "${TMP}/bin-none/bash" "${ROOT}/hooks/block-secrets.sh" > "${TMP}/out" 2>&1
got=$?
if [[ ${got} -eq 2 ]]; then ok "no jq and no python3: fails closed"; else bad "no jq and no python3: fails closed" "exit ${got}"; fi
out_has "fail-closed message says what to install" 'Install jq'
# python3 only
mkbin "${TMP}/bin-py" ${BASICS} python3
echo '{"tool_input":{"file_path":"src/application.yml","content":"password: Sup3rS3cret!"}}' | PATH="${TMP}/bin-py" "${TMP}/bin-py/bash" "${ROOT}/hooks/block-secrets.sh" > "${TMP}/out" 2>&1
got=$?
if [[ ${got} -eq 2 ]]; then ok "python3-only path blocks a password"; else bad "python3-only path blocks a password" "exit ${got}"; fi
echo '{"tool_input":{"file_path":"src/a.ts","content":"const a = 1;"}}' | PATH="${TMP}/bin-py" "${TMP}/bin-py/bash" "${ROOT}/hooks/block-secrets.sh" > "${TMP}/out" 2>&1
got=$?
if [[ ${got} -eq 0 ]]; then ok "python3-only path allows clean content"; else bad "python3-only path allows clean content" "exit ${got}"; fi
# jq only
mkbin "${TMP}/bin-jq" ${BASICS} jq
echo '{"tool_input":{"file_path":"src/application.yml","content":"password: Sup3rS3cret!"}}' | PATH="${TMP}/bin-jq" "${TMP}/bin-jq/bash" "${ROOT}/hooks/block-secrets.sh" > "${TMP}/out" 2>&1
got=$?
if [[ ${got} -eq 2 ]]; then ok "jq-only path blocks a password"; else bad "jq-only path blocks a password" "exit ${got}"; fi
echo 'not json' | "${ROOT}/hooks/block-secrets.sh" > "${TMP}/out" 2>&1
got=$?
if [[ ${got} -eq 2 ]]; then ok "malformed input fails closed"; else bad "malformed input fails closed" "exit ${got}"; fi

# smaller: code files and Angular environment files
bs "environment.prod.ts apiKey literal blocked"   2 src/environments/environment.prod.ts $'export const environment = {\n  apiKey: \'AbCdEf1234567890xyz\'\n};'
bs "environment.ts with env-var style placeholder allowed" 0 src/environments/environment.ts $'export const environment = {\n  apiKey: \'<set-in-ci>\'\n};'
bs "nosecret comment suppresses (public Firebase key)" 0 src/environments/environment.ts $'export const environment = {\n  apiKey: \'AIzaSyPublicWebKey1234\', // nosecret\n};'
bs "ts code with long high-entropy literal key blocked" 2 src/app/api.service.ts $'const apiKey = "k9X2mQ7vL4pR8sT1wZ5y";'
bs "java code with long literal secret blocked"    2 src/main/java/Client.java 'private String clientSecret = "s3cr3tV4lue0123456789ab";'
bs "java code reading System.getenv allowed"       0 src/main/java/Client.java 'private String clientSecret = System.getenv("CLIENT_SECRET");'
bs "short literal in code allowed (not high-entropy)" 0 src/app/a.ts $'const tokenType = "bearer";'
bs "test file with fake key allowed"               0 src/app/api.service.spec.ts $'const apiKey = "k9X2mQ7vL4pR8sT1wZ5y";'
bs "java test dir with fake key allowed"           0 src/test/java/ClientTest.java 'String clientSecret = "s3cr3tV4lue0123456789ab";'
# 3: distinguish "no JSON tool" from "bad JSON"; a stub python3 does not count
printf '#!/bin/bash\nexit 9\n' > "${TMP}/bin-stub-python3"; chmod +x "${TMP}/bin-stub-python3"
mkbin "${TMP}/bin-stub" ${BASICS}
cp "${TMP}/bin-stub-python3" "${TMP}/bin-stub/python3"; cp "${TMP}/bin-stub-python3" "${TMP}/bin-stub/python"
echo '{"tool_input":{"file_path":"x.ts","content":"a"}}' | PATH="${TMP}/bin-stub" "${TMP}/bin-stub/bash" "${ROOT}/hooks/block-secrets.sh" > "${TMP}/out" 2>&1; got=$?
if [[ ${got} -eq 2 ]]; then ok "stub python3 (Store alias) and no jq: blocked"; else bad "stub python3 blocked" "exit ${got}"; fi
out_has "message says no working JSON tool" 'no working JSON tool'
is_false "message does not claim a parse error" grep -q 'not valid JSON' "${TMP}/out"
printf '#!/bin/bash\nexit 127\n' > "${TMP}/bin-stub/jq"; chmod +x "${TMP}/bin-stub/jq"
echo '{"tool_input":{"file_path":"x.ts","content":"a"}}' | PATH="${TMP}/bin-stub" "${TMP}/bin-stub/bash" "${ROOT}/hooks/block-secrets.sh" > "${TMP}/out" 2>&1; got=$?
out_has "jq that does not run is not trusted either" 'no working JSON tool'
echo 'not json' | "${ROOT}/hooks/block-secrets.sh" > "${TMP}/out" 2>&1
out_has "invalid JSON gets its own message" 'not valid JSON'

printf '== session-start.sh ==\n'
SSR="${TMP}/session-repo"
new_module "${SSR}"
git -C "${SSR}" checkout -q -b main 2>/dev/null || true
touch "${SSR}/new-file"
expect "session-start exits 0 in a repository" 0 env CLAUDE_PROJECT_DIR="${SSR}" "${ROOT}/hooks/session-start.sh"
out_has "session-start reports the branch" '^Git branch: main'
out_has "session-start counts changed files" '^Uncommitted files: 1'
out_has "session-start warns about a shared branch" 'feature branch'
git -C "${SSR}" checkout -q -b feature/x
expect "session-start on a feature branch" 0 env CLAUDE_PROJECT_DIR="${SSR}" "${ROOT}/hooks/session-start.sh"
is_false "no shared-branch warning on a feature branch" grep -q 'shared branch' "${TMP}/out"
mkdir -p "${TMP}/not-a-repo"
expect "session-start exits 0 outside git" 0 env CLAUDE_PROJECT_DIR="${TMP}/not-a-repo" GIT_CEILING_DIRECTORIES="${TMP}" "${ROOT}/hooks/session-start.sh"

printf '== readonly-reviewer-bash.sh ==\n'
rr() {  # rr DESC WANT AGENT COMMAND
  local json
  if [[ -n "$3" ]]; then
    json=$(jq -nc --arg a "$3" --arg c "$4" '{tool_name:"Bash",agent_type:$a,tool_input:{command:$c}}')
  else
    json=$(jq -nc --arg c "$4" '{tool_name:"Bash",tool_input:{command:$c}}')
  fi
  printf '%s' "${json}" | "${ROOT}/hooks/readonly-reviewer-bash.sh" > "${TMP}/out" 2>&1
  local got=$?
  if [[ ${got} -eq $2 ]]; then ok "$1"; else bad "$1" "exit ${got}, wanted $2: $(head -c 200 "${TMP}/out")"; fi
}
rr "reviewer: git diff allowed"                 0 code-reviewer "git diff origin/main...HEAD"
rr "reviewer: git log allowed"                  0 code-reviewer "git log --oneline -20"
rr "reviewer: git --no-pager show allowed"      0 code-reviewer "git --no-pager show HEAD"
rr "reviewer: rm blocked"                       2 code-reviewer "rm -rf build"
rr "reviewer: git diff piped to sh blocked"     2 code-reviewer "git diff | sh"
rr "reviewer: chained command blocked"          2 code-reviewer "git status; touch x"
rr "reviewer: redirect blocked"                 2 code-reviewer "git diff > patch.txt"
rr "reviewer: git --output blocked"             2 code-reviewer "git diff --output=x.txt"
rr "reviewer: git -c blocked"                   2 code-reviewer "git -c core.pager=sh log"
rr "reviewer: git commit blocked"               2 code-reviewer "git commit -am x"
rr "reviewer: curl blocked"                     2 code-reviewer "curl http://example.com"
rr "aws reviewer: aws cli blocked"              2 aws-security-reviewer "aws s3 ls"
rr "aws reviewer: git status allowed"           0 aws-security-reviewer "git status"
rr "event-flow reviewer: git diff allowed"      0 event-flow-reviewer "git diff main...HEAD"
rr "event-flow reviewer: aws cli blocked"       2 event-flow-reviewer "aws sns publish --topic-arn x"
rr "event-flow reviewer: file write blocked"    2 event-flow-reviewer "touch x"
rr "other agent unaffected"                     0 ui-test-writer "rm -rf node_modules"
rr "main session unaffected"                    0 "" "rm -rf node_modules"

printf '== install.sh (temp HOME) ==\n'
CLONE="${TMP}/clone"
copy_standards "${CLONE}"
H="${TMP}/home"
mkdir -p "${H}/.claude/commands" "${H}/.claude/rules"
echo mine > "${H}/.claude/commands/mine.md"
echo mine > "${H}/.claude/commands/plan.md"
echo mine > "${H}/.claude/rules/my.md"
printf '# my claude\nmy own notes\n' > "${H}/.claude/CLAUDE.md"
cat > "${H}/.claude/settings.json" << 'JSON'
{"permissions":{"allow":["Bash(make *)","Bash(git status)"]},"hooks":{"PostToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"echo mine"}]}]}}
JSON
inst() { HOME="${H}" "${CLONE}/install.sh" "$@" > "${TMP}/out" 2>&1; }
# 3: no working jq -> clear message, nothing changed
mkbin "${TMP}/nojq" ${BASICS} date mkdir cp mv ln readlink awk cmp ls id chmod find
printf '#!/bin/bash\nexit 127\n' > "${TMP}/nojq/jq"; chmod +x "${TMP}/nojq/jq"
before=$(cd "${H}" && find . -type f | sort | xargs cat | cksum)
HOME="${H}" PATH="${TMP}/nojq" "${CLONE}/install.sh" > "${TMP}/out" 2>&1; got=$?
if [[ ${got} -eq 1 ]]; then ok "install.sh with a broken jq: exit 1"; else bad "install.sh with a broken jq" "exit ${got}"; fi
out_has "jq failure explains how to install it" 'winget install jqlang\.jq'
after=$(cd "${H}" && find . -type f | sort | xargs cat | cksum)
is_true "broken jq: nothing was changed" test "${before}" = "${after}"
inst; got=$?
if [[ ${got} -eq 0 ]]; then ok "install.sh succeeds"; else bad "install.sh" "exit ${got}: $(cat "${TMP}/out")"; fi
# 7: personal files kept
is_true "~/.claude/CLAUDE.md is still the user's own file (not a symlink)" test -f "${H}/.claude/CLAUDE.md" -a ! -L "${H}/.claude/CLAUDE.md"
is_true "user's CLAUDE.md content kept" grep -q 'my own notes' "${H}/.claude/CLAUDE.md"
is_true "import line appended with the real clone path" grep -qxF "@${CLONE}/CLAUDE.md" "${H}/.claude/CLAUDE.md"
is_true "exactly one managed block" test "$(grep -c 'claude-standards:begin' "${H}/.claude/CLAUDE.md")" = "1"
bk=$(ls -d "${H}/.claude"/backup-* 2>/dev/null | head -n1)
is_true "original CLAUDE.md backed up before the first edit" grep -q 'my own notes' "${bk}/CLAUDE.md"
is_true "commands are linked per file" test "$(readlink "${H}/.claude/commands/review-mr.md")" = "${CLONE}/commands/review-mr.md"
is_true "agents are linked per file" test "$(readlink "${H}/.claude/agents/code-reviewer.md")" = "${CLONE}/agents/code-reviewer.md"
is_false "commands/ itself is not a symlink" test -L "${H}/.claude/commands"
is_true "user's own commands/mine.md untouched" test "$(cat "${H}/.claude/commands/mine.md")" = "mine"
is_true "user's own commands/plan.md wins over the team plan" test "$(cat "${H}/.claude/commands/plan.md")" = "mine"
out_has "collision is reported" 'kept your .*plan\.md'
is_true "generic event rules are installed as team-*.md copies" bash -c "test -f '${H}/.claude/rules/team-aws-lambda-events.md' && test -f '${H}/.claude/rules/team-step-functions.md'"
is_false "user-level install carries no project rules (they are per-repo)" bash -c "ls '${H}/.claude/rules' | grep -Eq 'example-money'"
is_false "user-level install does not copy projects/" test -e "${H}/.claude/projects"
is_true "event-flow-reviewer agent is linked" test "$(readlink "${H}/.claude/agents/event-flow-reviewer.md")" = "${CLONE}/agents/event-flow-reviewer.md"
is_true "ask rules merged into settings" jq -e '.permissions.ask | index("Bash(aws *)") and index("Bash(curl *amazonaws.com*)")' "${H}/.claude/settings.json"
is_true "marker records the ask rules the team added" jq -e '.added.ask | index("Bash(aws *)")' "${H}/.claude/.claude-standards-install.json"
is_true "user's rules/my.md untouched" test -f "${H}/.claude/rules/my.md"
is_true "team rules copied as rules/team-*.md" test -f "${H}/.claude/rules/team-aws.md"
S="${H}/.claude/settings.json"
M="${H}/.claude/.claude-standards-install.json"
expect "merged settings.json is valid JSON" 0 jq -e . "${S}"
is_true "user allow + team allow both present" jq -e '(.permissions.allow | index("Bash(make *)")) and (.permissions.allow | index("Bash(npm test)"))' "${S}"
is_true "user hook kept" jq -e '[.hooks.PostToolUse[].hooks[].command] | any(. == "echo mine")' "${S}"
is_true "SessionStart hook points at the clone" jq -e --arg c "${CLONE}/hooks/session-start.sh" '[.hooks.SessionStart[].hooks[].command] | any(contains($c))' "${S}"
is_true "reviewer guard hook installed" jq -e '[.hooks.PreToolUse[].hooks[].command] | any(contains("readonly-reviewer-bash.sh"))' "${S}"
is_false "no CLAUDE_PROJECT_DIR left in user-level hooks" grep -q 'CLAUDE_PROJECT_DIR' "${S}"
# 4: the marker records only what the team added
is_true "marker records the allow rules the team added" jq -e '.added.allow | index("Bash(npm test)")' "${M}"
is_false "marker does not record the user's own rule" jq -e '.added.allow | index("Bash(make *)")' "${M}"
is_false "marker does not record a rule the user already had" jq -e '.added.allow | index("Bash(git status)")' "${M}"
cp "${S}" "${TMP}/settings.after-first"; cp "${H}/.claude/CLAUDE.md" "${TMP}/claude.after-first"
inst; got=$?
if [[ ${got} -eq 0 ]]; then ok "install.sh re-run succeeds"; else bad "install.sh re-run" "exit ${got}"; fi
is_true "re-run leaves settings.json identical (idempotent)" cmp -s "${S}" "${TMP}/settings.after-first"
is_true "re-run leaves CLAUDE.md identical (one block)" cmp -s "${H}/.claude/CLAUDE.md" "${TMP}/claude.after-first"
is_true "re-run creates no second backup" test "$(ls -d "${H}/.claude"/backup-* | wc -l | tr -d ' ')" = "1"
# 4: a rule/hook the team no longer ships disappears on the next run
SHIP="${CLONE}/settings.json"
jq '.permissions.allow -= ["Bash(npm test)"] | .hooks.SessionStart[0].hooks[0].command |= sub("session-start.sh"; "renamed-start.sh")' "${SHIP}" > "${TMP}/ship.json" && cp "${TMP}/ship.json" "${SHIP}"
inst
is_false "a rule the team dropped is removed" jq -e '.permissions.allow | index("Bash(npm test)")' "${S}"
is_true "the user's own rule is still there" jq -e '.permissions.allow | index("Bash(make *)")' "${S}"
is_false "the old hook name is gone" grep -q 'session-start.sh' "${S}"
is_true "the renamed hook is present once" test "$(grep -c 'renamed-start.sh' "${S}")" = "1"
cp "${ROOT}/settings.json" "${SHIP}"
# a dropped command file is pruned
touch "${CLONE}/commands/zzz-temp.md"; inst
is_true "new team command is linked" test -L "${H}/.claude/commands/zzz-temp.md"
rm "${CLONE}/commands/zzz-temp.md"; inst
is_false "a command the team removed is unlinked" test -e "${H}/.claude/commands/zzz-temp.md"
jq '.hooks.SessionStart += [{"hooks":[{"type":"command","command":"/old/clone/hooks/auto-pull.sh"}]}]' "${S}" > "${TMP}/old.json" && cp "${TMP}/old.json" "${S}"
inst --no-autopull
is_false "re-install removes the auto-update hook of older versions" grep -q 'auto-pull' "${S}"
inst --uninstall; got=$?
if [[ ${got} -eq 0 ]]; then ok "install.sh --uninstall succeeds"; else bad "uninstall" "exit ${got}: $(cat "${TMP}/out")"; fi
is_false "uninstall removed the import block" grep -q 'claude-standards' "${H}/.claude/CLAUDE.md"
is_true "uninstall kept the user's CLAUDE.md content" grep -q 'my own notes' "${H}/.claude/CLAUDE.md"
is_false "uninstall removed team command links" test -e "${H}/.claude/commands/review-mr.md"
is_false "uninstall removed rule copies" test -e "${H}/.claude/rules/team-aws.md"
is_true "uninstall kept the user's own files" test -f "${H}/.claude/commands/mine.md" -a -f "${H}/.claude/rules/my.md"
is_false "uninstall removed team hooks from settings" grep -q "${CLONE}" "${S}"
is_true "uninstall kept the user's own hook and allow" jq -e '(.permissions.allow | index("Bash(make *)")) and ([.hooks.PostToolUse[].hooks[].command] | any(. == "echo mine"))' "${S}"
is_false "uninstall removed the team's ask rules" bash -c "jq -e '(.permissions.ask // []) | length > 0' '${S}'"
is_false "uninstall removed the team's allow rules" jq -e '.permissions.allow | index("Bash(npm test)")' "${S}"
is_true "uninstall kept a rule the user had before" jq -e '.permissions.allow | index("Bash(git status)")' "${S}"
is_false "uninstall removed the marker" test -e "${M}"
# migration from v1.1/v1.2 (whole-directory symlinks)
H="${TMP}/home-legacy"
rm -rf "${H}"; mkdir -p "${H}/.claude/backup-20260101-000000/commands" "${H}/.claude/rules"
echo "legacy claude" > "${H}/.claude/backup-20260101-000000/CLAUDE.md"
echo mine > "${H}/.claude/backup-20260101-000000/commands/mine.md"
ln -s "${CLONE}/CLAUDE.md" "${H}/.claude/CLAUDE.md"
ln -s "${CLONE}/commands" "${H}/.claude/commands"
ln -s "${CLONE}/agents" "${H}/.claude/agents"
ln -s "${CLONE}/rules" "${H}/.claude/rules2"; rmdir "${H}/.claude/rules"; mv "${H}/.claude/rules2" "${H}/.claude/rules"
echo '{}' > "${H}/.claude/settings.json"
inst; got=$?
if [[ ${got} -eq 0 ]]; then ok "migration from dir symlinks succeeds"; else bad "legacy migration" "exit ${got}: $(cat "${TMP}/out")"; fi
is_false "legacy CLAUDE.md symlink replaced" test -L "${H}/.claude/CLAUDE.md"
is_true "legacy backup of CLAUDE.md restored and import appended" bash -c "grep -q 'legacy claude' '${H}/.claude/CLAUDE.md' && grep -qxF '@${CLONE}/CLAUDE.md' '${H}/.claude/CLAUDE.md'"
is_true "the clone's own CLAUDE.md was not modified" bash -c "! grep -q 'claude-standards:begin' '${CLONE}/CLAUDE.md'"
is_false "legacy commands dir symlink replaced by a real directory" test -L "${H}/.claude/commands"
is_true "user's file restored from the backup" test -f "${H}/.claude/commands/mine.md"
is_true "team commands linked per file after migration" test -L "${H}/.claude/commands/review-mr.md"
is_false "the clone's commands/ got no stray files" test -e "${CLONE}/commands/mine.md"
inst --uninstall
is_true "legacy migrated install uninstalls cleanly" test ! -e "${H}/.claude/commands/review-mr.md"
H="${TMP}/home"

RH="${TMP}/readme-home"
mkdir -p "${RH}"
expect "install.sh into a clean home (README check)" 0 env HOME="${RH}" "${CLONE}/install.sh" --no-autopull
for d in agents commands rules; do
  is_true "${d}/README.md exists in the standards" test -f "${CLONE}/${d}/README.md"
done
for f in agents/README.md commands/README.md rules/team-README.md; do
  is_false "install.sh does not install ${f}" test -e "${RH}/.claude/${f}"
done

printf '== install-project.sh and the v1.3.0 -> v1.3.1 migration ==\n'
# a v1.3.0 install left rules/team-old-rule.md; the new install must remove it
inst
printf 'old copy\n' > "${H}/.claude/rules/team-old-rule.md"
printf 'user copy\n' > "${H}/.claude/rules/team-mine-not-ours.md"
jq '.copies += ["rules/team-old-rule.md"]' "${H}/.claude/.claude-standards-install.json" > "${TMP}/m.json" && mv "${TMP}/m.json" "${H}/.claude/.claude-standards-install.json"
inst
is_false "re-install removes the old team-old-rule.md copy recorded by v1.3.0" test -e "${H}/.claude/rules/team-old-rule.md"
is_true "re-install keeps a rule copy it never installed" test -f "${H}/.claude/rules/team-mine-not-ours.md"
is_true "re-install keeps the generic team rules" test -f "${H}/.claude/rules/team-aws.md"

IR="${TMP}/projrepo"
new_module "${IR}"
mkdir -p "${IR}/.claude"
echo '{"permissions":{"allow":["Bash(npm test)"],"deny":["Read(./.env)"]},"model":"sonnet"}' > "${IR}/.claude/settings.json"
printf '# my rule\n' > "${IR}/.claude/rules/mine.md" 2>/dev/null || { mkdir -p "${IR}/.claude/rules"; printf '# my rule\n' > "${IR}/.claude/rules/mine.md"; }
expect "install-project.sh rejects an unknown project" 1 "${CLONE}/scripts/install-project.sh" nonesuch "${IR}"
expect "install-project.sh example <repo>" 0 "${CLONE}/scripts/install-project.sh" example "${IR}"
is_true "project rules are copied into the repo's .claude/rules" bash -c "test -f '${IR}/.claude/rules/example-money.md'"
is_true "architecture doc is copied under .claude/projects/example" test -f "${IR}/.claude/projects/example/architecture.md"
is_true "repo gets a CLAUDE.md from the template when it had none" grep -q 'Gotchas' "${IR}/CLAUDE.md"
is_true "standards-project records the project" grep -qx example "${IR}/.claude/standards-project"
is_true "AWS CLI and sam/cdk/terraform deploys are denied in the repo" jq -e '.permissions.deny | index("Bash(aws *)") and index("Bash(curl *amazonaws.com*)") and index("Bash(sam deploy *)") and index("Bash(terraform apply *)")' "${IR}/.claude/settings.json"
is_true "the repo's own settings survive" jq -e '.model == "sonnet" and (.permissions.allow | index("Bash(npm test)")) and (.permissions.deny | index("Read(./.env)"))' "${IR}/.claude/settings.json"
is_true "the repo's own rule survives" test -f "${IR}/.claude/rules/mine.md"
is_false "install-project.sh never creates .standards-manifest (user-level hooks must keep running)" test -e "${IR}/.claude/.standards-manifest"
is_true "user-level hooks still do not stand down in that repo" bash -c "
  source '${CLONE}/hooks/_common.sh'; CLAUDE_PROJECT_DIR='${IR}'; cs_should_skip && exit 1 || exit 0"
before=$(cd "${IR}" && find . -path ./.git -prune -o -type f -exec cksum {} + | sort)
expect "install-project.sh is idempotent (second run)" 0 "${CLONE}/scripts/install-project.sh" example "${IR}"
after=$(cd "${IR}" && find . -path ./.git -prune -o -type f -exec cksum {} + | sort)
is_true "second run changes nothing" test "${before}" = "${after}"
echo "# my own CLAUDE" > "${IR}/CLAUDE.md"
"${CLONE}/scripts/install-project.sh" example "${IR}" >/dev/null 2>&1
is_true "an existing CLAUDE.md is not overwritten" test "$(cat "${IR}/CLAUDE.md")" = "# my own CLAUDE"
expect "install-project.sh --remove example" 0 "${CLONE}/scripts/install-project.sh" --remove example "${IR}"
is_false "--remove deletes the project rules" bash -c "ls '${IR}/.claude/rules' | grep -q '^example-'"
is_true "--remove keeps the repo's own rule" test -f "${IR}/.claude/rules/mine.md"
is_true "--remove restores the repo's own settings" jq -e '(.permissions.deny == ["Read(./.env)"]) and (.permissions.allow == ["Bash(npm test)"])' "${IR}/.claude/settings.json"
is_false "--remove drops the standards-project file when empty" test -e "${IR}/.claude/standards-project"
printf '== skills (v1.4.0) ==\n'
# --- static: the shipped skills ------------------------------------------------
for s in aws-core aws-api-gateway kong-gateway; do
  is_true "skills/${s}/SKILL.md exists" test -f "${ROOT}/skills/${s}/SKILL.md"
done
expect "validate-skills.py passes on the shipped skills" 0 python3 -I "${ROOT}/scripts/validate-skills.py" "${ROOT}"
out_has "validator counts the three skills" '3 skill\(s\) OK'
is_false "skills contain no 12-digit account ids" bash -c "grep -REq '(^|[^0-9])[0-9]{12}([^0-9]|$)' '${ROOT}/skills'"
is_true "aws-core: no changes to any real AWS account from the session" grep -q 'No changes to any real AWS account' "${ROOT}/skills/aws-core/SKILL.md"
is_true "aws-core: LocalStack is a team decision (auth token, non-commercial free plan)" bash -c "grep -q 'auth token' '${ROOT}/skills/aws-core/references/testing-and-investigation.md' && grep -q 'non-commercial' '${ROOT}/skills/aws-core/references/testing-and-investigation.md'"
is_true "aws-api-gateway: explains payload format 1.0 vs 2.0" bash -c "grep -q 'APIGatewayV2HTTPEvent' '${ROOT}/skills/aws-api-gateway/SKILL.md' && grep -q 'APIGatewayProxyRequestEvent' '${ROOT}/skills/aws-api-gateway/SKILL.md'"
is_true "kong-gateway: select_tags live in the file, not on the command line" bash -c "grep -q '_info.select_tags' '${ROOT}/skills/kong-gateway/SKILL.md' && grep -q 'never pass' '${ROOT}/skills/kong-gateway/SKILL.md'"
is_true "kong-gateway: never sync, apply or reset a shared gateway" grep -q 'deck gateway reset' "${ROOT}/skills/kong-gateway/SKILL.md"
is_true "settings.json asks before deck sync/apply and denies deck reset" jq -e '(.permissions.ask | index("Bash(deck gateway sync *)") and index("Bash(deck gateway apply *)") and index("Bash(deck sync *)")) and (.permissions.deny | index("Bash(deck gateway reset *)") and index("Bash(deck reset *)"))' "${ROOT}/settings.json"
is_false "rest-api.md no longer gives 29 s as a fixed API Gateway limit" grep -q 'below the API Gateway limit (29 s)' "${ROOT}/rules/rest-api.md"
is_true "rest-api.md: REST timeout raisable by quota, HTTP API 30 s" bash -c "grep -q 'raisable by quota' '${ROOT}/rules/rest-api.md' && grep -q 'HTTP APIs: 30 s' '${ROOT}/rules/rest-api.md'"

# --- the validator rejects broken skills ----------------------------------------
VS="${TMP}/vs"
copy_standards "${VS}"
bad_skill() {  # bad_skill NAME FRONTMATTER-NAME DESCRIPTION BODY
  mkdir -p "${VS}/skills/$1/references"
  printf -- '---\nname: %s\ndescription: %s\n---\n\n%s\n' "$2" "$3" "$4" > "${VS}/skills/$1/SKILL.md"
}
bad_skill wrong-name other-name "Does a thing. Use when testing." "body"
expect "validator: name must match the folder" 1 python3 -I "${VS}/scripts/validate-skills.py" "${VS}"
out_has "  ...and says so" "does not match the folder name"
rm -rf "${VS}/skills/wrong-name"
bad_skill long-desc long-desc "$(printf 'x%.0s' $(seq 1 1100))" "body"
expect "validator: description over 1024 characters" 1 python3 -I "${VS}/scripts/validate-skills.py" "${VS}"
rm -rf "${VS}/skills/long-desc"
bad_skill broken-link broken-link "Does a thing. Use when testing." "See [x](references/missing.md)."
expect "validator: link to a missing file" 1 python3 -I "${VS}/scripts/validate-skills.py" "${VS}"
out_has "  ...and names the link" "missing file"
rm -rf "${VS}/skills/broken-link"
bad_skill unlinked unlinked "Does a thing. Use when testing." "No links."
echo "# ref" > "${VS}/skills/unlinked/references/orphan.md"
expect "validator: reference file not linked from SKILL.md" 1 python3 -I "${VS}/scripts/validate-skills.py" "${VS}"
out_has "  ...and names the orphan" "orphan.md is not linked"
rm -rf "${VS}/skills/unlinked"
bad_skill claude-helper claude-helper "Does a thing. Use when testing." "body"
expect "validator: reserved word in the name" 1 python3 -I "${VS}/scripts/validate-skills.py" "${VS}"
rm -rf "${VS}/skills/claude-helper"
bad_skill plan plan "Does a thing. Use when testing." "body"
expect "validator: skill name clashes with a command" 1 python3 -I "${VS}/scripts/validate-skills.py" "${VS}"
rm -rf "${VS}/skills/plan"
expect "validator passes again once the bad skills are gone" 0 python3 -I "${VS}/scripts/validate-skills.py" "${VS}"

# --- install.sh: link mode ------------------------------------------------------
SC="${TMP}/skills-clone"
copy_standards "${SC}"
SH="${TMP}/skills-home"
mkdir -p "${SH}/.claude/skills/aws-core"
echo "my own aws-core" > "${SH}/.claude/skills/aws-core/SKILL.md"
expect "install.sh with a personal skill of the same name" 0 env HOME="${SH}" bash "${SC}/install.sh"
out_has "  ...warns that it kept the personal skill" 'kept your .*skills/aws-core; the team skill aws-core was not installed'
out_has "  ...lists the team skills" 'Team skills: /aws-api-gateway, /aws-core, /kong-gateway'
is_true "personal aws-core kept as is" grep -qx 'my own aws-core' "${SH}/.claude/skills/aws-core/SKILL.md"
is_true "aws-api-gateway is a symlink to the clone's folder" bash -c "test -L '${SH}/.claude/skills/aws-api-gateway' && test \"\$(readlink '${SH}/.claude/skills/aws-api-gateway')\" = '${SC}/skills/aws-api-gateway'"
is_true "marker records linked skills, not the kept personal one" jq -e '(.links | index("skills/kong-gateway")) and (.links | index("skills/aws-core") | not) and .mode == "symlink"' "${SH}/.claude/.claude-standards-install.json"
cp "${SH}/.claude/.claude-standards-install.json" "${TMP}/marker-before"
expect "install.sh re-run" 0 env HOME="${SH}" bash "${SC}/install.sh"
is_true "re-run changes nothing in the record" cmp -s "${TMP}/marker-before" "${SH}/.claude/.claude-standards-install.json"
rm -r "${SC}/skills/kong-gateway"
expect "install.sh after the team dropped a skill" 0 env HOME="${SH}" bash "${SC}/install.sh"
out_has "  ...removes it" 'Removed \(no longer shipped\) .*skills/kong-gateway'
is_false "dropped skill link is gone" test -e "${SH}/.claude/skills/kong-gateway"
is_true "the clone's own folders were not touched by the removal" test -d "${SC}/skills/aws-api-gateway"
# a hand-edited record must never make the installer delete outside skills/<name>
mkdir -p "${SH}/.claude/keepme" && echo keep > "${SH}/.claude/keepme/file"
jq '.copies += ["skills/../keepme", "skills/aws-core/..", "keepme"]' "${SH}/.claude/.claude-standards-install.json" > "${TMP}/m.json" && cp "${TMP}/m.json" "${SH}/.claude/.claude-standards-install.json"
expect "install.sh with a tampered record" 0 env HOME="${SH}" bash "${SC}/install.sh"
is_true "tampered entries removed nothing (keepme and the personal skill survive)" bash -c "test -f '${SH}/.claude/keepme/file' && grep -qx 'my own aws-core' '${SH}/.claude/skills/aws-core/SKILL.md'"
expect "uninstall" 0 env HOME="${SH}" bash "${SC}/install.sh" --uninstall
is_false "uninstall removed the team skill links" test -e "${SH}/.claude/skills/aws-api-gateway"
is_true "uninstall kept the personal skill" grep -qx 'my own aws-core' "${SH}/.claude/skills/aws-core/SKILL.md"
is_true "uninstall left the clone's skills in place" test -f "${SC}/skills/aws-core/SKILL.md"

# --- install.sh: copy mode (no symlinks) ----------------------------------------
SC2="${TMP}/skills-clone2"
copy_standards "${SC2}"
SH2="${TMP}/skills-home2"
mkdir -p "${SH2}" "${TMP}/noln"
printf '#!/bin/sh\nexit 1\n' > "${TMP}/noln/ln"; chmod +x "${TMP}/noln/ln"
expect "install.sh where symlinks fail" 0 env HOME="${SH2}" PATH="${TMP}/noln:${PATH}" bash "${SC2}/install.sh"
is_true "skills are copied folders, not links" bash -c "test -d '${SH2}/.claude/skills/aws-core' && ! test -L '${SH2}/.claude/skills/aws-core' && test -f '${SH2}/.claude/skills/aws-core/references/iam-policies.md'"
is_true "marker: copy mode, skills recorded as copies" jq -e '.mode == "copy" and (.copies | index("skills/aws-core")) and (.copies | index("skills/kong-gateway"))' "${SH2}/.claude/.claude-standards-install.json"
echo "team update" >> "${SC2}/skills/aws-core/SKILL.md"
expect "re-run refreshes copied skills" 0 env HOME="${SH2}" PATH="${TMP}/noln:${PATH}" bash "${SC2}/install.sh"
is_true "  ...with the new content" bash -c "tail -1 '${SH2}/.claude/skills/aws-core/SKILL.md' | grep -qx 'team update'"
rm -r "${SC2}/skills/aws-api-gateway"
expect "re-run after a dropped skill (copy mode)" 0 env HOME="${SH2}" PATH="${TMP}/noln:${PATH}" bash "${SC2}/install.sh"
is_false "  ...removes the copied folder" test -e "${SH2}/.claude/skills/aws-api-gateway"
expect "uninstall (copy mode)" 0 env HOME="${SH2}" PATH="${TMP}/noln:${PATH}" bash "${SC2}/install.sh" --uninstall
is_false "  ...removes every copied skill and the empty skills folder" test -e "${SH2}/.claude/skills"


printf '== install.ps1 (PowerShell, if available) ==\n'
PWSH=$(command -v pwsh || true)
if [[ -z "${PWSH}" ]]; then
  printf 'skip - pwsh not installed: install.ps1 was NOT exercised\n'
else
  copy_standards "${TMP}/psclone"
  HA="${TMP}/home-sh"; HB="${TMP}/home-ps"
  for hh in "${HA}" "${HB}"; do
    mkdir -p "${hh}/.claude/commands"
    echo mine > "${hh}/.claude/commands/plan.md"
    printf '# my claude\nmy own notes\n' > "${hh}/.claude/CLAUDE.md"
    echo '{"permissions":{"allow":["Bash(make *)"]}}' > "${hh}/.claude/settings.json"
  done
  HOME="${HA}" "${TMP}/psclone/install.sh" > "${TMP}/out" 2>&1
  HOME="${HB}" "${PWSH}" -NoProfile -File "${TMP}/psclone/install.ps1" > "${TMP}/out" 2>&1; got=$?
  if [[ ${got} -eq 0 ]]; then ok "install.ps1 succeeds"; else bad "install.ps1" "exit ${got}: $(cat "${TMP}/out")"; fi
  is_true "ps1 and sh produce the same settings.json (apart from the session hook)" bash -c "diff <(jq -S 'del(.hooks.SessionStart)' '${HA}/.claude/settings.json') <(jq -S 'del(.hooks.SessionStart)' '${HB}/.claude/settings.json')"
  is_true "ps1 and sh write the same CLAUDE.md (apart from the marker comment naming the script)" bash -c "diff <(grep -v 'claude-standards:begin' '${HA}/.claude/CLAUDE.md') <(grep -v 'claude-standards:begin' '${HB}/.claude/CLAUDE.md')"
  is_true "ps1 and sh record the same added rules, links and copies" bash -c "diff <(jq -S '{added,links,copies}' '${HA}/.claude/.claude-standards-install.json') <(jq -S '{added,links,copies}' '${HB}/.claude/.claude-standards-install.json')"
  is_true "ps1 keeps the user's own plan.md" test "$(cat "${HB}/.claude/commands/plan.md")" = "mine"
  is_true "ps1 installs every team skill (link, junction or copy)" bash -c "for d in '${TMP}/psclone'/skills/*/; do n=\$(basename \"\$d\"); test -f '${HB}/.claude/skills/'\"\$n\"/SKILL.md || exit 1; done"
  cp "${HB}/.claude/settings.json" "${TMP}/ps-settings1"
  HOME="${HB}" "${PWSH}" -NoProfile -File "${TMP}/psclone/install.ps1" -Quiet > "${TMP}/out" 2>&1
  is_true "install.ps1 re-run is idempotent" cmp -s "${HB}/.claude/settings.json" "${TMP}/ps-settings1"
  HOME="${HB}" "${PWSH}" -NoProfile -File "${TMP}/psclone/install.ps1" -Uninstall > "${TMP}/out" 2>&1; got=$?
  if [[ ${got} -eq 0 ]]; then ok "install.ps1 -Uninstall succeeds"; else bad "install.ps1 -Uninstall" "exit ${got}: $(cat "${TMP}/out")"; fi
  is_false "ps1 uninstall removes the team skills" test -e "${HB}/.claude/skills"
  is_true "ps1 uninstall leaves the clone's skills in place" test -f "${TMP}/psclone/skills/aws-core/SKILL.md"
  is_true "ps1 uninstall restores the user's settings and CLAUDE.md" bash -c "[ \"\$(jq -c . '${HB}/.claude/settings.json')\" = '{\"permissions\":{\"allow\":[\"Bash(make *)\"]}}' ] && ! grep -q claude-standards '${HB}/.claude/CLAUDE.md'"
  # a jq that does not run
  mkdir -p "${TMP}/psnojq"; printf '#!/bin/bash\nexit 127\n' > "${TMP}/psnojq/jq"; chmod +x "${TMP}/psnojq/jq"
  HOME="${HB}" PATH="${TMP}/psnojq:${PATH}" "${PWSH}" -NoProfile -File "${TMP}/psclone/install.ps1" > "${TMP}/out" 2>&1; got=$?
  if [[ ${got} -ne 0 ]]; then ok "install.ps1 with a broken jq fails"; else bad "install.ps1 broken jq" "exit ${got}"; fi
  out_has "ps1 jq failure names winget" 'winget install jqlang\.jq'
  is_false "ps1 broken jq changed nothing" test -e "${HB}/.claude/.claude-standards-install.json"
fi

printf '\n%d passed, %d failed\n' "${pass}" "${failed}"
[[ ${failed} -eq 0 ]]
