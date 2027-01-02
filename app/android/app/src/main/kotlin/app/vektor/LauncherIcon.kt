package app.vektor

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.PackageManager.ComponentEnabledSetting
import android.os.Build

/**
 * The aliases of the manifest by the name of the palette. Only Warm road is on
 * in a new installation. A phone keeps the choice: never rename or remove one.
 */
private val ALIASES = mapOf(
    "warmRoad" to "app.vektor.MainActivity",
    "sea" to "app.vektor.IconSea",
    "forest" to "app.vektor.IconForest",
    "graphite" to "app.vektor.IconGraphite",
)

/** The icon of the app: of four aliases exactly one is enabled (D-22). */
class LauncherIcon(private val context: Context) {
    private val manager = context.packageManager

    /**
     * Exactly the one of [palette]. Android closes the task that was started by
     * another one.
     */
    fun change(palette: String) {
        val wanted = ALIASES.getValue(palette)
        if (enabled() == setOf(wanted)) return

        // The new one first: two icons for a moment, never none.
        set(mapOf(wanted to true) + (ALIASES.values - wanted).associateWith { false })
    }

    /** What [change] is about to disable. */
    fun toDisable(palette: String): Set<String> = enabled() - ALIASES.getValue(palette)

    /**
     * The process has died between the two steps of [change]. What has started
     * the open task, [opener], stays until [change].
     */
    fun finishChange(palette: String, opener: String?) {
        val enabled = enabled()
        val wanted = ALIASES.getValue(palette)
        if (wanted !in enabled) return

        set((enabled - setOfNotNull(wanted, opener)).associateWith { false })
    }

    /** What the launcher shows, also when nothing was ever changed. */
    private fun enabled(): Set<String> = manager
        .queryIntentActivities(
            Intent(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
                .setPackage(context.packageName),
            0,
        )
        .map { it.activityInfo.name }
        .toSet()

    private fun set(states: Map<String, Boolean>) {
        if (states.isEmpty()) return

        val settings = states.map { (alias, isEnabled) ->
            ComponentName(context, alias) to
                if (isEnabled) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                else PackageManager.COMPONENT_ENABLED_STATE_DISABLED
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            manager.setComponentEnabledSettings(
                settings.map { (alias, state) ->
                    ComponentEnabledSetting(alias, state, PackageManager.DONT_KILL_APP)
                },
            )
        } else {
            for ((alias, state) in settings) {
                manager.setComponentEnabledSetting(alias, state, PackageManager.DONT_KILL_APP)
            }
        }
    }
}
