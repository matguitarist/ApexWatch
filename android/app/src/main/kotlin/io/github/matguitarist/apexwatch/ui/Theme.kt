package io.github.matguitarist.apexwatch.ui

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

// The Mac app's blue accent. Every surface role is set, or Material fills the gaps with its lavender.
private val light = lightColorScheme(
    primary = Color(0xFF0064D2), onPrimary = Color.White,
    primaryContainer = Color(0xFFD9E9FB), onPrimaryContainer = Color(0xFF003A7A),
    secondary = Color(0xFF55555C), onSecondary = Color.White,
    secondaryContainer = Color(0xFFD9E9FB), onSecondaryContainer = Color(0xFF003A7A),
    background = Color(0xFFF2F2F7), onBackground = Color(0xFF1C1C1E),
    surface = Color(0xFFF2F2F7), onSurface = Color(0xFF1C1C1E),
    surfaceVariant = Color(0xFFE5E5EA), onSurfaceVariant = Color(0xFF5B5B61),
    surfaceContainerLowest = Color.White, surfaceContainerLow = Color.White, surfaceContainer = Color(0xFFFAFAFC),
    surfaceContainerHigh = Color(0xFFEDEDF2), surfaceContainerHighest = Color(0xFFE5E5EA),
    outline = Color(0xFF8E8E93), outlineVariant = Color(0xFFD1D1D6),
)
private val dark = darkColorScheme(
    primary = Color(0xFF7CC0FF), onPrimary = Color(0xFF00264D),
    primaryContainer = Color(0xFF17395C), onPrimaryContainer = Color(0xFFD9E9FB),
    secondary = Color(0xFFC7C7CC), onSecondary = Color(0xFF1C1C1E),
    secondaryContainer = Color(0xFF17395C), onSecondaryContainer = Color(0xFFD9E9FB),
    background = Color(0xFF111113), onBackground = Color(0xFFF2F2F7),
    surface = Color(0xFF111113), onSurface = Color(0xFFF2F2F7),
    surfaceVariant = Color(0xFF2C2C2E), onSurfaceVariant = Color(0xFFAEAEB2),
    surfaceContainerLowest = Color(0xFF0B0B0C), surfaceContainerLow = Color(0xFF1C1C1E), surfaceContainer = Color(0xFF1C1C1E),
    surfaceContainerHigh = Color(0xFF2C2C2E), surfaceContainerHighest = Color(0xFF3A3A3C),
    outline = Color(0xFF8E8E93), outlineVariant = Color(0xFF3A3A3C),
)

@Composable
fun ApexTheme(content: @Composable () -> Unit) =
    MaterialTheme(colorScheme = if (isSystemInDarkTheme()) dark else light, content = content)
