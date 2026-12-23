#!/bin/bash

. "$(dirname "$(readlink -f "$0")")/_bar.sh"

ramp_load_0="▁"
ramp_load_1="▂"
ramp_load_2="▃"
ramp_load_3="▄"
ramp_load_4="▅"
ramp_load_5="▆"
ramp_load_6="▇"
ramp_load_7="█"

working_foreground="#3388ff"
completed_foreground="#55aa55"
error_foreground="#ff5555"
idle_foreground="#aaaaaa"

show_numbers='false'
function toggle() {
	if [[ $show_numbers = 'true' ]]; then
		show_numbers='false'
	else
		show_numbers='true'
	fi
	if [ "$sleep_pid" -ne 0 ]; then
		kill $sleep_pid >/dev/null 2>&1
	fi
}

find_agents() {
	local json
	json=$(workmux status --json --all 2>/dev/null) || return

	local now_epoch
	now_epoch=$(date +%s)

	local message
	message=$(echo "$json" | jq -r --argjson now "$now_epoch" '
		[.agents[] | {
			ts: .updated_ts,
			status: .status,
			kind: .agent_kind,
			title: .title,
			diff: ($now - .updated_ts)
		}]
		| map(select(.diff < 21600))
		| sort_by(-.ts)
		| .[]
		| .diff as $d
		| (if   $d <  60 then "▁"
		   elif $d < 120 then "▂"
		   elif $d < 180 then "▃"
		   elif $d < 300 then "▄"
		   elif $d < 480 then "▅"
		   elif $d < 780 then "▆"
		   elif $d < 1500 then "▇"
		   else "█" end) as $icon
		| (if   .status == "working" then "'"$working_foreground"'"
		   elif .status == "done"    then "'"$completed_foreground"'"
		   elif .status == "error"   then "'"$error_foreground"'"
		   else "'"$idle_foreground"'" end) as $color
			| "\(.ts)|\($color)|\($icon)"
	')

	if [[ -n "$message" ]]; then
		local result=""
		while IFS='|' read -r _ts color glyph; do
			result+="$(colour "$color" "$glyph")"
		done <<<"$message"
		bar_emit "$result"
	fi
}

trap "toggle" USR1
trap "show_notification" USR2

sleep_pid=0
while true; do
	find_agents
	sleep 10 &
	sleep_pid=$!
	wait
done
