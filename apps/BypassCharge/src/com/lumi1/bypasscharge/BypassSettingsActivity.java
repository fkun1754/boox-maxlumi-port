package com.lumi1.bypasscharge;

import android.app.Activity;
import android.content.BroadcastReceiver;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.BatteryManager;
import android.os.Bundle;
import android.service.quicksettings.TileService;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

public class BypassSettingsActivity extends Activity {

    private TextView statusView;
    private TextView modeHintView;
    private Button btnForceBypass;
    private Button btnSmartProtect;
    private Button btnOff;
    private LinearLayout thresholdRow;
    private final int[] presets = new int[]{60, 70, 80, 90};
    private final Button[] presetButtons = new Button[4];

    private int lastLevel = -1;
    private int lastPlugged = 0;
    private int lastStatus = BatteryManager.BATTERY_STATUS_UNKNOWN;

    private final BroadcastReceiver battReceiver = new BroadcastReceiver() {
        @Override
        public void onReceive(Context context, Intent intent) {
            lastLevel = intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1);
            lastPlugged = intent.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0);
            lastStatus = intent.getIntExtra(BatteryManager.EXTRA_STATUS, BatteryManager.BATTERY_STATUS_UNKNOWN);
            updateUI();
        }
    };

    private int dp(int v) {
        return (int) TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v, getResources().getDisplayMetrics());
    }

    private GradientDrawable boxBg(boolean selected) {
        GradientDrawable gd = new GradientDrawable();
        gd.setColor(selected ? Color.BLACK : Color.WHITE);
        gd.setStroke(dp(2), Color.BLACK);
        gd.setCornerRadius(dp(6));
        return gd;
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        if (getActionBar() != null) {
            getActionBar().setDisplayHomeAsUpEnabled(true);
            getActionBar().setTitle(getString(R.string.settings_title));
        }

        ScrollView scroll = new ScrollView(this);
        scroll.setBackgroundColor(Color.WHITE);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(dp(20), dp(16), dp(20), dp(24));
        scroll.addView(root);

        statusView = new TextView(this);
        statusView.setTextColor(Color.BLACK);
        statusView.setTextSize(TypedValue.COMPLEX_UNIT_SP, 18);
        statusView.setTypeface(null, Typeface.BOLD);
        statusView.setPadding(dp(14), dp(14), dp(14), dp(14));
        statusView.setBackground(boxBg(false));
        root.addView(statusView);

        modeHintView = new TextView(this);
        modeHintView.setTextColor(Color.DKGRAY);
        modeHintView.setTextSize(TypedValue.COMPLEX_UNIT_SP, 14);
        modeHintView.setPadding(dp(4), dp(10), dp(4), dp(16));
        root.addView(modeHintView);

        btnForceBypass = makeModeButton("立即旁路供电（长期插电 / 显示器模式）\nUSB 直供主板，电池停充不放电（≤20% 自动补电）",
                v -> applyLimit(BypassConfig.MODE_FORCE_BYPASS));
        root.addView(btnForceBypass);

        btnSmartProtect = makeModeButton("智能电池保护（充至阈值后自动旁路）\n达到上限后自动切换硬件旁路供电，低于上限 5% 恢复充电",
                v -> {
                    int last = BypassConfig.getLastLimit(this);
                    if (last < 40 || last > 95) last = BypassConfig.DEFAULT_LIMIT;
                    applyLimit(last);
                });
        root.addView(btnSmartProtect);

        thresholdRow = new LinearLayout(this);
        thresholdRow.setOrientation(LinearLayout.HORIZONTAL);
        LinearLayout.LayoutParams rowLp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        rowLp.setMargins(0, dp(4), 0, dp(12));
        thresholdRow.setLayoutParams(rowLp);
        for (int i = 0; i < presets.length; i++) {
            final int val = presets[i];
            Button b = new Button(this);
            b.setAllCaps(false);
            b.setText(val + "%");
            b.setTextSize(TypedValue.COMPLEX_UNIT_SP, 15);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(0, dp(46), 1f);
            lp.setMargins(i == 0 ? 0 : dp(8), 0, 0, 0);
            b.setLayoutParams(lp);
            b.setOnClickListener(v -> applyLimit(val));
            presetButtons[i] = b;
            thresholdRow.addView(b);
        }
        root.addView(thresholdRow);

        btnOff = makeModeButton("关闭电池保护（正常充至 100%）\n恢复原厂默认满充策略，适合外出便携使用",
                v -> applyLimit(BypassConfig.MODE_OFF));
        root.addView(btnOff);

        setContentView(scroll);
        updateUI();
    }

    private Button makeModeButton(String text, View.OnClickListener listener) {
        Button b = new Button(this);
        b.setAllCaps(false);
        b.setText(text);
        b.setGravity(Gravity.START | Gravity.CENTER_VERTICAL);
        b.setTextSize(TypedValue.COMPLEX_UNIT_SP, 15);
        b.setPadding(dp(14), dp(14), dp(14), dp(14));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        lp.setMargins(0, 0, 0, dp(10));
        b.setLayoutParams(lp);
        b.setOnClickListener(listener);
        return b;
    }

    private void applyLimit(int val) {
        BypassConfig.setLimit(this, val);
        try {
            TileService.requestListeningState(this, new ComponentName(this, BypassTileService.class));
        } catch (Throwable ignored) {}
        updateUI();
    }

    private void styleBtn(Button b, boolean selected) {
        b.setBackground(boxBg(selected));
        b.setTextColor(selected ? Color.WHITE : Color.BLACK);
    }

    private void updateUI() {
        int limit = BypassConfig.getLimit(this);

        String plugText;
        if (lastPlugged == 0) {
            plugText = "未连接电源";
        } else if (lastStatus == BatteryManager.BATTERY_STATUS_CHARGING) {
            plugText = "外接供电 · 正在充电";
        } else if (lastStatus == BatteryManager.BATTERY_STATUS_FULL) {
            plugText = "外接供电 · 已充满";
        } else {
            plugText = "外接供电 · 硬件旁路供电中（停充直供）";
        }
        String levelStr = (lastLevel >= 0) ? (lastLevel + "%") : "--";
        statusView.setText("当前电量：" + levelStr + "  |  " + plugText);

        boolean isForce = (limit == BypassConfig.MODE_FORCE_BYPASS);
        boolean isOff = (limit == BypassConfig.MODE_OFF);
        boolean isSmart = (!isForce && !isOff);

        if (isForce) {
            modeHintView.setText("当前策略：立即旁路供电（切换后约 3 秒内硬件生效）");
        } else if (isOff) {
            modeHintView.setText("当前策略：已关闭保护（正常充至 100%）");
        } else {
            modeHintView.setText("当前策略：智能保护 — 充至 " + limit + "% 自动切换旁路供电，降至 " + (limit - 5) + "% 恢复充电");
        }

        styleBtn(btnForceBypass, isForce);
        styleBtn(btnSmartProtect, isSmart);
        styleBtn(btnOff, isOff);

        for (int i = 0; i < presets.length; i++) {
            styleBtn(presetButtons[i], isSmart && limit == presets[i]);
        }
    }

    @Override
    protected void onResume() {
        super.onResume();
        Intent sticky = registerReceiver(battReceiver, new IntentFilter(Intent.ACTION_BATTERY_CHANGED));
        if (sticky != null) {
            lastLevel = sticky.getIntExtra(BatteryManager.EXTRA_LEVEL, -1);
            lastPlugged = sticky.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0);
            lastStatus = sticky.getIntExtra(BatteryManager.EXTRA_STATUS, BatteryManager.BATTERY_STATUS_UNKNOWN);
        }
        updateUI();
    }

    @Override
    protected void onPause() {
        super.onPause();
        try {
            unregisterReceiver(battReceiver);
        } catch (Throwable ignored) {}
    }

    @Override
    public boolean onNavigateUp() {
        finish();
        return true;
    }
}
