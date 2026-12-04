#!/usr/bin/env python3
"""Validate the skills shipped by claude-standards.

Usage: python3 -I scripts/validate-skills.py [standards-root]

Checks every skills/<name>/ and projects/<project>/skills/<name>/ folder:
  - SKILL.md exists and starts with a frontmatter block (--- ... ---)
  - name: present, equal to the folder name, lowercase letters/digits/hyphens,
    at most 64 characters, and without the reserved words "anthropic"/"claude"
  - description: present, on one line, at most 1024 characters, no < or >
  - SKILL.md has at most 500 lines
  - every relative link in SKILL.md points to a file inside the skill folder,
    with forward slashes
  - every file under references/ is linked directly from SKILL.md
  - a reference file over 100 lines has a "Contents" line near its top
  - no two skills share a name, and no skill shares a name with a command
Exit status 0 when everything passes, 1 otherwise.
"""
import pathlib
import re
import sys

NAME_RE = re.compile(r"^[a-z0-9][a-z0-9-]{0,63}$")
LINK_RE = re.compile(r"\]\(([^)\s]+)\)")
MAX_SKILL_LINES = 500
MAX_DESCRIPTION = 1024
LONG_REFERENCE = 100


def frontmatter(lines):
    """Return (dict of key -> raw value, list of multi-line keys) or None."""
    if not lines or lines[0].strip() != "---":
        return None
    fields, multiline, current = {}, [], None
    for line in lines[1:40]:
        if line.strip() == "---":
            return fields, multiline
        match = re.match(r"^([A-Za-z_][A-Za-z0-9_-]*):\s*(.*)$", line)
        if match:
            current = match.group(1)
            fields[current] = match.group(2).strip()
        elif current and line.startswith((" ", "\t")) and line.strip():
            if current not in multiline:
                multiline.append(current)
    return None


def check_skill(skill_dir, errors):
    label = skill_dir.as_posix()
    skill_md = skill_dir / "SKILL.md"
    if not skill_md.is_file():
        errors.append(f"{label}: SKILL.md is missing")
        return None
    text = skill_md.read_text(encoding="utf-8")
    lines = text.splitlines()
    parsed = frontmatter(lines)
    if parsed is None:
        errors.append(f"{label}/SKILL.md: no frontmatter block (--- ... ---) at the top")
        return None
    fields, multiline = parsed

    name = fields.get("name", "")
    if not name:
        errors.append(f"{label}/SKILL.md: name is missing")
    else:
        if name != skill_dir.name:
            errors.append(f"{label}/SKILL.md: name '{name}' does not match the folder name '{skill_dir.name}'")
        if not NAME_RE.match(name):
            errors.append(f"{label}/SKILL.md: name '{name}' must be lowercase letters, digits and hyphens, at most 64 characters")
        if "anthropic" in name or "claude" in name:
            errors.append(f"{label}/SKILL.md: name '{name}' uses a reserved word (anthropic, claude)")

    description = fields.get("description", "")
    if "description" in multiline:
        errors.append(f"{label}/SKILL.md: keep description on one line")
    if not description:
        errors.append(f"{label}/SKILL.md: description is missing")
    else:
        if len(description) > MAX_DESCRIPTION:
            errors.append(f"{label}/SKILL.md: description is {len(description)} characters (max {MAX_DESCRIPTION})")
        if "<" in description or ">" in description:
            errors.append(f"{label}/SKILL.md: description must not contain < or >")

    if len(lines) > MAX_SKILL_LINES:
        errors.append(f"{label}/SKILL.md: {len(lines)} lines (max {MAX_SKILL_LINES}); move detail to references/")

    linked = set()
    for target in LINK_RE.findall(text):
        if re.match(r"^[a-z]+:", target) or target.startswith("#"):
            continue
        path_part = target.split("#", 1)[0]
        if "\\" in path_part:
            errors.append(f"{label}/SKILL.md: link '{target}' uses a backslash; use forward slashes")
            continue
        resolved = (skill_dir / path_part).resolve()
        try:
            resolved.relative_to(skill_dir.resolve())
        except ValueError:
            errors.append(f"{label}/SKILL.md: link '{target}' points outside the skill folder")
            continue
        if not resolved.is_file():
            errors.append(f"{label}/SKILL.md: link '{target}' points to a missing file")
            continue
        linked.add(resolved)

    refs = skill_dir / "references"
    if refs.is_dir():
        for ref in sorted(refs.rglob("*")):
            if not ref.is_file() or ref.name.startswith("."):
                continue
            rel = ref.relative_to(skill_dir).as_posix()
            if ref.resolve() not in linked:
                errors.append(f"{label}: {rel} is not linked from SKILL.md (link every reference directly)")
            ref_lines = ref.read_text(encoding="utf-8").splitlines()
            if len(ref_lines) > LONG_REFERENCE and not any(
                    line.lower().startswith("contents") for line in ref_lines[:10]):
                errors.append(f"{label}: {rel} has {len(ref_lines)} lines; add a 'Contents:' line near the top")
    return name or None


def main():
    root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
    errors = []
    skill_dirs = sorted(p for p in (root / "skills").glob("*") if p.is_dir())
    skill_dirs += sorted(p for p in (root / "projects").glob("*/skills/*") if p.is_dir())
    commands = {p.stem for p in (root / "commands").glob("*.md")}
    seen = {}
    for skill_dir in skill_dirs:
        name = check_skill(skill_dir, errors)
        if not name:
            continue
        if name in seen:
            errors.append(f"{skill_dir.as_posix()}: skill name '{name}' is also used by {seen[name]}")
        seen.setdefault(name, skill_dir.as_posix())
        if name in commands:
            errors.append(f"{skill_dir.as_posix()}: skill name '{name}' clashes with commands/{name}.md")
    for message in errors:
        print(f"validate-skills: {message}", file=sys.stderr)
    if errors:
        return 1
    print(f"validate-skills: {len(skill_dirs)} skill(s) OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
