plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.alroy.ai_exercise_watch"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    // Same key as the phone app: the watch and phone only talk to each other when both are signed alike.
    signingConfigs {
        getByName("debug") {
            storeFile = file("../../../android/app/debug.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
        val privateKeystore = System.getenv("PRIVATE_KEYSTORE_PATH")
        if (privateKeystore != null && file(privateKeystore).exists()) {
            create("private") {
                storeFile = file(privateKeystore)
                storePassword = System.getenv("PRIVATE_KEYSTORE_PASSWORD")
                keyAlias = "ai-exercise"
                keyPassword = System.getenv("PRIVATE_KEYSTORE_PASSWORD")
            }
        }
    }

    defaultConfig {
        // Must match the phone app's id so the two can share data over the watch connection.
        applicationId = "com.alroy.ai_exercise"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Wear OS 3 or later (Pixel Watch runs Wear OS 4+).
        minSdk = 30
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("private") ?: signingConfigs.getByName("debug")
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

// The "AI Exercise today" tile (TodayTileService.kt).
dependencies {
    implementation("androidx.wear.tiles:tiles:1.4.1")
    implementation("androidx.wear.protolayout:protolayout:1.2.1")
    implementation("com.google.guava:guava:33.3.1-android")
}
