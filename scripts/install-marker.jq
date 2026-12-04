# Builds ~/.claude/.claude-standards-install.json (shared by install.sh and install.ps1).
# --rawfile repo, --arg mode ("symlink"|"copy"), --arg autopull ("true"/"false"),
# --slurpfile added (the .added object from install-settings.jq),
# --rawfile links, --rawfile copies (one relative path per line).
{
  repo: ($repo | rtrimstr("\n")),
  mode: $mode,
  autopull: ($autopull == "true"),
  added: ($added[0] // { allow: [], deny: [], ask: [], keys: {} }),
  links: ($links | split("\n") | map(select(length > 0))),
  copies: ($copies | split("\n") | map(select(length > 0)))
}
