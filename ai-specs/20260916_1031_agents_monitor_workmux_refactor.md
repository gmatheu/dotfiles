# Agents Monitor: workmux refactor

**Date:** 20260916_1031
**Feature:** Refactor polybar agents-monitor.sh to use `workmux status --json --all` instead of parsing OpenCode log files

## Request

Refactor `stow-files/polybar/scripts/agents-monitor.sh` to use `workmux status --json --all` for retrieving agent status, enabling support for multiple agent types (Claude, Omp, Pi, etc.) beyond just OpenCode.

### Clarifications

None — single-pass implementation.

## Implementation

Replaced the `find_opencode_clients` function (which parsed `~/.local/share/opencode/opencode-notifier.log` using shell field splitting on `|` and `:`) with a new `find_agents` function that:

1. Runs `workmux status --json --all` once
2. Pipes the JSON to a single `jq` query that:
   - Extracts `updated_ts`, `status`, `agent_kind`, `title` per agent
   - Computes age (`now - updated_ts`)
   - Filters out agents idle > 6 hours
   - Sorts by most recent `updated_ts` descending
   - Maps age to block-ramp icons (▁▂▃▄▅▆▇█) — same thresholds as before
   - Maps `status` to polybar `%{F...}` foreground colors
   - Outputs `ts|%{F#color}icon%{F-}` lines
3. Concatenates glyphs and prints

Status → color mapping:
- `working` → `#3388ff` (blue, was `client_connected`)
- `done` → `#55aa55` (green, was `complete`)
- `error` → `#ff5555` (red, same)
- Anything else → `#aaaaaa` (grey)

Removed:
- Log file parsing (`opencode-notifier.log`)
- Per-project event aggregation (now per-agent)
- `show_numbers` toggle branches (both were identical)
- `user_message` / `session_started` / `question` event types (not available in workmux)

## Design Decisions

- Used `jq` for JSON parsing instead of `python`/`node` — already a dependency in the dotfiles environment and avoids startup cost.
- Kept the 10-second polling interval unchanged.
- Kept the USR1/USR2 trap structure and `sleep_pid` management unchanged.
- Renamed `find_opencode_clients` → `find_agents` to reflect scope.
- Renamed color variables from event-based (`connected_foreground`, `session_started_foreground`, `user_message_foreground`) to status-based (`working_foreground`, `completed_foreground`).

## Testing

Run the script directly and observe polybar output:

```bash
bash stow-files/polybar/scripts/agents-monitor.sh
```

Expected: one `%{F...}glyph%{F-}` segment per active agent (< 6h idle), sorted most-recent-first. Colors reflect `working`/`done`/`error` status.
