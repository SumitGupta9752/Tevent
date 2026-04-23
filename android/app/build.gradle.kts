import java.io.FileInputStream
import java.util.Properties

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

val keystoreStoreFile = (keystoreProperties.getProperty("storeFile") ?: "").trim()
val isReleaseTaskRequested = gradle.startParameter.taskNames.any { taskName ->
    taskName.contains("release", ignoreCase = true)
}

if (isReleaseTaskRequested) {
    require(keystorePropertiesFile.exists()) {
        "Missing android/key.properties for release signing."
    }
    require(keystoreStoreFile.isNotEmpty()) {
        "Missing storeFile in android/key.properties."
    }
    require(rootProject.file(keystoreStoreFile).exists()) {
        "Keystore file not found at ${rootProject.file(keystoreStoreFile).path}"
    }
    require((keystoreProperties.getProperty("storePassword") ?: "").isNotBlank()) {
        "Missing storePassword in android/key.properties."
    }
    require((keystoreProperties.getProperty("keyPassword") ?: "").isNotBlank()) {
        "Missing keyPassword in android/key.properties."
    }
    require((keystoreProperties.getProperty("keyAlias") ?: "").isNotBlank()) {
        "Missing keyAlias in android/key.properties."
    }
}

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.Tevent.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
            if (keystoreStoreFile.isNotEmpty()) {
                storeFile = rootProject.file(keystoreStoreFile)
            }
            storePassword = keystoreProperties.getProperty("storePassword")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.Tevent.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
