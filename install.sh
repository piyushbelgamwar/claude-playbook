#!/usr/bin/env bash
# Install team Claude Code standards into ~/.claude for this developer.
# Works on macOS, Linux, WSL, and Git Bash. Idempotent.
#
# What it does (and never does):
#   - adds ONE managed block with an @-import of this clone's CLAUDE.md to your
#     ~/.claude/CLAUDE.md (your own content is kept)
#   - links each team command and agent as its own file in ~/.claude/commands
#     and ~/.claude/agents (your own files are never replaced)
#   - links each team skill folder into ~/.claude/skills/<name> (copies the
#     folder where symlinks are unavailable; your own skills are never replaced)
#   - copies the team rules to ~/.claude/rules/team-*.md
#   - merges settings.json (hooks and rules are recorded, so a later run removes
#     what the team stopped shipping; rules you had before are never removed)
#
# Usage:
#   ./install.sh                # install or refresh
#   ./install.sh --uninstall    # remove everything this installer added
#   ./install.sh --help
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: install.sh [--uninstall] [--help]

Installs this claude-standards clone at the user level so every repo you
open in Claude Code gets the shared rules, slash commands, skills, subagents,
and hooks, without changing those repos. Needs a working jq.

  --uninstall     Remove what this installer added (import block, linked
                  files and skills, rule copies, hooks, and the permission
                  rules it added)
  --help          Show this help

The script detects its own directory, so it is safe to run as
~/claude-standards/install.sh from any working directory.
USAGE
}

do_uninstall=false
no_autopull=false
after_pull=false
quiet=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --uninstall) do_uninstall=true ;;
    --no-autopull) no_autopull=true ;;   # accepted for older setups; does nothing
    --after-pull) after_pull=true; quiet=true ;;
    --quiet) quiet=true ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf 'install.sh: unknown option %s\n' "$1" >&2
      usage >&2
      exit 2
      ;;
  esac
  shift
done

say() {
  if [[ "${quiet}" != true ]]; then
    printf '%s\n' "$*"
  fi
}

warn() {
  printf 'install.sh: %s\n' "$*" >&2
}

# Resolve the repo root even when this file is invoked via a symlink.
source_path=${BASH_SOURCE[0]:-$0}
while [[ -L "${source_path}" ]]; do
  source_dir=$(cd "$(dirname -- "${source_path}")" && pwd)
  link_target=$(readlink -- "${source_path}" 2>/dev/null || readlink "${source_path}")
  if [[ "${link_target}" != /* ]]; then
    source_path="${source_dir}/${link_target}"
  else
    source_path=${link_target}
  fi
done
repo_root=$(cd "$(dirname -- "${source_path}")" && pwd)

if [[ ! -f "${repo_root}/CLAUDE.md" || ! -d "${repo_root}/commands" || ! -d "${repo_root}/hooks" ]]; then
  printf 'install.sh: %s does not look like a claude-standards checkout.\n' "${repo_root}" >&2
  exit 1
fi

# jq must actually run (a stub on PATH is not enough). Nothing is changed without it.
if ! command -v jq >/dev/null 2>&1 || ! jq --version >/dev/null 2>&1; then
  cat >&2 <<'HINT'
install.sh: a working jq is required (the installer and the secret-guard hook use it),
but `jq --version` did not run. Nothing was changed. Install jq, then re-run:

  macOS:   brew install jq
  Debian:  sudo apt-get install jq
  Fedora:  sudo dnf install jq
  Windows: winget install jqlang.jq   (then open a new terminal)
HINT
  exit 1
fi

claude_dir="${HOME}/.claude"
marker_file="${claude_dir}/.claude-standards-install.json"
settings_file="${claude_dir}/settings.json"
claude_md="${claude_dir}/CLAUDE.md"
settings_jq="${repo_root}/scripts/install-settings.jq"
backup_dir=""

BEGIN_MARK='<!-- claude-standards:begin (managed by install.sh; remove it with install.sh --uninstall) -->'
END_MARK='<!-- claude-standards:end -->'

timestamp() {
  date +%Y%m%d-%H%M%S
}

ensure_backup_dir() {
  if [[ -z "${backup_dir}" ]]; then
    backup_dir="${claude_dir}/backup-$(timestamp)"
    mkdir -p "${backup_dir}"
  fi
}

backup_copy() {
  local path=$1 base
  base=$(basename -- "${path}")
  ensure_backup_dir
  cp "${path}" "${backup_dir}/${base}"
  say "Backed up ${path} -> ${backup_dir}/${base}"
}

is_link_to() {
  local dest=$1
  local target=$2
  [[ -L "${dest}" ]] || return 1
  local current
  current=$(readlink -- "${dest}" 2>/dev/null || readlink "${dest}")
  if [[ "${current}" != /* ]]; then
    current="$(cd "$(dirname -- "${dest}")" && cd "$(dirname -- "${current}")" && pwd)/$(basename -- "${current}")"
  fi
  [[ "${current}" == "${target}" ]]
}

shell_quote() {
  # Single-quote a path for a hook command string (shell form).
  printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"
}

# --- marker (what an earlier run installed) ---------------------------------

marker_tmp=$(mktemp)
trap 'rm -f "${marker_tmp}"' EXIT
if [[ -f "${marker_file}" ]] && jq -e . "${marker_file}" >/dev/null 2>&1; then
  cp "${marker_file}" "${marker_tmp}"
else
  printf '{}\n' > "${marker_tmp}"
fi

prev_list() {  # prev_list links|copies -> one relative path per line
  jq -r --arg k "$1" '.[$k][]?' "${marker_tmp}"
}

in_list() {  # in_list NEEDLE LIST(newline separated)
  printf '%s\n' "$2" | grep -Fxq -- "$1"
}

prev_links=$(prev_list links)
prev_copies=$(prev_list copies)

# --- migration from v1.1 / v1.2 (whole-directory symlinks) -----------------

find_backup_item() {
  # Newest backup-* directory that still contains this name.
  local name=$1 dir
  for dir in $(printf '%s\n' "${claude_dir}"/backup-* | sort -r); do
    if [[ -e "${dir}/${name}" ]]; then
      printf '%s' "${dir}/${name}"
      return 0
    fi
  done
}

migrate_legacy() {
  local name dest saved f
  for name in CLAUDE.md commands agents rules; do
    dest="${claude_dir}/${name}"
    is_link_to "${dest}" "${repo_root}/${name}" || continue
    rm -f "${dest}"
    say "Removed the old whole-${name} symlink to this clone."
    saved=$(find_backup_item "${name}")
    if [[ "${name}" == "CLAUDE.md" ]]; then
      if [[ -n "${saved}" && ! -e "${dest}" ]]; then
        mv "${saved}" "${dest}"
        say "Restored your ${dest} from ${saved}"
      fi
    else
      mkdir -p "${dest}"
      if [[ -n "${saved}" && -d "${saved}" ]]; then
        for f in "${saved}"/*; do
          [[ -e "${f}" ]] || continue
          [[ -e "${dest}/$(basename -- "${f}")" ]] || mv "${f}" "${dest}/"
        done
        rmdir "${saved}" 2>/dev/null || true
        say "Restored your own files from ${saved} into ${dest}"
      fi
    fi
  done
}

# --- CLAUDE.md import block ---------------------------------------------------

import_line() {
  case "${repo_root}" in
    "${HOME}"/*) printf '@~/%s/CLAUDE.md' "${repo_root#"${HOME}"/}" ;;
    *) printf '@%s/CLAUDE.md' "${repo_root}" ;;
  esac
}

strip_block() {  # strip_block FILE -> content without our block
  awk -v b='<!-- claude-standards:begin' -v e='<!-- claude-standards:end -->' '
    index($0, b) == 1 { skip = 1 }
    !skip { print }
    skip && index($0, e) == 1 { skip = 0 }
  ' "$1"
}

ensure_import_block() {
  local content="" block new
  # Never write through a leftover symlink into this clone.
  if [[ -L "${claude_md}" ]]; then
    case "$(readlink -- "${claude_md}" 2>/dev/null || true)" in
      "${repo_root}"/*) rm -f "${claude_md}" ;;
    esac
  fi
  [[ -f "${claude_md}" ]] && content=$(strip_block "${claude_md}")
  block="${BEGIN_MARK}"$'\n'"$(import_line)"$'\n'"${END_MARK}"
  if [[ -n "${content}" ]]; then
    new="${content}"$'\n\n'"${block}"
  else
    new="${block}"
  fi
  if [[ -f "${claude_md}" ]] && printf '%s\n' "${new}" | cmp -s - "${claude_md}"; then
    return 0
  fi
  if [[ -f "${claude_md}" && "${after_pull}" != true ]] && ! grep -Fq 'claude-standards:begin' "${claude_md}"; then
    backup_copy "${claude_md}"
  fi
  printf '%s\n' "${new}" > "${claude_md}"
  say "Added the claude-standards import to ${claude_md} (your own content is kept)"
}

remove_import_block() {
  local content
  [[ -f "${claude_md}" ]] || return 0
  grep -Fq 'claude-standards:begin' "${claude_md}" || return 0
  content=$(strip_block "${claude_md}")
  if [[ -n "${content}" ]]; then
    printf '%s\n' "${content}" > "${claude_md}"
  else
    rm -f "${claude_md}"
  fi
  say "Removed the claude-standards import from ${claude_md}"
}

# --- commands, agents, rules --------------------------------------------------

links=()
copies=()

install_file_links() {  # install_file_links commands|agents
  local dir=$1 src base dest rel
  mkdir -p "${claude_dir}/${dir}"
  for src in "${repo_root}/${dir}"/*.md; do
    [[ -e "${src}" ]] || continue
    base=$(basename -- "${src}")
    [[ "${base}" == README.md ]] && continue   # folder guide, not a command/agent
    dest="${claude_dir}/${dir}/${base}"
    rel="${dir}/${base}"
    if [[ -L "${dest}" ]]; then
      if is_link_to "${dest}" "${src}"; then
        links+=("${rel}")
        continue
      elif in_list "${rel}" "${prev_links}"; then
        rm -f "${dest}"            # ours from another clone location
      else
        warn "kept your ${dest}; the team ${base} was not installed."
        continue
      fi
    elif [[ -e "${dest}" ]]; then
      if in_list "${rel}" "${prev_copies}"; then
        rm -f "${dest}"            # our own earlier copy (symlinks unavailable)
      else
        warn "kept your ${dest}; the team ${base} was not installed."
        continue
      fi
    fi
    ln -s "${src}" "${dest}" 2>/dev/null || true
    if [[ -L "${dest}" ]]; then
      links+=("${rel}")
    else
      cp "${src}" "${dest}"
      copies+=("${rel}")
    fi
  done
}

install_rule_copies() {
  local src name dest rel
  mkdir -p "${claude_dir}/rules"
  for src in "${repo_root}/rules"/*.md; do
    [[ -e "${src}" ]] || continue
    [[ "$(basename -- "${src}")" == README.md ]] && continue   # folder guide, not a rule
    name="team-$(basename -- "${src}")"
    dest="${claude_dir}/rules/${name}"
    rel="rules/${name}"
    if [[ -e "${dest}" || -L "${dest}" ]] && ! in_list "${rel}" "${prev_copies}"; then
      warn "kept your ${dest}; the team rule was not installed."
      continue
    fi
    rm -f "${dest}"
    cp "${src}" "${dest}"
    copies+=("${rel}")
  done
}

skill_rel_valid() {  # skill_rel_valid REL -> true for exactly "skills/<valid-name>"
  [[ "$1" =~ ^skills/[a-z0-9][a-z0-9-]{0,63}$ ]]
}

install_skill_links() {
  local src name dest rel
  [[ -d "${repo_root}/skills" ]] || return 0
  mkdir -p "${claude_dir}/skills"
  for src in "${repo_root}/skills"/*/; do
    src=${src%/}
    [[ -f "${src}/SKILL.md" ]] || continue
    name=$(basename -- "${src}")
    rel="skills/${name}"
    skill_rel_valid "${rel}" || continue
    dest="${claude_dir}/${rel}"
    if [[ -L "${dest}" ]]; then
      if is_link_to "${dest}" "${src}"; then
        links+=("${rel}")
        continue
      elif in_list "${rel}" "${prev_links}"; then
        rm -f "${dest}"            # ours, from another clone location
      else
        warn "kept your ${dest}; the team skill ${name} was not installed."
        continue
      fi
    elif [[ -e "${dest}" ]]; then
      if in_list "${rel}" "${prev_copies}" && [[ -d "${dest}" ]]; then
        rm -rf "${dest:?}"         # our own earlier copy (symlinks unavailable)
      else
        warn "kept your ${dest}; the team skill ${name} was not installed."
        continue
      fi
    fi
    ln -s "${src}" "${dest}" 2>/dev/null || true
    if [[ -L "${dest}" ]]; then
      links+=("${rel}")
    else
      rm -rf "${dest:?}" 2>/dev/null || true
      cp -R "${src}" "${dest}"
      copies+=("${rel}")
    fi
  done
}

# remove_owned REL VERB : remove a file, link or (skills only) copied folder
# that this installer recorded. Never follows a link into its target.
remove_owned() {
  local rel=$1 verb=$2 path
  case "${rel}" in /*|*..*) return 0 ;; esac
  path="${claude_dir}/${rel}"
  if [[ -L "${path}" || -f "${path}" ]]; then
    rm -f "${path:?}"
    say "${verb} ${path}"
  elif [[ -d "${path}" ]] && skill_rel_valid "${rel}"; then
    rm -rf "${path:?}"
    say "${verb} ${path}"
  fi
}

prune_removed() {
  local rel
  while IFS= read -r rel; do
    [[ -n "${rel}" ]] || continue
    case "${rel}" in /*|*..*) continue ;; esac
    if ! in_list "${rel}" "$(printf '%s\n' ${links[@]+"${links[@]}"})" \
      && ! in_list "${rel}" "$(printf '%s\n' ${copies[@]+"${copies[@]}"})"; then
      remove_owned "${rel}" "Removed (no longer shipped)"
    fi
  done <<< "$(printf '%s\n%s\n' "${prev_links}" "${prev_copies}")"
}

# --- settings.json ------------------------------------------------------------

added_json='{"allow":[],"deny":[],"ask":[],"keys":{}}'

update_settings() {  # update_settings install|uninstall
  local mode=$1 user_tmp result enable new
  user_tmp=$(mktemp)
  if [[ -f "${settings_file}" ]]; then
    if ! jq -e . "${settings_file}" >/dev/null 2>&1; then
      warn "${settings_file} is not valid JSON; backing it up and starting a new file."
      backup_copy "${settings_file}"
      rm -f "${settings_file}"
      printf '{}\n' > "${user_tmp}"
    else
      cp "${settings_file}" "${user_tmp}"
    fi
  else
    printf '{}\n' > "${user_tmp}"
  fi
  enable=false   # removes the auto-update hook an earlier version added
  result=$(jq -n -L "${repo_root}/scripts" \
    --slurpfile user "${user_tmp}" --slurpfile team "${repo_root}/settings.json" \
    --slurpfile marker "${marker_tmp}" \
    --arg repo "${repo_root}" --arg mode "${mode}" --arg enable "${enable}" \
    --arg cmd "$(shell_quote "${repo_root}/hooks/auto-pull.sh")" --arg shell "" \
    -f "${settings_jq}")
  new=$(jq '.settings' <<< "${result}")
  added_json=$(jq -c '.added' <<< "${result}")

  rm -f "${user_tmp}"
  if [[ -f "${settings_file}" ]] && printf '%s\n' "${new}" | cmp -s - "${settings_file}"; then
    return 0
  fi
  if [[ -f "${settings_file}" && "${after_pull}" != true ]]; then
    backup_copy "${settings_file}"
  fi
  printf '%s\n' "${new}" > "${settings_file}"
  say "Updated ${settings_file}"
}

write_marker() {
  local autopull=$1 tmp_added tmp_links tmp_copies tmp_repo mode=symlink
  tmp_added=$(mktemp); tmp_links=$(mktemp); tmp_copies=$(mktemp); tmp_repo=$(mktemp)
  printf '%s\n' "${added_json}" > "${tmp_added}"
  printf '%s\n' ${links[@]+"${links[@]}"} > "${tmp_links}"
  printf '%s\n' ${copies[@]+"${copies[@]}"} > "${tmp_copies}"
  printf '%s' "${repo_root}" > "${tmp_repo}"
  # "copy" only when symlinks were unavailable for commands/agents/skills (rules are always copies).
  case "$(cat "${tmp_copies}")" in
    *commands/*|*agents/*|*skills/*) mode=copy ;;
  esac
  jq -n --rawfile repo "${tmp_repo}" --arg mode "${mode}" --arg autopull "${autopull}" \
    --slurpfile added "${tmp_added}" --rawfile links "${tmp_links}" --rawfile copies "${tmp_copies}" \
    -f "${repo_root}/scripts/install-marker.jq" > "${marker_file}"
  rm -f "${tmp_added}" "${tmp_links}" "${tmp_copies}" "${tmp_repo}"
}

# --- uninstall / install ------------------------------------------------------

uninstall() {
  mkdir -p "${claude_dir}"
  update_settings uninstall

  local rel
  while IFS= read -r rel; do
    [[ -n "${rel}" ]] || continue
    remove_owned "${rel}" "Removed"
  done <<< "$(printf '%s\n%s\n' "${prev_links}" "${prev_copies}")"

  # Links created without a marker (or by an older version).
  local src dest
  for src in "${repo_root}"/commands/*.md "${repo_root}"/agents/*.md; do
    [[ -e "${src}" ]] || continue
    dest="${claude_dir}/$(basename -- "$(dirname -- "${src}")")/$(basename -- "${src}")"
    if is_link_to "${dest}" "${src}"; then
      rm -f "${dest}"
      say "Removed ${dest}"
    fi
  done
  for src in "${repo_root}"/skills/*/; do
    src=${src%/}
    [[ -d "${src}" ]] || continue
    dest="${claude_dir}/skills/$(basename -- "${src}")"
    if is_link_to "${dest}" "${src}"; then
      rm -f "${dest}"
      say "Removed ${dest}"
    fi
  done
  migrate_legacy
  remove_import_block
  rmdir "${claude_dir}/commands" "${claude_dir}/agents" "${claude_dir}/rules" "${claude_dir}/skills" 2>/dev/null || true

  if [[ -f "${marker_file}" ]]; then
    rm -f "${marker_file}"
    say "Removed ${marker_file}"
  fi
  say "Uninstall complete. Your own files and settings were left in place."
}

install() {
  mkdir -p "${claude_dir}"
  chmod +x "${repo_root}/hooks"/*.sh 2>/dev/null || true

  migrate_legacy
  ensure_import_block
  install_file_links commands
  install_file_links agents
  install_rule_copies
  install_skill_links
  prune_removed

  update_settings install

  write_marker false

  if [[ "${after_pull}" == true ]]; then
    return 0
  fi

  say ""
  say "Installed claude-standards from ${repo_root}"
  say "  ${claude_md}: one managed block imports ${repo_root}/CLAUDE.md"
  say "  ~/.claude/commands and agents: one symlink per team file (your own files are untouched)"
  say "  ~/.claude/rules/team-*.md: copies of the team rules (refreshed on each install run)"
  say "  ~/.claude/skills/<name>: one link per team skill folder (your own skills are untouched)"
  say "  Hooks run from ${repo_root}/hooks/ (absolute paths in settings.json)."
  say "  To update: get the latest files into this clone, then run install.sh again."
  say ""
  say "Open a new Claude Code session and type / to see team commands such as /plan and /review-mr."
  local skill_names="" d
  for d in "${repo_root}"/skills/*/; do
    [[ -f "${d}SKILL.md" ]] && skill_names="${skill_names:+${skill_names}, }/$(basename -- "${d}")"
  done
  [[ -z "${skill_names}" ]] || say "Team skills: ${skill_names} (Claude also loads them by itself when relevant; /skills lists them)."
  say "To undo: ${repo_root}/install.sh --uninstall"
}

if [[ "${do_uninstall}" == true ]]; then
  uninstall
else
  install
fi
