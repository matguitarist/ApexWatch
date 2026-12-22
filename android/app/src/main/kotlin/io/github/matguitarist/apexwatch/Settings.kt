package io.github.matguitarist.apexwatch

import android.content.Context
import androidx.core.content.edit
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.update

/** What the person chose, kept on this phone. */
data class Preferences(
    val address: String? = null,
    val lastSync: Long = 0,
    val notifications: Boolean = true,
    val calls: Boolean = true,
    /** Apps that have posted a notification, so each can be turned off. */
    val seenApps: Set<String> = emptySet(),
    val mutedApps: Set<String> = emptySet(),
    val weather: Boolean = false,
    /** Rounded to about 10 km before it is kept or sent. */
    val latitude: Float? = null,
    val longitude: Float? = null,
    val place: String = "",
    val healthConnect: Boolean = false,
    /** Records up to this time are in Health Connect. */
    val exported: Int = 0,
)

class Settings(context: Context) {
    private val store = context.getSharedPreferences("settings", Context.MODE_PRIVATE)
    private val _values = MutableStateFlow(read())
    val values: StateFlow<Preferences> = _values
    val now get() = _values.value

    fun change(edit: (Preferences) -> Preferences) {
        _values.update(edit)
        write(_values.value)
    }

    private fun read() = Preferences(
        address = store.getString("address", null),
        lastSync = store.getLong("lastSync", 0),
        notifications = store.getBoolean("notifications", true),
        calls = store.getBoolean("calls", true),
        seenApps = store.getStringSet("seenApps", null).orEmpty().toSet(),
        mutedApps = store.getStringSet("mutedApps", null).orEmpty().toSet(),
        weather = store.getBoolean("weather", false),
        latitude = if (store.contains("latitude")) store.getFloat("latitude", 0f) else null,
        longitude = if (store.contains("longitude")) store.getFloat("longitude", 0f) else null,
        place = store.getString("place", null).orEmpty(),
        healthConnect = store.getBoolean("healthConnect", false),
        exported = store.getInt("exported", 0),
    )

    private fun write(p: Preferences) = store.edit {
        putString("address", p.address)
        putLong("lastSync", p.lastSync)
        putBoolean("notifications", p.notifications)
        putBoolean("calls", p.calls)
        putStringSet("seenApps", p.seenApps)
        putStringSet("mutedApps", p.mutedApps)
        putBoolean("weather", p.weather)
        if (p.latitude != null && p.longitude != null) {
            putFloat("latitude", p.latitude)
            putFloat("longitude", p.longitude)
        } else {
            remove("latitude")
            remove("longitude")
        }
        putString("place", p.place)
        putBoolean("healthConnect", p.healthConnect)
        putInt("exported", p.exported)
    }
}
