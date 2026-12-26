package com.lumi1.bypasscharge;

import android.service.quicksettings.Tile;
import android.service.quicksettings.TileService;

public class BypassTileService extends TileService {

    @Override
    public void onStartListening() {
        super.onStartListening();
        refreshTile();
    }

    @Override
    public void onClick() {
        super.onClick();
        BypassConfig.toggleBypass(this);
        refreshTile();
    }

    private void refreshTile() {
        Tile tile = getQsTile();
        if (tile == null) return;
        int limit = BypassConfig.getLimit(this);
        tile.setLabel(getString(R.string.tile_label));
        if (limit == BypassConfig.MODE_FORCE_BYPASS) {
            tile.setState(Tile.STATE_ACTIVE);
            tile.setSubtitle(getString(R.string.sub_bypass_on));
        } else if (limit == BypassConfig.MODE_OFF) {
            tile.setState(Tile.STATE_INACTIVE);
            tile.setSubtitle(getString(R.string.sub_off));
        } else {
            tile.setState(Tile.STATE_INACTIVE);
            tile.setSubtitle(getString(R.string.sub_protect_fmt, limit));
        }
        tile.updateTile();
    }
}
