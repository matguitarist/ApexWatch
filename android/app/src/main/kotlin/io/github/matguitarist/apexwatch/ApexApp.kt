package io.github.matguitarist.apexwatch

import android.app.Application
import android.content.Context
import io.github.matguitarist.apexwatch.watch.Watch
import io.github.matguitarist.apexwatch.widget.SummaryWidget
import kotlinx.coroutines.MainScope

class ApexApp : Application() {
    val settings by lazy { Settings(this) }
    val watch by lazy { Watch(this, settings, filesDir) }

    override fun onCreate() {
        super.onCreate()
        SummaryWidget.follow(this, MainScope())
    }
}

val Context.settings get() = (applicationContext as ApexApp).settings
val Context.watch get() = (applicationContext as ApexApp).watch
