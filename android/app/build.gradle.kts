plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.alroy.ai_exercise"
    // Health Connect's client library needs API 37 to compile.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Needed by the reminders plugin for scheduled notifications.
        isCoreLibraryDesugaringEnabled = true
    }

    signingConfigs {
        getByName("debug") {
            storeFile = file("debug.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
        // Private key, used only when CI provides it (GitHub secrets
        // ANDROID_KEYSTORE_BASE64 and ANDROID_KEYSTORE_PASSWORD).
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
        applicationId = "com.alroy.ai_exercise"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Health Connect plugin needs Android 8.0 (API 26) or later.
        minSdk = 26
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
            // Signed with the private key when CI has it, otherwise with the
            // shared debug key (local builds and pull requests).
            signingConfig = signingConfigs.findByName("private") ?: signingConfigs.getByName("debug")
            // Code shrinking (R8) can strip classes that plugins reach through
            // JNI or reflection, which crashes the app at launch. The size
            // saving isn't worth that risk for a sideloaded app.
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // On-device Gemini Nano for "your week in plain words" (no network, supported phones only).
    implementation("com.google.mlkit:genai-prompt:1.0.0")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")
    // Scroll-break nudge: a light check every 15 minutes, only while the person has it on.
    implementation("androidx.work:work-runtime-ktx:2.10.1")
}
