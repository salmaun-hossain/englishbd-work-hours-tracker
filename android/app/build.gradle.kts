plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val sampleAdsAppId = "ca-app-pub-3940256099942544~3347511713"
val internalTesting = providers.environmentVariable("WHT_INTERNAL_TESTING").orNull == "true"
val releaseAdsAppId = providers.environmentVariable("WHT_ADMOB_APP_ID").orNull
val uploadFile = providers.environmentVariable("WHT_UPLOAD_KEYSTORE").orNull
val uploadAlias = providers.environmentVariable("WHT_UPLOAD_KEY_ALIAS").orNull
val storePasswordValue = providers.environmentVariable("WHT_UPLOAD_STORE_PASSWORD").orNull
val keyPasswordValue = providers.environmentVariable("WHT_UPLOAD_KEY_PASSWORD").orNull
val hasSigning = listOf(uploadFile, uploadAlias, storePasswordValue, keyPasswordValue).all { !it.isNullOrBlank() }

android {
    namespace = "com.englishbd.workhourstracker"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.englishbd.workhourstracker"
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["admobAppId"] = sampleAdsAppId
        manifestPlaceholders["admobAutoInit"] = "true"
    }

    signingConfigs {
        if (hasSigning) {
            create("upload") {
                storeFile = file(requireNotNull(uploadFile))
                keyAlias = uploadAlias
                storePassword = storePasswordValue
                keyPassword = keyPasswordValue
            }
        }
    }

    buildTypes {
        release {
            isDebuggable = false
            proguardFile("proguard-rules.pro")
            manifestPlaceholders["admobAppId"] = releaseAdsAppId ?: sampleAdsAppId
            manifestPlaceholders["admobAutoInit"] = (!internalTesting).toString()
            if (hasSigning) signingConfig = signingConfigs.getByName("upload")
        }
    }
}

gradle.taskGraph.whenReady {
    if (allTasks.any { it.project == project && it.name in setOf("assembleRelease", "bundleRelease") }) {
        require(hasSigning && file(requireNotNull(uploadFile)).isFile) {
            "Configure the APP-002 upload keystore and signing environment."
        }
        require(internalTesting || (releaseAdsAppId != null && releaseAdsAppId != sampleAdsAppId &&
            Regex("ca-app-pub-[0-9]{16}~[0-9]{10}").matches(releaseAdsAppId))) {
            "Configure a verified APP-002 production AdMob app ID."
        }
    }
}

dependencies {
    implementation("androidx.core:core:1.15.0")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
