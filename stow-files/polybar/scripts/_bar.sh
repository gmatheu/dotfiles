#!/bin/bash
# Colour helper shared by polybar and waybar. Set BAR_BACKEND=waybar for waybar.
colour() {
    if [[ "${BAR_BACKEND:-}" == waybar ]]; then
        printf '<span foreground="%s">%s</span>' "$1" "$2"
    else
        printf '%%{F%s}%s%%{F-}' "$1" "$2"
    fi
}

bar_emit() {
    if [[ "${BAR_BACKEND:-}" == waybar ]]; then
        # one line: waybar parses custom-module output line by line
        jq -Rnc --arg t "$1" '{text: $t}'
    else
        echo "$1"
    fi
}
