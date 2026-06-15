import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

fun localProperties(): Properties {
    val properties = Properties()
    val propertiesFile = rootProject.file("local.properties")

    if (propertiesFile.exists()) {
        propertiesFile.inputStream().use { properties.load(it) }
    }

    return properties
}

fun dartDefines(): Map<String, String> {
    val encodedDefines = project.findProperty("dart-defines") as? String
        ?: return emptyMap()

    return encodedDefines
        .split(",")
        .mapNotNull { encoded ->
            runCatching {
                String(Base64.getDecoder().decode(encoded))
            }.getOrNull()
        }
        .mapNotNull { define ->
            val separatorIndex = define.indexOf("=")
            if (separatorIndex <= 0) {
                null
            } else {
                define.substring(0, separatorIndex) to
                    define.substring(separatorIndex + 1)
            }
        }
        .toMap()
}

fun mapsApiKey(): String {
    val local = localProperties()
    val defines = dartDefines()

    return listOfNotNull(
        defines["GOOGLE_MAPS_API_KEY"],
        defines["MAPS_API_KEY"],
        project.findProperty("GOOGLE_MAPS_API_KEY") as? String,
        project.findProperty("MAPS_API_KEY") as? String,
        local.getProperty("GOOGLE_MAPS_API_KEY"),
        local.getProperty("MAPS_API_KEY"),
        System.getenv("GOOGLE_MAPS_API_KEY"),
        System.getenv("MAPS_API_KEY"),
    ).firstOrNull { it.isNotBlank() } ?: ""
}

android {
    namespace = "dev.coupleproduct.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "dev.coupleproduct.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["MAPS_API_KEY"] = mapsApiKey()
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    implementation("com.google.android.gms:play-services-maps:20.0.0")
}
