#!/usr/bin/env bash
# Feeds the center bar: prints one JSON object every 2 s.
#   cpuSum   %percentage-sum% (sum over cores, like polybar internal/cpu)
#   cpuLoad  average load 0-100 (drives the ▰▱ bar-load)
#   memMB    %mb_used%          fsPct  / used %        (every 26 s)
#   bat*     BAT0 capacity / status
#   wifi*    wlp0s20f3: connected, essid, signal, up/down speed
IFACE=wlp0s20f3
BAT=/sys/class/power_supply/BAT0

declare -a prev_total prev_idle
read_cpu() {
    local i=0 line
    cpu_sum=0; cpu_all=0
    while read -r name user nice sys idle iow irq sirq steal _; do
        [[ $name == cpu* ]] || break
        local total=$((user + nice + sys + idle + iow + irq + sirq + steal)) idl=$((idle + iow))
        local dt=$((total - ${prev_total[$i]:-0})) di=$((idl - ${prev_idle[$i]:-0}))
        local pct=0
        [ "$dt" -gt 0 ] && pct=$(( (100 * (dt - di)) / dt ))
        prev_total[$i]=$total; prev_idle[$i]=$idl
        if [ "$name" = "cpu" ]; then cpu_all=$pct; else cpu_sum=$((cpu_sum + pct)); fi
        i=$((i + 1))
    done < /proc/stat
}

fmt_speed() {  # bytes/s -> polybar-like "12 KB/s" / "1.4 MB/s"
    local b=$1
    if [ "$b" -ge 1048576 ]; then awk -v b="$b" 'BEGIN{printf "%.1f MB/s", b/1048576}'
    else printf '%d KB/s' $((b / 1024)); fi
}

rx_prev=$(cat /sys/class/net/$IFACE/statistics/rx_bytes 2>/dev/null || echo 0)
tx_prev=$(cat /sys/class/net/$IFACE/statistics/tx_bytes 2>/dev/null || echo 0)
tick=0; fs=0; ssid=""; signal=0; connected=false
read_cpu
while sleep 2; do
    read_cpu
    mem=$(awk '/^MemTotal/{t=$2} /^MemAvailable/{a=$2} END{printf "%d", (t-a)/1024}' /proc/meminfo)

    if [ $((tick % 13)) -eq 0 ]; then fs=$(df --output=pcent / | tail -1 | tr -dc 0-9); fi

    if [ $((tick % 3)) -eq 0 ]; then
        line=$(nmcli -t -f ACTIVE,SSID,SIGNAL dev wifi 2>/dev/null | grep '^yes:' | head -1)
        if [ -n "$line" ]; then
            connected=true; signal=${line##*:}; ssid=${line#yes:}; ssid=${ssid%:*}
        else
            connected=false; ssid=""; signal=0
        fi
    fi
    rx=$(cat /sys/class/net/$IFACE/statistics/rx_bytes 2>/dev/null || echo 0)
    tx=$(cat /sys/class/net/$IFACE/statistics/tx_bytes 2>/dev/null || echo 0)
    down=$(fmt_speed $(( (rx - rx_prev) / 2 ))); up=$(fmt_speed $(( (tx - tx_prev) / 2 )))
    rx_prev=$rx; tx_prev=$tx

    cap=$(cat $BAT/capacity 2>/dev/null || echo 0)
    st=$(cat $BAT/status 2>/dev/null || echo Unknown)

    jq -cn --argjson cpuSum "$cpu_sum" --argjson cpuLoad "$cpu_all" --argjson memMB "$mem" \
        --argjson fsPct "${fs:-0}" --argjson batCap "$cap" --arg batStatus "$st" \
        --argjson wifiUp "$connected" --arg ssid "$ssid" --argjson signal "${signal:-0}" \
        --arg up "$up" --arg down "$down" \
        '{cpuSum:$cpuSum,cpuLoad:$cpuLoad,memMB:$memMB,fsPct:$fsPct,batCap:$batCap,batStatus:$batStatus,wifiUp:$wifiUp,ssid:$ssid,signal:$signal,up:$up,down:$down}'
    tick=$((tick + 1))
done
