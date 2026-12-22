#!/usr/bin/env bash
# Number formatter: "x.xk" when >=1000, else bare integer.
fmt_num() {
    local n=$1
    if [ "$n" -ge 1000 ]; then
        awk -v v="$n" 'BEGIN { printf "%.1fk", v/1000 }'
    else
        printf '%d' "$n"
    fi
}

# Scan a Claude Code transcript and emit one line with four whitespace-
# separated integers:  sum_in sum_out sum_cache ctx_used
#   sum_in    = input_tokens + cache_creation_input_tokens of every main-
#               thread assistant message after the last user message,
#               INCLUDING subagent (isSidechain) messages
#   sum_out   = output_tokens of the same window
#   sum_cache = cache_read_input_tokens of the same window
#   ctx_used = input + cache_creation + cache_read of the LAST assistant
#               message (i.e. current prompt size)
# Returns non-zero (and prints nothing) when there is no main-thread user
# message in the transcript.
#
# One API response is written to the transcript as several records (one per
# content block: thinking / tool_use / text), all sharing the same usage
# object and the same requestRef. Deduplicate on requestRef (falling back to
# the message id, then the line number) so each request is counted once.
calc_usage() {
    local transcript="$1"
    [ -f "$transcript" ] || return 1

    awk '
        function num(s,   t) { gsub(/[^0-9]/, "", s); return (s == "" ? 0 : s+0) }
        function extract(s, key,   v) {
            # Pull "key":<number> out of a line; return "" when absent or
            # malformed (e.g. half-written lines while the transcript is
            # appended to). Caller must treat "" as 0 -- summing a
            # half-written record would inject garbage (or saturate at
            # INT64_MAX after awk prints an over-long integer).
            # Check the key name exists first: on a half-written line the
            # key may be missing entirely, and sub() would then leave the
            # whole line in v, letting num() splice every digit it finds.
            if (index(s, "\"" key "\":") == 0) return ""
            v = s; sub(".*\"" key "\":", "", v); sub(/,.*/, "", v)
            return v
        }
        /"type":"user"/ && !/"isSidechain":true/ && !/"type":"attachment"/ {
            last_user = NR; a = 0; o = 0; c = 0
        }
        NR > last_user && /"usage":/ {
            ref = $0; sub(/.*"requestRef":"/, "", ref); sub(/".*/, "", ref)
            if (ref == $0) { ref = $0; sub(/.*"id":"/, "", ref); sub(/".*/, "", ref) }
            if (ref == $0) ref = "line-" NR
            if (seen[ref]++) next

            inp  = extract($0, "input_tokens")
            cc   = extract($0, "cache_creation_input_tokens")
            cr   = extract($0, "cache_read_input_tokens")
            out  = extract($0, "output_tokens")

            # A record that is missing even one token field is incomplete
            # (half-written line); skip it rather than summing partial data.
            if (inp == "" || cc == "" || cr == "" || out == "") next

            a += num(inp) + num(cc)
            c += num(cr)
            o += num(out)
            ctx = num(inp) + num(cc) + num(cr)
        }
        END {
            if (last_user > 0) printf "%d %d %d %d\n", a, o, c, (ctx+0)
        }
    ' "$transcript"
}
