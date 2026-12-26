package com.lumi1.bypasscharge;

import android.content.Context;
import android.provider.Settings;

public final class BypassConfig {
    public static final String KEY_LIMIT = "lumi1_charge_limit";
    public static final String KEY_LAST_LIMIT = "lumi1_charge_last_limit";

    public static final int MODE_OFF = 0;
    public static final int MODE_FORCE_BYPASS = 1;
    public static final int DEFAULT_LIMIT = 80;

    public static int getLimit(Context ctx) {
        return Settings.Global.getInt(ctx.getContentResolver(), KEY_LIMIT, DEFAULT_LIMIT);
    }

    public static int getLastLimit(Context ctx) {
        int v = Settings.Global.getInt(ctx.getContentResolver(), KEY_LAST_LIMIT, DEFAULT_LIMIT);
        if (v == MODE_FORCE_BYPASS) return DEFAULT_LIMIT;
        return v;
    }

    public static void setLimit(Context ctx, int val) {
        if (val != MODE_FORCE_BYPASS) {
            Settings.Global.putInt(ctx.getContentResolver(), KEY_LAST_LIMIT, val);
        }
        Settings.Global.putInt(ctx.getContentResolver(), KEY_LIMIT, val);
    }

    public static int toggleBypass(Context ctx) {
        int cur = getLimit(ctx);
        int next = (cur == MODE_FORCE_BYPASS) ? getLastLimit(ctx) : MODE_FORCE_BYPASS;
        setLimit(ctx, next);
        return next;
    }
}
