#!/bin/sh
# The speed check. Counts the CPU instructions Sera takes to write and to read one batch of
# records in each format, and compares them with the counts in perf/baseline-<machine>.txt.
# Fails when a count is more than PERF_LIMIT percent (3 by default) above its baseline.
#
#   sh .github/perf_check.sh            compare with the baseline
#   sh .github/perf_check.sh --update   write this machine's counts as the new baseline
#
# Instructions, not seconds: the count is the same on every run, so a small change shows. It is
# not the time, though. Code can take fewer instructions and still be slower, so check a speed-up
# with `blood bench bench` too. Needs `blood`, valgrind, awk and Linux.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
baseline="$root/perf/baseline-$(uname -m).txt"
limit=${PERF_LIMIT:-3}
rounds=20
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

command -v valgrind >/dev/null || { echo "perf_check: valgrind isn't installed" >&2; exit 2; }
cd "$root"
blood build sera_perf.main --release -o "$work/sera-perf" >"$work/build.log" 2>&1 || { cat "$work/build.log" >&2; exit 2; }

# The instructions of one run of the program.
count() {
    if ! valgrind --tool=callgrind --callgrind-out-file=/dev/null "$work/sera-perf" "$1" "$rounds" >"$work/run.log" 2>&1; then
        echo "perf_check: \`sera-perf $1\` failed" >&2
        cat "$work/run.log" >&2
        exit 2
    fi
    awk '$2 == "Collected" { print $4 }' "$work/run.log"
}

start=$(count start)
: >"$work/now.txt"
for format in msgpack cbor json toml yaml; do
    for way in write read; do
        total=$(count "$format-$way")
        echo "$format-$way $(( (total - start) / rounds ))" >>"$work/now.txt"
    done
done

made_with() {
    echo "# Instructions for one batch (200 orders and 60 entries, see perf/main.blood)."
    echo "# Written by \`sh .github/perf_check.sh --update\`. Update it when a change is meant to"
    echo "# alter speed, and after moving to a new Blood, Clang or valgrind."
    echo "# $(blood --version | head -n 1)"
    echo "# $(clang --version | head -n 1)"
    echo "# $(valgrind --version)"
}

if [ "${1:-}" = "--update" ]; then
    { made_with; cat "$work/now.txt"; } >"$baseline"
    echo "perf_check: wrote $baseline"
    cat "$work/now.txt"
    exit 0
fi

if [ ! -f "$baseline" ]; then
    echo "perf_check: there's no baseline for $(uname -m) yet, so there's nothing to compare. The counts:"
    cat "$work/now.txt"
    exit 0
fi

awk -v limit="$limit" '
    FNR == NR { if ($0 !~ /^#/ && NF == 2) base[$1] = $2; next }
    {
        if (!($1 in base)) { printf "%-14s %12s %12d   new\n", $1, "", $2; missing = 1; next }
        change = ($2 - base[$1]) * 100 / base[$1]
        mark = ""
        if (change > limit) { mark = "  SLOWER"; slower = 1 }
        else if (change < -limit) { mark = "  faster"; faster = 1 }
        printf "%-14s %12d %12d %+7.1f%%%s\n", $1, base[$1], $2, change, mark
        seen[$1] = 1
    }
    END {
        for (name in base) if (!(name in seen)) { printf "%-14s %12d %12s   gone\n", name, base[name], ""; missing = 1 }
        if (slower) { print "\nperf_check: slower by more than " limit "% (see above)."; exit 1 }
        if (missing) { print "\nperf_check: the baseline and the program list different things. Run with --update."; exit 1 }
        if (faster) print "\nperf_check: faster by more than " limit "%. Run with --update to keep the gain."
    }
' "$baseline" "$work/now.txt" >"$work/table.txt" && status=0 || status=$?

printf '%-14s %12s %12s %8s\n' "" "baseline" "now" "change"
cat "$work/table.txt"
if [ "$status" -ne 0 ]; then
    echo
    echo "The baseline was made with:"
    grep -E '^# (blood|.*clang|valgrind)' "$baseline" | sed 's/^# /  /'
    echo "This machine has:"
    made_with | tail -n 3 | sed 's/^# /  /'
    echo "If the change is meant, or the tools differ, run \`sh .github/perf_check.sh --update\` and commit the file."
fi
exit "$status"
