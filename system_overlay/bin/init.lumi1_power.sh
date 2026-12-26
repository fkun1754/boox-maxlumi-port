#!/system/bin/sh
# Low-level power optimization for MaxLumi (SDM636) running ported BOOX V4.2.
# Wait for vendor post_boot.sh to finish before applying governor & core_ctl tuning.

sleep 10

# 1. Disable Perfetto tracing daemons & onyx dump (stops 30s GMS AVC spam & CPU wakeups)
setprop persist.traced.enable 0
stop traced 2>/dev/null
stop traced_probes 2>/dev/null
setprop vendor.onyx_dump_enable 0

w() {
    [ -w "$1" ] && echo "$2" > "$1" 2>/dev/null
}

# 2. Allow big cluster (cpu4..7) to offline when idle instead of pinning 2 cores @ >=1.11GHz
w /sys/devices/system/cpu/cpu4/core_ctl/min_cpus 0
w /sys/devices/system/cpu/cpu4/core_ctl/busy_up_thres 75
w /sys/devices/system/cpu/cpu4/core_ctl/busy_down_thres 40
w /sys/devices/system/cpu/cpu4/core_ctl/offline_delay_ms 100

# 3. Tune little cluster (cpu0..3) interactive governor for e-ink reading/standby
L="/sys/devices/system/cpu/cpu0/cpufreq/interactive"
w "$L/hispeed_freq" 1113600
w "$L/go_hispeed_load" 95
w "$L/target_loads" "85 1113600:90 1401600:95"
w "$L/above_hispeed_delay" "20000 1113600:40000 1401600:60000"
w "$L/timer_rate" 30000

# 4. Tune big cluster (cpu4..7) interactive governor
B="/sys/devices/system/cpu/cpu4/cpufreq/interactive"
w "$B/hispeed_freq" 1401600
w "$B/go_hispeed_load" 95
w "$B/target_loads" "90 1401600:95"
w "$B/above_hispeed_delay" "40000 1401600:60000"
w "$B/timer_rate" 30000

echo "LUMI1_POWER_OPT_OK" > /dev/kmsg
