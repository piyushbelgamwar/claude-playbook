# Used by install.sh and install.ps1 (the same program for both, so the logic
# is identical on every platform).
#
# Inputs (all via jq arguments):
#   --slurpfile user    the developer's current ~/.claude/settings.json
#   --slurpfile team    this repo's settings.json
#   --slurpfile marker  ~/.claude/.claude-standards-install.json (or {})
#   --arg repo          absolute path of this clone (forward slashes)
#   --arg mode          "install" or "uninstall"
#   --arg enable        "true"/"false": add the auto-pull SessionStart hook
#   --arg cmd           auto-pull hook command
#   --arg shell         "" or "powershell" (hook "shell" field)
# Output: { settings: <new settings.json>, added: { allow, deny, ask: [...], keys: {...} } }
#
# Every run first removes what an earlier run added (hooks that point into the
# clone, and the allow/deny rules recorded in the marker), then merges the
# current team settings. So renamed hooks and dropped rules disappear, and
# rules the user already had before are never recorded, so never removed.
include "merge-lib";

def contains_any($needles):
  . as $c | any($needles[]; . as $n | ($n != "") and ($c | contains($n)));

def strip_hooks($repos):
  def keep: ((.command // "") as $c
    | (($c | contains_any($repos)) or ($c | test("hooks[/\\\\]auto-pull\\.(sh|ps1)"))) | not);
  if has("hooks") and (.hooks | type) == "object" then
    .hooks |= (
      with_entries(.value |= map(.hooks = ((.hooks // []) | map(select(keep))) | select((.hooks | length) > 0)))
      | with_entries(select((.value | length) > 0)))
    | if (.hooks | length) == 0 then del(.hooks) else . end
  else . end;

def strip_rules($prev):
  if has("permissions") and (.permissions | type) == "object" then
    .permissions |= (
      (if has("allow") then .allow -= ($prev.allow // []) else . end)
      | (if has("deny") then .deny -= ($prev.deny // []) else . end)
      | (if has("ask") then .ask -= ($prev.ask // []) else . end))
  else . end;

# Top-level keys (for example "model") the team added when the user had none:
# removed again only while they still hold exactly the value we added.
def strip_keys($prev):
  reduce (($prev.keys // {}) | to_entries[]) as $e (.;
    if has($e.key) and .[$e.key] == $e.value then del(.[$e.key]) else . end);

def drop_empty_permissions:
  if has("permissions") and (.permissions | type) == "object" then
    .permissions |= (
      (if (.allow? | type) == "array" and (.allow | length) == 0 then del(.allow) else . end)
      | (if (.deny? | type) == "array" and (.deny | length) == 0 then del(.deny) else . end)
      | (if (.ask? | type) == "array" and (.ask | length) == 0 then del(.ask) else . end))
    | if (.permissions | length) == 0 then del(.permissions) else . end
  else . end;

def rewrite_team($hooks_dir):
  if has("hooks") then
    .hooks |= walk(
      if type == "object" and has("command") and (.command | type) == "string"
      then .command |= gsub("\\${CLAUDE_PROJECT_DIR}/\\.claude/hooks"; $hooks_dir)
      else . end)
  else . end;

def autopull($enable; $cmd; $shell):
  .hooks = (.hooks // {})
  | .hooks.SessionStart = (.hooks.SessionStart // [])
  | if $enable then
      .hooks.SessionStart += [{
        hooks: [ ({ type: "command", command: $cmd, async: true, timeout: 15 }
                  + (if $shell != "" then { shell: $shell } else {} end)) ]
      }]
    else . end
  | if (.hooks.SessionStart | length) == 0 then del(.hooks.SessionStart) else . end
  | if (.hooks | length) == 0 then del(.hooks) else . end
  | if has("hooks") then .hooks |= (to_entries | sort_by(.key) | from_entries) else . end;

($user[0] // {}) as $u0
| ($marker[0] // {}) as $mk
| ($mk.added // {}) as $prev
| ([$repo, ($mk.repo // "")] | map(select(. != "")) | unique) as $repos
| ($u0 | strip_hooks($repos) | strip_rules($prev) | strip_keys($prev)) as $u1
| if $mode == "uninstall" then
    { settings: ($u1 | drop_empty_permissions), added: { allow: [], deny: [], ask: [], keys: {} } }
  else
    ($team[0] | rewrite_team($repo + "/hooks")) as $t
    | merge_settings($u1; $t) as $m
    | { settings: ($m | autopull(($enable == "true"); $cmd; $shell)),
        added: {
          allow: (($m.permissions.allow // []) - ($u1.permissions.allow // [])),
          deny: (($m.permissions.deny // []) - ($u1.permissions.deny // [])),
          ask: (($m.permissions.ask // []) - ($u1.permissions.ask // [])),
          keys: ($m | to_entries
                  | map(. as $e | select($e.key != "hooks" and $e.key != "permissions" and (($u1 | has($e.key)) | not)))
                  | from_entries)
        } }
  end
