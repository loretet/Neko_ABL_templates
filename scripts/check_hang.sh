#!/usr/bin/env bash
# Check that a running Neko simulation is not hanging, by looking at how long
# ago its log file was last written. It only reads the log: it never touches
# the simulation, unless --cancel is given.
#
# By hand (one check, e.g. from the login node):
#   check_hang.sh path/to/log.run_mycase
#
# In a run script (repeat until killed), started in the background before srun:
#   check_hang.sh --watch path/to/log.run_mycase &
#
# Options:
#   --watch          keep checking. Prints only when something changes
#   --max-age MIN    minutes without new output that count as a hang (default 15)
#   --interval SEC   seconds between two checks with --watch (default 60)
#   --cancel         with --watch, inside a job: scancel the job if it hangs
#
# Exit code (single check): 0 ok or finished, 1 hanging, 2 no log / wrong usage,
#                           3 NaN in the log
#
# --max-age must be longer than the longest silent phase of a healthy run
# (start-up, big field or checkpoint outputs).

usage() { sed -n '2,/^$/s/^# \{0,1\}//p' "$0"; exit 2; }

WATCH=0
CANCEL=0
MAX_AGE_MIN=15
INTERVAL_S=60
LOG=""

while [ $# -gt 0 ]; do
    case "$1" in
        --watch)    WATCH=1 ;;
        --cancel)   CANCEL=1 ;;
        --max-age)  MAX_AGE_MIN="$2"; shift ;;
        --interval) INTERVAL_S="$2"; shift ;;
        -*)         usage ;;
        *)          LOG="$1" ;;
    esac
    shift
done

[ -n "$LOG" ] || usage
for n in "$MAX_AGE_MIN" "$INTERVAL_S"; do
    case "$n" in
        ''|*[!0-9]*|0) echo "Error: --max-age and --interval must be positive integers"; exit 2 ;;
    esac
done

# Sets STATE (ok, finished, hanging, nan, nolog) and INFO (text to print)
check_log() {
    local last_lines step age_s
    if [ ! -f "$LOG" ]; then
        STATE="nolog"; INFO="log file not found: $LOG"
        return
    fi
    age_s=$(( $(date +%s) - $(stat -c %Y "$LOG") ))
    last_lines=$(tail -n 500 "$LOG")
    step=$(echo "$last_lines" | grep "Step = " | tail -n 1 | xargs)
    INFO="last write ${age_s} s ago | ${step:-no time step in the last 500 lines}"

    if echo "$last_lines" | grep -q "Normal end"; then
        STATE="finished"
    elif echo "$last_lines" | grep -qiw "nan"; then
        STATE="nan"
    elif [ "$age_s" -gt $(( MAX_AGE_MIN * 60 )) ]; then
        STATE="hanging"
    else
        STATE="ok"
    fi
}

report() { echo "[check_hang $(date '+%F %T')] ${STATE^^}: $INFO"; }

# Single check
if [ "$WATCH" -eq 0 ]; then
    check_log
    report
    case "$STATE" in
        ok|finished) exit 0 ;;
        hanging)     exit 1 ;;
        nan)         exit 3 ;;
        *)           exit 2 ;;
    esac
fi

# Continuous check: sleep first, so that srun has time to create the log
# When killed, stop the sleep too (otherwise it stays alive until it ends)
trap 'kill "$SLEEP_PID" 2>/dev/null; exit 0' TERM INT
OLD_STATE="ok"
while true; do
    sleep "$INTERVAL_S" &
    SLEEP_PID=$!
    wait "$SLEEP_PID"
    check_log
    [ "$STATE" != "$OLD_STATE" ] && report
    OLD_STATE="$STATE"
    [ "$STATE" = "finished" ] && exit 0
    if [ "$STATE" = "hanging" ] && [ "$CANCEL" -eq 1 ] && [ -n "$SLURM_JOB_ID" ]; then
        echo "[check_hang] cancelling job $SLURM_JOB_ID"
        scancel "$SLURM_JOB_ID"
        exit 1
    fi
done
