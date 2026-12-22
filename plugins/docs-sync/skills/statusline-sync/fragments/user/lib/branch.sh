#!/usr/bin/env bash
# Resolve the current git branch for a directory.
# Prints the branch name, or empty string when not in a git work tree.
# Skips optional locks (stays out of LFS contention).
resolve_branch() {
    local dir="$1"
    [ -z "$dir" ] && { echo ""; return 0; }
    git -C "$dir" --no-optional-locks branch --show-current 2>/dev/null || echo ""
}
