plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.forcefastener.ratebook"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Different from the old app (com.forcefastener.rates), so both can be on the phone
        // while customers move across with a backup file. Permanent once on the Play Store.
        applicationId = "com.forcefastener.ratebook"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        // Test builds are signed with this key, kept in the repository on purpose,
        // so a newer test APK installs over the older one without uninstalling.
        // It is NOT a Play Store upload key, which must never be committed.
        create("test") {
            storeFile = file("test-signing.jks")
            storeType = "PKCS12"
            storePassword = "ff-test"
            keyAlias = "ff-test"
            keyPassword = "ff-test"
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("test")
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
    // FileProvider, for handing price lists and backups to other apps.
    implementation("androidx.core:core:1.13.1")
}
