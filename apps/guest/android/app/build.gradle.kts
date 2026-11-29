import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing comes from android/key.properties (kept out of git). Without
// it (e.g. a CI build before the keystore secrets are added) the release build
// is signed with the debug key: fine for testing, but it cannot update an
// installed copy that was signed with the real key.
val keyPropertiesFile = rootProject.file("key.properties")
val keyProperties = Properties()
val hasReleaseKey = keyPropertiesFile.exists()
if (hasReleaseKey) keyProperties.load(keyPropertiesFile.inputStream())

android {
    namespace = "in.urbanbnb.urbanbnb_guest"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "in.urbanbnb.guest"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // Google Maps Android key: from the GOOGLE_MAPS_ANDROID_KEY environment variable (CI secret)
        // or MAPS_API_KEY in android/local.properties. Empty = the app uses OpenStreetMap instead.
        val localProps = Properties()
        rootProject.file("local.properties").takeIf { it.exists() }?.inputStream()?.use { localProps.load(it) }
        manifestPlaceholders["MAPS_API_KEY"] =
            System.getenv("GOOGLE_MAPS_ANDROID_KEY") ?: localProps.getProperty("MAPS_API_KEY", "")
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                keyAlias = keyProperties["keyAlias"] as String
                keyPassword = keyProperties["keyPassword"] as String
                storeFile = file(keyProperties["storeFile"] as String)
                storePassword = keyProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (hasReleaseKey) "release" else "debug")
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
