# Merge team settings ($team) into existing user settings ($user).
# User scalar keys win. Permission arrays are unioned and deduped (user
# values first). Hook matcher groups are merged by matcher; handlers with
# the same type+command are not duplicated.
#
# This file is a jq module (definitions only); include it with
#   include "merge-lib";   and run jq with  -L <scripts dir>

def unique_cat(a; b):
  reduce ((b // [])[]) as $x (a // []; if index($x) then . else . + [$x] end);

def hook_key:
  ((.type // "command") + "|" + (.command // ""));

def merge_handlers(u; t):
  reduce ((t // [])[]) as $h (u // [];
    if any(.[]; hook_key == ($h | hook_key)) then . else . + [$h] end);

def matcher_key:
  .matcher // "";

def merge_event(u; t):
  reduce ((t // [])[]) as $g (u // [];
    . as $acc
    | ([range(0; $acc | length)] | map(select($acc[.].matcher // "" == ($g | matcher_key))) | .[0]) as $i
    | if $i == null then
        $acc + [$g]
      else
        $acc
        | .[$i].hooks = merge_handlers($acc[$i].hooks; $g.hooks)
      end);

def merge_hooks(u; t):
  (u // {}) as $u
  | (t // {}) as $t
  | reduce ((($u | keys) + ($t | keys)) | unique)[] as $k ({};
      .[$k] = merge_event($u[$k]; $t[$k]));

def merge_permissions(u; t):
  (u // {}) as $u
  | (t // {}) as $t
  | ($t + $u)
  | .allow = unique_cat($u.allow; $t.allow)
  | .deny = unique_cat($u.deny; $t.deny)
  | if ($u | has("ask")) or ($t | has("ask")) then
      .ask = unique_cat($u.ask; $t.ask)
    else
      .
    end;

def merge_settings($u; $t):
  ($t + $u)
  | .permissions = merge_permissions($u.permissions; $t.permissions)
  | .hooks = merge_hooks($u.hooks; $t.hooks);
