#!/system/bin/sh
# Hardware bypass charging & battery protection daemon for MaxLumi (PM660 qpnp-smb2).
# Launched via exec_background u:r:magisk:s0 on sys.boot_completed=1.
# Reads setting lumi1_charge_limit from Settings.Global XML (written by Control Center tile
# & Settings UI), falling back to persist.lumi1.charge_limit, default 80.
#   0      = disabled (normal 100% charging)
#   1      = force immediate hardware bypass (safety floor <=20% resumes charging)
#   40..95 = smart protection: stop charging at >=N%, resume at <=(N-5)%
#
# 3-tier PM660 qpnp-smb2 hardware control:
#   Tier 1: battery_charging_enabled=0 & charging_enabled=0 (true bypass)
#   Tier 2: constant_charge_current_max=0 (true bypass via 0mA FCC)
#   Tier 3: input_suspend=1 (guaranteed hardware cutoff if kernel ignores Tier 1/2)

BATT="/sys/class/power_supply/battery"
USB="/sys/class/power_supply/usb"
SETTINGS_XML="/data/system/users/0/settings_global.xml"
STATUS_FILE="/data/local/tmp/lumi1_charge_guard.status"

ORIG_FCC=""
if [ -r "$BATT/constant_charge_current_max" ]; then
    FVAL="$(cat "$BATT/constant_charge_current_max" 2>/dev/null)"
    if [ -n "$FVAL" ] && [ "$FVAL" -gt 0 ] 2>/dev/null; then
        ORIG_FCC="$FVAL"
    fi
fi

ACTIVE_TIER="none"
LAST_DESIRED=""

read_limit() {
    VAL=""
    if [ -r "$SETTINGS_XML" ]; then
        LINE="$(grep 'name="lumi1_charge_limit"' "$SETTINGS_XML" 2>/dev/null | head -n 1)"
        if [ -n "$LINE" ]; then
            VAL="${LINE#*value=\"}"
            VAL="${VAL%%\"*}"
        fi
    fi
    if [ -z "$VAL" ]; then
        VAL="$(getprop persist.lumi1.charge_limit)"
    fi
    [ -z "$VAL" ] && VAL=80
    echo "$VAL"
}

write_status() {
    BSTAT="$(cat "$BATT/status" 2>/dev/null)"
    BCE="$(cat "$BATT/battery_charging_enabled" 2>/dev/null)"
    CE="$(cat "$BATT/charging_enabled" 2>/dev/null)"
    IS="$(cat "$BATT/input_suspend" 2>/dev/null)"
    CUR_MA="$(cat "$BATT/current_now" 2>/dev/null)"
    echo "pid=$$ limit=$1 cap=$2 desired=$3 tier=$ACTIVE_TIER batt_status=$BSTAT bce=$BCE ce=$CE is=$IS cur_ua=$CUR_MA orig_fcc=$ORIG_FCC" > "$STATUS_FILE"
    chmod 0644 "$STATUS_FILE" 2>/dev/null
    chcon u:object_r:shell_data_file:s0 "$STATUS_FILE" 2>/dev/null
}

apply_stop_charging() {
    # Tier 1: battery_charging_enabled + charging_enabled
    [ -e "$BATT/battery_charging_enabled" ] && echo 0 > "$BATT/battery_charging_enabled" 2>/dev/null
    [ -e "$BATT/charging_enabled" ] && echo 0 > "$BATT/charging_enabled" 2>/dev/null
    ACTIVE_TIER="tier1_chg_en"

    # If already using a higher tier or still Charging after 2s, escalate
    BSTAT="$(cat "$BATT/status" 2>/dev/null)"
    if [ "$BSTAT" = "Charging" ]; then
        sleep 2
        BSTAT="$(cat "$BATT/status" 2>/dev/null)"
    fi

    if [ "$BSTAT" = "Charging" ] && [ -e "$BATT/constant_charge_current_max" ]; then
        echo 0 > "$BATT/constant_charge_current_max" 2>/dev/null
        ACTIVE_TIER="tier2_fcc0"
        sleep 2
        BSTAT="$(cat "$BATT/status" 2>/dev/null)"
    fi

    if [ "$BSTAT" = "Charging" ]; then
        [ -e "$BATT/input_suspend" ] && echo 1 > "$BATT/input_suspend" 2>/dev/null
        [ -e "$USB/input_suspend" ] && echo 1 > "$USB/input_suspend" 2>/dev/null
        ACTIVE_TIER="tier3_input_suspend"
    fi
}

apply_resume_charging() {
    [ -e "$BATT/input_suspend" ] && echo 0 > "$BATT/input_suspend" 2>/dev/null
    [ -e "$USB/input_suspend" ] && echo 0 > "$USB/input_suspend" 2>/dev/null
    if [ -n "$ORIG_FCC" ] && [ -e "$BATT/constant_charge_current_max" ]; then
        echo "$ORIG_FCC" > "$BATT/constant_charge_current_max" 2>/dev/null
    fi
    [ -e "$BATT/battery_charging_enabled" ] && echo 1 > "$BATT/battery_charging_enabled" 2>/dev/null
    [ -e "$BATT/charging_enabled" ] && echo 1 > "$BATT/charging_enabled" 2>/dev/null
    ACTIVE_TIER="charging"
}

echo "LUMI1_CHARGE_GUARD_V5_START orig_fcc=$ORIG_FCC" > /dev/kmsg

while true; do
    LIMIT="$(read_limit)"
    CAP="$(cat "$BATT/capacity" 2>/dev/null)"
    [ -z "$CAP" ] && { sleep 2; continue; }

    DESIRED=""
    if [ "$LIMIT" -eq 0 ] 2>/dev/null; then
        DESIRED=1
    elif [ "$LIMIT" -eq 1 ] 2>/dev/null; then
        if [ "$CAP" -le 20 ]; then
            DESIRED=1
        else
            DESIRED=0
        fi
    else
        [ "$LIMIT" -lt 40 ] 2>/dev/null && LIMIT=40
        [ "$LIMIT" -gt 95 ] 2>/dev/null && LIMIT=95
        RESUME=$((LIMIT - 5))
        if [ "$CAP" -ge "$LIMIT" ]; then
            DESIRED=0
        elif [ "$CAP" -le "$RESUME" ]; then
            DESIRED=1
        fi
    fi

    if [ "$DESIRED" = "0" ]; then
        BSTAT="$(cat "$BATT/status" 2>/dev/null)"
        if [ "$LAST_DESIRED" != "0" ] || [ "$BSTAT" = "Charging" ]; then
            apply_stop_charging
            echo "LUMI1_CHARGE_GUARD stop tier=$ACTIVE_TIER cap=$CAP limit=$LIMIT" > /dev/kmsg
            LAST_DESIRED="0"
        fi
    elif [ "$DESIRED" = "1" ]; then
        if [ "$LAST_DESIRED" != "1" ]; then
            apply_resume_charging
            echo "LUMI1_CHARGE_GUARD resume cap=$CAP limit=$LIMIT" > /dev/kmsg
            LAST_DESIRED="1"
        fi
    fi

    write_status "$LIMIT" "$CAP" "${DESIRED:-hold}"
    sleep 2
done
