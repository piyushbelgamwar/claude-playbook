#!/usr/bin/env bash
# PreToolUse hook for Write|Edit: refuse to write secrets.
#
# Blocks (exit 2, reason on stderr) when:
#   - the target is a credential-style file (.env, ~/.aws/credentials, keys, ...)
#   - the new content has an AWS access key id, an AWS secret key, a session
#     token, a PEM private key, or an account id in an ARN / account-id key
#   - a config file (yml, yaml, properties, conf, ini, toml, tf, tfvars) sets a
#     key ending in password/secret/api-key/access-key/private-key/token to a
#     literal value (placeholders such as ${DB_PASSWORD} are allowed)
#   - an Angular environment*.ts/js file sets such a key to a quoted literal of
#     8+ characters
#   - ts/js/java/kt code (not tests) assigns a quoted 20+ character mixed
#     letters-and-digits literal to such a key
# Suppress a deliberate false positive by putting "nosecret" in a comment on
# that line (for example a public Firebase web apiKey).
#
# Applies in EVERY repo, including non-team ones: it only ever refuses to write
# secrets, so it is harmless where it does not apply.
#
# Fails CLOSED: with no working JSON tool (jq --version / python3 must actually
# run) the write is blocked with a message saying what to install. Invalid JSON
# input gets a different message.
set -u

# shellcheck source=_common.sh
source "$(dirname -- "$0")/_common.sh"

block() {
  printf 'block-secrets: %s\n' "$1" >&2
  exit 2
}

input=$(cat || true)
[[ -n "${input}" ]] || block "empty hook input; refusing to guess. Re-run the tool call."

tmp=$(mktemp "${TMPDIR:-/tmp}/block-secrets.XXXXXX") || block "cannot create a temp file"
trap 'rm -f "${tmp}"' EXIT

json_fail() {
  case $1 in
    3) block "no working JSON tool found, so this write cannot be checked. 'jq --version' must run (or python3 must run; the Windows Store python3 stub does not count). Install jq: brew install jq / apt-get install jq / winget install jqlang.jq. Blocking until then." ;;
    *) block "the hook input is not valid JSON (jq/python3 are fine; this looks like a Claude Code or hook-wiring problem)." ;;
  esac
}

file_path=$(cs_json_get "${input}" tool_input.file_path); rc=$?
[[ ${rc} -eq 0 ]] || json_fail "${rc}"
cs_json_get "${input}" tool_input.content > "${tmp}"; rc=$?
[[ ${rc} -eq 0 ]] || json_fail "${rc}"
if [[ ! -s "${tmp}" ]]; then
  cs_json_get "${input}" tool_input.new_string > "${tmp}"; rc=$?
  [[ ${rc} -eq 0 ]] || json_fail "${rc}"
fi

[[ -n "${file_path}" ]] || exit 0

# Only the duplicate guard applies here; the team-repo allowlist does not.
project_dir=${CLAUDE_PROJECT_DIR:-$(pwd)}
if cs_should_skip "$0" "${project_dir}" secrets; then
  exit 0
fi

base=$(basename -- "${file_path}")
lower=$(printf '%s' "${base}" | tr '[:upper:]' '[:lower:]')
norm_path=${file_path//\\//}

# 1. Path rules.
case "${lower}" in
  .env.example|.env.sample|.env.template|.env.dist) ;;   # templates are fine
  .env|.env.*) block "refusing to write ${base}: environment files hold secrets. Document variable names in .env.example instead." ;;
  credentials|credentials.json|credentials.csv|id_rsa|id_ed25519|id_ecdsa|*.p12|*.pfx|*.jks|*.keystore)
    block "refusing to write ${base}: this file type holds credentials or private keys." ;;
esac
case "${norm_path}" in
  */.aws/credentials|*/.aws/config) block "refusing to write ${norm_path}: AWS credentials and profiles are managed outside the repo." ;;
esac

# 2. Content rules that apply to every file type.
is_example() { grep -Evi 'example|placeholder|xxxx' ; }

m=$(grep -Eo '(^|[^A-Za-z0-9])(AKIA|ASIA)[0-9A-Z]{16}([^A-Za-z0-9]|$)' "${tmp}" | is_example | head -n1) || true
[[ -z "${m}" ]] || block "content looks like an AWS access key id (AKIA/ASIA...). Use IAM roles, SSO or environment variables."

m=$(grep -Ein "aws[a-z0-9_ .-]{0,20}secret[a-z0-9_ .-]{0,12}[:=][[:space:]]*[\"']?[A-Za-z0-9/+=]{30,}" "${tmp}" | is_example | head -n1) || true
[[ -z "${m}" ]] || block "content looks like an AWS secret access key (line ${m%%:*}). Never hardcode it."

m=$(grep -Ein "aws[_-]?session[_-]?token[\"']?[[:space:]]*[:=][[:space:]]*[\"']?[A-Za-z0-9/+=]{20,}" "${tmp}" | is_example | head -n1) || true
[[ -z "${m}" ]] || block "content looks like an AWS session token (line ${m%%:*})."

if grep -Eq -- '-----BEGIN [A-Z ]*PRIVATE KEY-----' "${tmp}"; then
  block "content contains a PEM private key."
fi

known_example_accounts=':(123456789012|000000000000|111111111111|999999999999):'
m=$(grep -Eo 'arn:aws[a-z-]*:[a-z0-9-]+:[a-z0-9-]*:[0-9]{12}:' "${tmp}" | grep -Ev "${known_example_accounts}" | head -n1) || true
[[ -z "${m}" ]] || block "content has a real-looking AWS account id in an ARN (${m%:}). Use a variable, a parameter, or the 123456789012 example id."

m=$(grep -Eio "account[_-]?id[\"']?[[:space:]]*[:=][[:space:]]*[\"']?[0-9]{12}([^0-9]|$)" "${tmp}" | grep -Ev '(123456789012|000000000000|111111111111|999999999999)' | head -n1) || true
[[ -z "${m}" ]] || block "content has a real-looking 12-digit AWS account id in an account-id key. Use a variable or the 123456789012 example id."

# 3. Hardcoded credential-like values, by file kind.
ext="${lower##*.}"
level=""
case "${ext}" in
  yml|yaml|properties|conf|cfg|ini|toml|tf|tfvars) level="config" ;;
  ts|tsx|js|jsx|mjs|cjs|java|kt)
    case "${lower}" in
      environment*.ts|environment*.js) level="env" ;;
      *.spec.*|*.test.*|*test.java|*tests.java|*it.java|*test.kt|*tests.kt) level="" ;;
      *) case "${norm_path}" in
           */test/*|*/tests/*|*/__tests__/*|*/e2e/*|*/__mocks__/*|*/fixtures/*) level="" ;;
           *) level="code" ;;
         esac ;;
    esac ;;
esac
[[ -n "${level}" ]] || exit 0

key_re='(^|[^A-Za-z0-9])[A-Za-z0-9_.-]*(password|passwd|pwd|secret|api[_-]?key|access[_-]?key|private[_-]?key|token)["'"'"']?[[:space:]]*[:=][[:space:]]*(.*)$'
placeholder_re='^(\$\{.*|\$\(.*|\{\{.*|<.*>|%.*|#\{.*|ENC\(.*|!.*|\*+|x+|\.+|changeme|change[-_]me|replace[-_]?me|todo|your[-_].*|example.*|dummy.*|placeholder.*|none|null|nil|true|false|yes|no|password|secret|token|test|vault:.*|ssm:.*|secretsmanager:.*|\$[A-Za-z_][A-Za-z0-9_]*)$'

shopt -s nocasematch
lineno=0
while IFS= read -r line || [[ -n "${line}" ]]; do
  lineno=$((lineno + 1))
  line=${line%$'\r'}
  [[ "${line}" =~ ^[[:space:]]*(#|//|\*|/\*|\;) ]] && continue
  [[ "${line}" == *nosecret* ]] && continue
  [[ "${line}" =~ ${key_re} ]] || continue
  keyword=${BASH_REMATCH[2]}
  value=${BASH_REMATCH[3]}
  # Trim, drop trailing comment / comma / semicolon.
  value=${value%%[[:space:]]#*}
  value=${value%%[[:space:]]//*}
  value=${value%[,;]}
  value=${value#"${value%%[![:space:]]*}"}
  value=${value%"${value##*[![:space:]]}"}
  quoted=0
  if [[ "${value}" =~ ^[\"\'].*[\"\']$ ]]; then
    quoted=1
    value=${value#[\"\']}
    value=${value%[\"\']}
  fi
  [[ "${value}" =~ [[:space:]] ]] && continue        # prose or an expression, not a credential
  [[ "${value}" =~ ${placeholder_re} ]] && continue
  case "${level}" in
    config)
      [[ ${#value} -ge 4 ]] || continue
      ;;
    env)
      [[ ${quoted} -eq 1 && ${#value} -ge 8 ]] || continue
      ;;
    code)
      [[ ${quoted} -eq 1 && ${#value} -ge 20 ]] || continue
      [[ "${value}" =~ ^[A-Za-z0-9/+=_.~-]+$ && "${value}" =~ [0-9] && "${value}" =~ [A-Za-z] ]] || continue
      ;;
  esac
  if [[ "${keyword}" == "token" && "${value}" =~ ^[0-9]+$ ]]; then continue; fi
  block "line ${lineno} sets a ${keyword}-style key to a literal value in ${base}. Use a placeholder like \${DB_PASSWORD} or an environment variable (process.env / System.getenv), or AWS Secrets Manager. If this is a deliberate public value, add a comment containing 'nosecret' on that line."
done < "${tmp}"

exit 0
