#!/usr/bin/env bash
# Shared helpers for install-project.sh. Source this file; do not run it.

# --- skills (skills/<name>/SKILL.md plus supporting files) -----------------
# Every file under a valid skill folder is copied with its relative path kept
# and recorded file by file in the manifest.

# skill_name_valid NAME -> lowercase letters, digits and hyphens, 1-64 chars
skill_name_valid() {
  [[ "$1" =~ ^[a-z0-9][a-z0-9-]{0,63}$ ]]
}

# skill_map ROOT [PREFIX] -> lines "SOURCE-RELATIVE-TO-ROOT<TAB>DEST-RELATIVE-TO-.claude"
# for every regular file under ROOT/PREFIXskills/<name>/ (hidden files skipped).
# Only folders with a SKILL.md and a valid name count; paths containing a tab,
# a newline or ".." are skipped.
skill_map() {
  local root=$1 prefix=${2:-} base dir name f rel
  base="${root}/${prefix}skills"
  [[ -d "${base}" ]] || return 0
  for dir in "${base}"/*/; do
    dir=${dir%/}
    [[ -f "${dir}/SKILL.md" ]] || continue
    name=$(basename -- "${dir}")
    skill_name_valid "${name}" || continue
    while IFS= read -r -d '' f; do
      rel=${f#"${base}/"}
      case "${rel}" in *$'\t'*|*$'\n'*|*..*) continue ;; esac
      printf '%sskills/%s\tskills/%s\n' "${prefix}" "${rel}" "${rel}"
    done < <(find "${dir}" -type f ! -name '.*' -print0 | LC_ALL=C sort -z)
  done
}

# prune_empty_skill_dirs DEST : remove empty folders left under DEST/skills.
prune_empty_skill_dirs() {
  [[ -d "$1/skills" ]] || return 0
  find "$1/skills" -mindepth 1 -depth -type d -empty -delete 2>/dev/null || true
  rmdir "$1/skills" 2>/dev/null || true
}

# --- project packages (projects/<name>/) -----------------------------------
# project_valid NAME -> only [a-z0-9_-]
project_valid() {
  [[ "$1" =~ ^[a-z0-9][a-z0-9_-]*$ ]]
}

# project_map STANDARDS_ROOT NAME -> lines "SOURCE-RELATIVE-TO-ROOT<TAB>DEST-RELATIVE-TO-.claude"
project_map() {
  local root=$1 name=$2 base f d
  base="${root}/projects/${name}"
  for d in rules agents commands; do
    for f in "${base}/${d}"/*.md; do
      [[ -f "${f}" && "$(basename -- "${f}")" != README.md ]] || continue
      printf 'projects/%s/%s/%s\t%s/%s\n' "${name}" "${d}" "$(basename -- "${f}")" "${d}" "$(basename -- "${f}")"
    done
  done
  for f in "${base}/docs"/*; do
    [[ -f "${f}" ]] || continue
    printf 'projects/%s/docs/%s\tprojects/%s/%s\n' "${name}" "$(basename -- "${f}")" "${name}" "$(basename -- "${f}")"
  done
  if [[ -f "${base}/CLAUDE.template.md" ]]; then
    printf 'projects/%s/CLAUDE.template.md\tprojects/%s/CLAUDE.template.md\n' "${name}" "${name}"
  fi
  skill_map "${root}" "projects/${name}/"
}
