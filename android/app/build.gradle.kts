import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.plugin.compose")
    id("org.jetbrains.kotlin.plugin.serialization")
}

android {
    namespace = "io.github.matguitarist.apexwatch"
    compileSdk = 37
    defaultConfig {
        applicationId = "io.github.matguitarist.apexwatch"
        // Health Connect is part of the system from Android 14.
        minSdk = 34
        targetSdk = 37
        versionCode = 1
        versionName = "0.1.0"
        // The release's name; debug and test copies set their own below.
        manifestPlaceholders["appLabel"] = "@string/app_name"
    }
    // The release key lives outside the repo, in ~/Library/Developer/ApexWatch/; keystore.properties
    // (git-ignored) points to it. Without the file, release builds come out unsigned.
    val keystoreFile = rootProject.file("keystore.properties")
    signingConfigs {
        if (keystoreFile.exists()) {
            val props = Properties().apply { keystoreFile.inputStream().use { load(it) } }
            create("release") {
                storeFile = file(props.getProperty("storeFile"))
                storePassword = props.getProperty("storePassword")
                keyAlias = props.getProperty("keyAlias")
                keyPassword = props.getProperty("keyPassword")
            }
        }
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
        debug {
            applicationIdSuffix = if (project.hasProperty("testCopy")) ".test" else ".debug"
            // Never mistaken for the release: its own name, and amber stripes behind the icon (src/debug/res).
            manifestPlaceholders["appLabel"] = if (project.hasProperty("testCopy")) "ApexWatch Test" else "ApexWatch Debug"
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_21
        targetCompatibility = JavaVersion.VERSION_21
    }
    buildFeatures {
        compose = true
        buildConfig = true
    }
    androidResources { noCompress += "bin" }
    testOptions { unitTests.isReturnDefaultValues = true }
}

dependencies {
    implementation(platform("androidx.compose:compose-bom:2026.09.00"))
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
    implementation("androidx.activity:activity-compose:1.13.0")
    implementation("androidx.lifecycle:lifecycle-runtime-compose:2.10.0")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.10.2")
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.9.0")
    testImplementation("junit:junit:4.13.2")
}
