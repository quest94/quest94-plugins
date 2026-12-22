#!/usr/bin/env bash
# Claude Code status line entry point.
# Format: "⎇ <branch> | <model> | ctx <used> | ↑<in> ↓<out> ⚡<cache>"
# (branch part omitted outside git repos; token part omitted when unavailable)
set -u

LIB_DIR="$(cd "$(dirname "$0")" && pwd)/lib"
# shellcheck source=lib/parse.sh
source "$LIB_DIR/parse.sh"
# shellcheck source=lib/branch.sh
source "$LIB_DIR/branch.sh"
# shellcheck source=lib/usage.sh
source "$LIB_DIR/usage.sh"
# shellcheck source=lib/render.sh
source "$LIB_DIR/render.sh"

INPUT="$(cat)"
parse_input "$INPUT"

branch=$(resolve_branch "${dir:-}")

token_segment=""
ctx_segment=""
usage_line=$(calc_usage "${transcript:-}" || true)
if [ -n "$usage_line" ]; then
    read -r sum_in sum_out sum_cache ctx_used <<<"$usage_line"
    if [ -n "${sum_in:-}" ]; then
        token_segment=" | ↑$(fmt_num "$sum_in") ↓$(fmt_num "$sum_out") ⚡$(fmt_num "$sum_cache")"
    fi
    if [ -n "${ctx_used:-}" ] && [ "$ctx_used" -gt 0 ]; then
        ctx_segment=" | ctx $(fmt_num "$ctx_used")"
    fi
fi

render "$branch" "${model:-}" "$ctx_segment" "$token_segment"
