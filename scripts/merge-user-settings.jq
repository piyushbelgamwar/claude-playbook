# Merge team settings ($team) into existing settings ($user); see merge-lib.jq.
# Usage:
#   jq -n -L scripts --slurpfile user user.json --slurpfile team team.json -f scripts/merge-user-settings.jq
# $user and $team are arrays from --slurpfile; we take the first object.
include "merge-lib";

merge_settings(($user[0] // {}); ($team[0] // {}))
