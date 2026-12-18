package com.alroy.ai_exercise

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

/** Quick Settings tile: swipe down, even from the lock screen, and tap to start a 2-minute move. */
class QuickMoveTileService : TileService() {
    override fun onStartListening() {
        super.onStartListening()
        qsTile?.apply {
            state = Tile.STATE_INACTIVE
            updateTile()
        }
    }

    override fun onClick() {
        super.onClick()
        if (Build.VERSION.SDK_INT >= 34) {
            startActivityAndCollapse(QuickMoveWidgetProvider.open(this, "two_min", 5, from = "tile"))
        } else {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse("aiexercise://open/micro/two_min?from=tile"))
                .setPackage(packageName)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            @Suppress("DEPRECATION")
            startActivityAndCollapse(intent)
        }
    }
}
