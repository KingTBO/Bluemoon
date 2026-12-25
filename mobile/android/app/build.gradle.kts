plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "app.fasting.fasting_app"
    // 37: Health Connect's client library (the health package) is built against Android 17's API; Flutter's default is 36
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications (lib/native/notify.dart) needs Java 8+ library desugaring
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // The package id Google Play knows the app by. It comes from design/brand.json (tool/apply_brand.dart writes it here).
        applicationId = "app.bluemoon.fasting"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // 26 (Android 8): the lowest the health package supports; Health Connect itself needs Android 9 and hides below it
        minSdk = maxOf(26, flutter.minSdkVersion)
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        // Test builds only (the APK the GitHub action makes). The password is public on purpose: every test build is signed
        // the same way, so a new one installs over the last one and keeps your fasts. Google Play releases will be signed
        // with a separate upload key that is never in this repo.
        create("testBuilds") {
            storeFile = file("../test-builds.keystore")
            storePassword = "android"
            keyAlias = "testbuilds"
            keyPassword = "android"
        }
        // Google Play builds (the .aab): the upload key comes from the GitHub secrets PLAY_UPLOAD_KEYSTORE and PLAY_UPLOAD_PASSWORD,
        // which the "Android app" action writes to a file only for that one step. It is never in this repo.
        val play = System.getenv("PLAY_UPLOAD_KEYSTORE_FILE")
        if (play != null && file(play).exists()) {
            create("play") {
                storeFile = file(play)
                storePassword = System.getenv("PLAY_UPLOAD_PASSWORD")
                keyAlias = "upload"
                keyPassword = System.getenv("PLAY_UPLOAD_PASSWORD")
            }
        }
    }

    buildTypes {
        debug {
            signingConfig = signingConfigs.getByName("testBuilds")
        }
        release {
            // The Play build uses the upload key when it is given; every other release build (the test APK) stays a test build,
            // so it keeps installing over the last one.
            signingConfig = signingConfigs.findByName("play") ?: signingConfigs.getByName("testBuilds")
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
}
