plugins {
    id("com.android.application")
    id("com.google.gms.google-services") // Firebase services
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.fittask"
    compileSdk = 36  // ← UBAH dari 34 menjadi 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.example.fittask"
        minSdk = flutter.minSdkVersion  // minimal 23 untuk Google Sign-In
        targetSdk = 36  // ← UBAH juga targetSdk ke 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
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
    implementation("com.google.android.gms:play-services-auth:21.0.0")
}
