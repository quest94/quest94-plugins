#!/usr/bin/env bash
# Compose the final status line.
# Args: branch model ctx_segment token_segment
#   branch        git branch name (empty when not in a repo)
#   model         display name from the JSON payload (empty when unknown)
#   ctx_segment   pre-rendered " | ctx <x.xk>" fragment, may be empty
#   token_segment pre-rendered " | ↑<in> ↓<out> ⚡<cache>" fragment, may be empty
render() {
    local branch="$1" model="$2" ctx_segment="$3" token_segment="$4"

    local prefix=""
    if [ -n "$branch" ]; then
        prefix=$'\xe2\x8e\x87 '"$branch"
        [ -n "$model" ] && prefix="$prefix | $model"
    elif [ -n "$model" ]; then
        prefix="$model"
    fi

    local suffix="$ctx_segment$token_segment"
    if [ -n "$prefix" ]; then
        printf '%s%s\n' "$prefix" "$suffix"
    else
        printf '%s\n' "$suffix" | sed 's/^ | //'
    fi
}
