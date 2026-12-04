#!/usr/bin/env bash
# Copy a project package (projects/<name>/) into ONE repository's .claude/ so it
# can be committed there. Project rules never go to ~/.claude: only repos that
# opt in receive them.
#
# Usage:
#   scripts/install-project.sh <project> [repo-root]            install or refresh
#   scripts/install-project.sh --remove <project> [repo-root]   take it out again
#
# What it does in <repo-root>/.claude/:
#   - records the project in .claude/standards-project (the list of installed packages)
#   - copies rules/agents/commands, docs (to .claude/projects/<name>/) and tracks
#     them in .claude/.standards-project-manifest, pruning what the package dropped
#   - merges the project's settings.json overlay into .claude/settings.json and
#     records what it added in .claude/.standards-project.json, so a later run (or
#     --remove) takes back only what it added; the repo's own rules are kept
#   - copies the project's CLAUDE.template.md to CLAUDE.md only when the repo has none
# Needs jq. Idempotent.
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: install-project.sh [--remove] <project> [repo-root]

Installs projects/<project>/ into <repo-root>/.claude/ (default: current directory).
Commit the result. Re-run after claude-standards updates.
USAGE
}

remove=false
args=()
for a in "$@"; do
  case "${a}" in
    -h|--help) usage; exit 0 ;;
    --remove) remove=true ;;
    *) args+=("${a}") ;;
  esac
done
if [[ ${#args[@]} -lt 1 || ${#args[@]} -gt 2 ]]; then
  usage >&2
  exit 2
fi
project=${args[0]}

script_dir=$(cd -- "$(dirname -- "$0")" && pwd)
standards_root=$(cd -- "${script_dir}/.." && pwd)
# shellcheck source=lib.sh
source "${script_dir}/lib.sh"

if ! project_valid "${project}" || [[ ! -d "${standards_root}/projects/${project}" ]]; then
  printf 'install-project.sh: unknown project "%s". Available: %s\n' "${project}" \
    "$(find "${standards_root}/projects" -mindepth 1 -maxdepth 1 -type d -exec basename {} \; 2>/dev/null | tr '\n' ' ')" >&2
  exit 1
fi
if ! command -v jq >/dev/null 2>&1 || ! jq --version >/dev/null 2>&1; then
  printf 'install-project.sh: a working jq is required (brew install jq / apt-get install jq / winget install jqlang.jq). Nothing was changed.\n' >&2
  exit 1
fi

repo_root=$(cd -- "${args[1]:-$(pwd)}" && pwd)
if [[ "${repo_root}" == "${standards_root}" ]]; then
  printf 'install-project.sh: refusing to install into the claude-standards repo itself.\n' >&2
  exit 1
fi

dest="${repo_root}/.claude"
list_file="${dest}/standards-project"
manifest="${dest}/.standards-project-manifest"
marker="${dest}/.standards-project.json"
mkdir -p "${dest}"

# 1. The project list (.claude/standards-project).
names_now() {
  [[ -f "${list_file}" ]] || return 0
  sed -e 's/#.*$//' -e 's/[[:space:]]//g' "${list_file}" | sed '/^$/d' | LC_ALL=C sort -u
}
if [[ "${remove}" == true ]]; then
  if [[ -f "${list_file}" ]]; then
    grep -Ev "^[[:space:]]*${project}[[:space:]]*(#.*)?$" "${list_file}" > "${list_file}.tmp" || true
    mv "${list_file}.tmp" "${list_file}"
  fi
else
  if ! names_now | grep -Fxq -- "${project}"; then
    printf '%s\n' "${project}" >> "${list_file}"
  fi
fi
names=$(names_now)
[[ -n "${names}" ]] || rm -f "${list_file}"

# 2. Files.
new_list=$(mktemp)
overlay=$(mktemp)
next=$(mktemp)
user_tmp=$(mktemp)
marker_tmp=$(mktemp)
trap 'rm -f "${new_list}" "${overlay}" "${next}" "${user_tmp}" "${marker_tmp}"' EXIT
printf '{}\n' > "${overlay}"
while IFS= read -r name; do
  [[ -n "${name}" ]] || continue
  if ! project_valid "${name}" || [[ ! -d "${standards_root}/projects/${name}" ]]; then
    printf 'install-project.sh: unknown project "%s" in %s\n' "${name}" "${list_file}" >&2
    exit 1
  fi
  while IFS=$'\t' read -r src rel; do
    [[ -n "${src}" ]] || continue
    mkdir -p "$(dirname -- "${dest}/${rel}")"
    cp "${standards_root}/${src}" "${dest}/${rel}"
    printf '%s\n' "${rel}" >> "${new_list}"
  done < <(project_map "${standards_root}" "${name}")
  if [[ -f "${standards_root}/projects/${name}/settings.json" ]]; then
    jq -n -L "${script_dir}" --slurpfile user "${standards_root}/projects/${name}/settings.json" --slurpfile team "${overlay}" \
      -f "${script_dir}/merge-user-settings.jq" > "${next}" && cp "${next}" "${overlay}"
  fi
done <<< "${names}"
touch "${new_list}"
LC_ALL=C sort -u -o "${new_list}" "${new_list}"

if [[ -f "${manifest}" ]]; then
  while IFS= read -r rel; do
    [[ -n "${rel}" ]] || continue
    case "${rel}" in /*|*..*) continue ;; esac
    if ! grep -Fxq -- "${rel}" "${new_list}" && [[ -f "${dest}/${rel}" ]]; then
      rm -f "${dest}/${rel}"
      printf 'install-project.sh: removed .claude/%s (no longer in the project package)\n' "${rel}"
      rmdir "$(dirname -- "${dest}/${rel}")" 2>/dev/null || true
    fi
  done < "${manifest}"
fi
prune_empty_skill_dirs "${dest}"
if [[ -s "${new_list}" ]]; then cp "${new_list}" "${manifest}"; else rm -f "${manifest}"; fi

# 3. settings.json: strip what an earlier run added, merge the overlays, record it.
if [[ -f "${dest}/settings.json" ]] && jq -e . "${dest}/settings.json" >/dev/null 2>&1; then
  cp "${dest}/settings.json" "${user_tmp}"
elif [[ -f "${dest}/settings.json" ]]; then
  printf 'install-project.sh: .claude/settings.json is not valid JSON; leaving it and the overlay alone.\n' >&2
  user_tmp=""
else
  printf '{}\n' > "${user_tmp}"
fi
if [[ -n "${user_tmp}" ]]; then
  if [[ -f "${marker}" ]] && jq -e . "${marker}" >/dev/null 2>&1; then cp "${marker}" "${marker_tmp}"; else printf '{}\n' > "${marker_tmp}"; fi
  mode=install
  [[ -n "${names}" ]] || mode=uninstall
  result=$(jq -n -L "${script_dir}" --slurpfile user "${user_tmp}" --slurpfile team "${overlay}" --slurpfile marker "${marker_tmp}" \
    --arg repo "" --arg mode "${mode}" --arg enable false --arg cmd "" --arg shell "" \
    -f "${script_dir}/install-settings.jq")
  new_settings=$(jq '.settings' <<< "${result}")
  if [[ "${new_settings}" != "{}" || -f "${dest}/settings.json" ]]; then
    printf '%s\n' "${new_settings}" > "${dest}/settings.json"
  fi
  if [[ -n "${names}" ]]; then
    jq '{added: .added}' <<< "${result}" > "${marker}"
  else
    rm -f "${marker}"
  fi
fi

# 4. CLAUDE.md template, only for a repo that has none.
if [[ "${remove}" != true && ! -f "${repo_root}/CLAUDE.md" && -f "${standards_root}/projects/${project}/CLAUDE.template.md" ]]; then
  cp "${standards_root}/projects/${project}/CLAUDE.template.md" "${repo_root}/CLAUDE.md"
  printf 'install-project.sh: created CLAUDE.md from the %s template (fill in the blanks).\n' "${project}"
fi

if [[ "${remove}" == true ]]; then
  printf 'install-project.sh: removed project "%s" from %s\n' "${project}" "${repo_root}"
else
  printf 'install-project.sh: installed project "%s" into %s/.claude\n' "${project}" "${repo_root}"
  printf '  Commit .claude/ (rules, skills, settings.json, projects/%s/, standards-project) and CLAUDE.md.\n' "${project}"
  if [[ ! -f "${repo_root}/CLAUDE.md" ]] || ! grep -q "claude-standards\|projects/${project}" "${repo_root}/CLAUDE.md" 2>/dev/null; then
    printf '  If the repo already had a CLAUDE.md, merge the Gotchas from .claude/projects/%s/CLAUDE.template.md into it.\n' "${project}"
  fi
fi
