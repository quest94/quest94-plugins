#!/usr/bin/env bash
# Parse the stdin JSON handed to the status line into three globals:
#   model, dir, transcript
# Prefer jq; fall back to sed so it also works in a Git Bash install without jq.
parse_input() {
    local input="$1"

    if command -v jq >/dev/null 2>&1; then
        model=$(printf '%s' "$input" | jq -r '.model.display_name // empty' 2>/dev/null)
        dir=$(printf '%s' "$input" | jq -r '.workspace.current_dir // .cwd // empty' 2>/dev/null)
        transcript=$(printf '%s' "$input" | jq -r '.transcript_path // empty' 2>/dev/null)
        return 0
    fi

    local flat
    flat=$(printf '%s' "$input" | tr -d '\n\r')
    model=$(printf '%s' "$flat" | sed -n 's/.*"display_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
    dir=$(printf '%s' "$flat" \
        | sed -n 's/.*"current_dir"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' \
        | sed 's/\\\\/\\/g')
    transcript=$(printf '%s' "$flat" \
        | sed -n 's/.*"transcript_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' \
        | sed 's/\\\\/\//g')
}
