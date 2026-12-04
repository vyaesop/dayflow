import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing comes from android/key.properties (git-ignored; see
// android/RELEASE_SIGNING.md). Without it, release builds fall back to the
// debug key so `flutter run --release` keeps working — but such a build can
// never be uploaded to Play, so the fallback is announced loudly.
val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val requiredSigningKeys = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
val missingSigningKeys = requiredSigningKeys.filter { keystoreProperties.getProperty(it).isNullOrBlank() }
val hasReleaseSigning = missingSigningKeys.isEmpty()

android {
    namespace = "app.dayflow.dayflow"
    // file_picker's transitive flutter_plugin_android_lifecycle needs API 36;
    // this Flutter release still defaults lower, so pin explicitly.
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "app.dayflow.dayflow"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // API 24 (Android 7.0): covers the low-end and second-hand devices common in
        // Ethiopia while keeping TLS 1.2+ and a modern network stack; see
        // docs/architecture/offline.md#android.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                // storeFile is resolved relative to android/app, like the Flutter docs' example.
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

// Warn only when a release artifact is requested (flutter build → assembleRelease /
// bundleRelease), so debug runs stay quiet.
val buildingRelease = gradle.startParameter.taskNames.any { it.contains("Release", ignoreCase = true) }
if (buildingRelease && !hasReleaseSigning) {
    val reason = if (rootProject.file("key.properties").exists()) {
        "android/key.properties is missing: ${missingSigningKeys.joinToString()}"
    } else {
        "android/key.properties was not found"
    }
    logger.warn(
        """
        |
        |==================================================================
        |  WARNING: RELEASE BUILD SIGNED WITH THE DEBUG KEY
        |  $reason.
        |  This APK/AAB cannot be published to Google Play.
        |  See apps/mobile/android/RELEASE_SIGNING.md to set up a keystore.
        |==================================================================
        """.trimMargin(),
    )
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
