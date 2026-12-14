#!/usr/bin/env bash
# Read-only, bounded resource sampling for an already running Malcolm stack.
set -euo pipefail
samples=${1:-5}
interval=${2:-5}
if [[ ! $samples =~ ^([1-9]|[1-9][0-9]|100)$ || ! $interval =~ ^([1-9]|[1-9][0-9]|[1-2][0-9][0-9]|300)$ || $# -gt 2 ]]; then
    echo 'Usage: profile-resources.sh [samples:1-100] [interval_seconds:1-300]' >&2
    exit 2
fi
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
if [[ ! -r /proc/meminfo || ! -r /proc/vmstat ]]; then
    echo 'This profiler requires a Linux host.' >&2
    exit 1
fi
for ((i=1; i<=samples; i++)); do
    ids=$(docker compose --profile malcolm ps --status running -q)
    if [[ -z $ids ]]; then
        echo 'No running Malcolm project containers; start the existing deployment first.' >&2
        exit 1
    fi
    mapfile -t containers <<< "$ids"
    printf '\n=== sample %d/%d %s ===\n' "$i" "$samples" "$(date -u +%FT%TZ)"
    grep -E '^(MemTotal|MemAvailable|SwapTotal|SwapFree):' /proc/meminfo
    grep -E '^(pswpin|pswpout|pgmajfault) ' /proc/vmstat
    docker stats --no-stream --format '{{json .}}' "${containers[@]}"
    if ((i < samples)); then sleep "$interval"; fi
done
