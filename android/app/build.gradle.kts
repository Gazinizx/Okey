plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.gazinizx.okey_game"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.gazinizx.okey_game"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    val uploadKey = System.getenv("EFSANA_UPLOAD_STORE")
    if (!uploadKey.isNullOrBlank()) {
        signingConfigs.create("upload") {
            storeFile = file(uploadKey)
            storePassword = requireNotNull(System.getenv("EFSANA_STORE_PASSWORD"))
            keyAlias = requireNotNull(System.getenv("EFSANA_KEY_ALIAS"))
            keyPassword = requireNotNull(System.getenv("EFSANA_KEY_PASSWORD"))
        }
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (uploadKey.isNullOrBlank()) "debug" else "upload")
        }
    }
}

flutter {
    source = "../.."
}
