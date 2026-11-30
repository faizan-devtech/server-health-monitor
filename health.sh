#!/bin/bash

# ==========================================
# Automated Server Health Monitoring
# Author: Faizan Abbasi
# Purpose: Monitor Linux server health
# ==========================================

# Stop on errors and undefined variables
set -u

# Find the project directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_DIR="$SCRIPT_DIR/logs"
LOG_FILE="$LOG_DIR/health.log"

# Create logs directory if it does not exist
mkdir -p "$LOG_DIR"

# ------------------------------------------
# Function: Check CPU Usage
# ------------------------------------------
check_cpu() {
    read -r cpu user nice system idle iowait irq softirq steal rest < /proc/stat

    idle1=$((idle + iowait))
    total1=$((user + nice + system + idle + iowait + irq + softirq + steal))

    sleep 1

    read -r cpu user nice system idle iowait irq softirq steal rest < /proc/stat

    idle2=$((idle + iowait))
    total2=$((user + nice + system + idle + iowait + irq + softirq + steal))

    total_diff=$((total2 - total1))
    idle_diff=$((idle2 - idle1))

    if (( total_diff > 0 )); then
        cpu_usage=$(( (100 * (total_diff - idle_diff)) / total_diff ))
    else
        cpu_usage=0
    fi

    echo "$cpu_usage"
}

# ------------------------------------------
# Function: Check RAM Usage
# ------------------------------------------
check_ram() {
    free -m | awk '/^Mem:/ {
        if ($2 > 0) {
            printf "%.1f", ($3 / $2) * 100
        } else {
            print "0"
        }
    }'
}

# ------------------------------------------
# Function: Check Disk Usage
# ------------------------------------------
check_disk() {
    df -P / | awk 'NR==2 {gsub("%","",$5); print $5}'
}

# ------------------------------------------
# Function: Check Internet
# ------------------------------------------
check_internet() {
    if ping -c 1 -W 2 1.1.1.1 >/dev/null 2>&1; then
        echo "CONNECTED"
    else
        echo "DISCONNECTED"
    fi
}

# ------------------------------------------
# Collect Server Information
# ------------------------------------------
hostname_name=$(hostname)
current_date=$(date '+%Y-%m-%d %H:%M:%S')
cpu=$(check_cpu)
ram=$(check_ram)
disk=$(check_disk)
uptime_info=$(uptime -p)
processes=$(ps -e --no-headers | wc -l | tr -d ' ')
internet=$(check_internet)

# ------------------------------------------
# Determine Server Status
# ------------------------------------------
status="HEALTHY"

if (( cpu > 80 )) || awk "BEGIN {exit !($ram > 85)}" || (( disk > 80 )); then
    status="WARNING"
fi

if (( cpu > 95 )) || awk "BEGIN {exit !($ram > 95)}" || (( disk > 95 )); then
    status="CRITICAL"
fi

if [[ "$internet" == "DISCONNECTED" ]]; then
    status="WARNING"
fi

# ------------------------------------------
# Generate Health Report
# ------------------------------------------
{
    echo
    echo "=========================================="
    echo "       SERVER HEALTH REPORT"
    echo "=========================================="
    echo "Date and Time : $current_date"
    echo "Hostname      : $hostname_name"
    echo "CPU Usage     : ${cpu}%"
    echo "RAM Usage     : ${ram}%"
    echo "Disk Usage    : ${disk}%"
    echo "Uptime        : $uptime_info"
    echo "Processes     : $processes"
    echo "Internet      : $internet"
    echo "------------------------------------------"
    echo "SERVER STATUS : $status"
    echo "=========================================="
} | tee -a "$LOG_FILE"
