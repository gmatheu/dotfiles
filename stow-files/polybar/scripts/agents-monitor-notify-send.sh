#!/bin/bash

working_icon='🔵'
done_icon='🟢'
error_icon='🔴'
idle_icon='⚪'

json=$(workmux status --json --all 2>/dev/null) || exit 0

now_epoch=$(date +%s)

message=$(echo "$json" | jq -r --argjson now "$now_epoch" '
  [.agents[] | {
    ts: .updated_ts,
    status: .status,
    kind: .agent_kind,
    title: .title,
    project: .project,
    diff: ($now - .updated_ts)
  }]
  | map(select(.diff < 21600))
  | sort_by(-.ts)
  | .[]
  | .diff as $d
  | (if   $d <  60 then "\($d)s ago"
     elif $d < 3600 then "\($d / 60 | floor)m ago"
     elif $d < 86400 then "\($d / 3600 | floor)h ago"
     else "\($d / 86400 | floor)d ago" end) as $ago
  | "\(.status)|\(.kind): \(.project) (\($ago))"
')

declare -a lines
while IFS='|' read -r status text; do
  [[ -z "$text" ]] && continue
  icon="$idle_icon"
  case "$status" in
  working) icon="$working_icon" ;;
  done)    icon="$done_icon" ;;
  error)   icon="$error_icon" ;;
  esac
  lines+=("$icon $text")
done <<<"$message"

if ((${#lines[@]} > 0)); then
  joined=$(printf '%s\\n' "${lines[@]}")
  notify-send --app-name=agents-monitor 'Agents' "$joined"
fi
