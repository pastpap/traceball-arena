import java.util.Properties
import org.gradle.api.GradleException

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.traceball.traceball_flutter"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.traceball.traceball_flutter"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    val keystoreProperties = Properties()
    val keystorePropertiesFile = rootProject.file("keystore.properties")
    if (keystorePropertiesFile.exists()) {
        keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
    }
    val requiredReleaseKeys = listOf("keyAlias", "keyPassword", "storeFile", "storePassword")
    val hasReleaseKeys = requiredReleaseKeys.all {
        !(keystoreProperties.getProperty(it).isNullOrBlank())
    }
    val releaseStoreFile = keystoreProperties
        .getProperty("storeFile")
        ?.takeIf { it.isNotBlank() }
        ?.let { file(it) }
    val hasCompleteReleaseSigning = hasReleaseKeys && releaseStoreFile?.exists() == true
    val isCi = !System.getenv("CI").isNullOrBlank()
    val allowDebugSigningFallback = providers
        .gradleProperty("traceball.allowDebugSigningFallback")
        .orNull
        ?.toBooleanStrictOrNull()
        ?: !isCi

    signingConfigs {
        create("release") {
            if (hasCompleteReleaseSigning) {
                keyAlias = keystoreProperties["keyAlias"] as String?
                keyPassword = keystoreProperties["keyPassword"] as String?
                storeFile = releaseStoreFile
                storePassword = keystoreProperties["storePassword"] as String?
            }
        }
    }

    buildTypes {
        release {
            signingConfig = when {
                hasCompleteReleaseSigning -> signingConfigs.getByName("release")
                allowDebugSigningFallback -> {
                    println(
                        "Traceball Android release build: using DEBUG signing fallback " +
                            "for local validation only. Configure keystore.properties for store-ready artifacts."
                    )
                    signingConfigs.getByName("debug")
                }
                else -> throw GradleException(
                    "Missing Android release signing config. Provide android/keystore.properties " +
                        "with a real keystore, or set -Ptraceball.allowDebugSigningFallback=true " +
                        "for local non-store release builds."
                )
            }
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
