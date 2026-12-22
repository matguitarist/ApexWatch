package io.github.matguitarist.apexwatch.ui

import androidx.compose.foundation.layout.*
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import io.github.matguitarist.apexwatch.watch
import io.github.matguitarist.apexwatch.widget.SummaryWidget

/** The home screen widget with sample data, for screenshots of a debug copy. */
@Composable
fun WidgetPreview() = Box(Modifier.fillMaxSize(), Alignment.Center) {
    val context = LocalContext.current
    val health by context.watch.health.collectAsStateWithLifecycle()
    health?.let { data ->
        AndroidView({ android.widget.FrameLayout(it) }, Modifier.size(320.dp, 110.dp)) { frame ->
            frame.removeAllViews()
            frame.addView(SummaryWidget.views(context, data).apply(context, frame))
        }
    }
}
