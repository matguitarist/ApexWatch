package io.github.matguitarist.apexwatch.watch

import android.annotation.SuppressLint
import android.content.Context
import android.location.Geocoder
import android.location.LocationManager
import android.util.Log
import io.github.matguitarist.apexwatch.Preferences
import io.github.matguitarist.apexwatch.Settings
import io.github.matguitarist.apexwatch.core.Weather
import java.net.HttpURLConnection
import java.net.URL
import java.util.Locale
import kotlin.math.roundToInt
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.*

/** The forecast from Open-Meteo, a free service without accounts. Only used once weather is turned on. */
object WeatherSource {
    suspend fun fetch(p: Preferences): Weather? = withContext(Dispatchers.IO) {
        val (lat, lon) = (p.latitude ?: return@withContext null) to (p.longitude ?: return@withContext null)
        val url = "https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&current=temperature_2m" +
            "&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max,relative_humidity_2m_mean" +
            "&timeformat=unixtime&timezone=auto&forecast_days=7"
        runCatching {
            val connection = URL(url).openConnection() as HttpURLConnection
            connection.connectTimeout = 10_000
            connection.readTimeout = 10_000
            val text = try { connection.inputStream.bufferedReader().readText() } finally { connection.disconnect() }
            parse(text, p.place)
        }.onFailure { Log.w("Weather", "no forecast", it) }.getOrNull()
    }

    fun parse(text: String, place: String): Weather {
        val json = Json.parseToJsonElement(text).jsonObject
        val daily = json.getValue("daily").jsonObject
        fun day(name: String, i: Int) = daily[name]?.jsonArray?.getOrNull(i)?.jsonPrimitive?.doubleOrNull?.roundToInt() ?: 0
        return Weather(
            place, json.getValue("current").jsonObject.getValue("temperature_2m").jsonPrimitive.double.roundToInt(),
            daily.getValue("weather_code").jsonArray.indices.map { i ->
                Weather.Day(
                    day("weather_code", i), day("temperature_2m_min", i), day("temperature_2m_max", i), day("sunrise", i),
                    day("sunset", i), day("relative_humidity_2m_mean", i), day("uv_index_max", i),
                )
            },
        )
    }

    /** Keeps the phone's rough position, so the forecast can be refreshed while the app is closed. */
    @SuppressLint("MissingPermission")
    fun updatePlace(context: Context, settings: Settings, done: () -> Unit) {
        if (context.checkSelfPermission(android.Manifest.permission.ACCESS_COARSE_LOCATION) != 0) return
        val manager = context.getSystemService(LocationManager::class.java)
        val provider = listOf(LocationManager.FUSED_PROVIDER, LocationManager.NETWORK_PROVIDER).firstOrNull { manager.isProviderEnabled(it) } ?: return
        manager.getCurrentLocation(provider, null, context.mainExecutor) { location ->
            if (location == null) return@getCurrentLocation
            fun rough(v: Double) = (v * 10).roundToInt() / 10f
            settings.change { it.copy(latitude = rough(location.latitude), longitude = rough(location.longitude)) }
            Geocoder(context, Locale.getDefault()).getFromLocation(location.latitude, location.longitude, 1) { places ->
                settings.change { it.copy(place = places.firstOrNull()?.locality.orEmpty()) }
                done()
            }
        }
    }
}
