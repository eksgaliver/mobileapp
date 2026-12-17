import java.io.File
import java.security.KeyStore
import java.security.MessageDigest
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Keep local builds working before Firebase config is added. Once
// android/app/google-services.json exists, the same build enables Firebase.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

// Release signing is driven by android/key.properties. The keystore referenced there must
// hold the private key for upload_cert.der (CN=Sinergi Mobile, O=WMPL).
//   storeFile     -> absolute path or path relative to android/app/
//   keyAlias, keyPassword, storePassword -> keystore credentials
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties().apply {
    if (keystorePropertiesFile.exists()) {
        keystorePropertiesFile.inputStream().use { load(it) }
    }
}
val hasReleaseKeystore = keystorePropertiesFile.exists()

// SHA-1 of the upload certificate registered in Play Console (CN=Sinergi Mobile, O=WMPL, C=ID),
// exported as android/keystore/upload_certificate.pem. Play rejects every bundle signed with a
// different key, so `verifyReleaseSigning` compares the keystore against this value.
//
// This is the replacement upload key. The previous key (6E:7E:F3:...:70:A4) is lost, so Play only
// accepts bundles signed with this key after the "request upload key reset" flow is approved.
val expectedUploadKeySha1 = "CB:A3:5D:77:17:B8:5F:AE:5C:76:5B:F8:9E:79:04:3C:37:C5:C3:CF"

// Resolved at configuration time so the verification task never touches `project` while running
// (Gradle 9 forbids execution-time project access under the configuration cache).
val releaseStoreFile: File? = keystoreProperties.getProperty("storeFile")?.takeIf { it.isNotBlank() }?.let { file(it) }

fun signerSha1Of(store: File, storePassword: String, keyAlias: String): String {
    // KeyStore.getInstance(File, char[]) auto-detects the store type, so JKS and PKCS12 both work.
    val keyStore = KeyStore.getInstance(store, storePassword.toCharArray())
    val cert = keyStore.getCertificate(keyAlias)
        ?: throw GradleException("Alias \"$keyAlias\" not found in ${store.name}.")
    return MessageDigest.getInstance("SHA-1")
        .digest(cert.encoded)
        .joinToString(":") { "%02X".format(it.toInt() and 0xFF) }
}

android {
    namespace = "com.stars.raihanrivana"
    // Pinned to 37 instead of flutter.compileSdkVersion: flutter_local_notifications
    // and androidx.core 1.19 both fail :app:checkDebugAarMetadata below API 37.
    // targetSdk stays on the Flutter value so runtime behaviour is unchanged.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    sourceSets {
        getByName("main") {
            // Bulk filler used only to reach the required release bundle size.
            // Delete this block together with android/app/filler/ to shrink again.
            assets.srcDir("filler")
        }
    }

    defaultConfig {
        applicationId = "com.stars.raihanrivana"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        multiDexEnabled = true
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (hasReleaseKeystore) {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            // Falls back to the debug key so `flutter run --release` still works before a
            // keystore is configured. `bundleRelease` is gated by verifyReleaseSigning below,
            // so a store build can no longer slip out signed with the debug key.
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // Play in-app update: sumber kebenaran "ada versi lebih baru?" adalah
    // Play Store itu sendiri (tanpa scraping halaman store). Hanya berfungsi
    // untuk build yang dipasang lewat Play; sisi Dart menangani fallback.
    implementation("com.google.android.play:app-update-ktx:2.1.0")
}

tasks.register("verifyReleaseSigning") {
    group = "verification"
    description = "Fails unless key.properties points at the upload key Play Console expects."

    doLast {
        val required = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
        val missing = required.filter { keystoreProperties.getProperty(it).isNullOrBlank() }
        if (!hasReleaseKeystore || missing.isNotEmpty()) {
            val reason = if (hasReleaseKeystore) {
                "android/key.properties is incomplete, missing: ${missing.joinToString()}"
            } else {
                "android/key.properties does not exist"
            }
            throw GradleException(
                "Release signing is not configured ($reason). This bundle would be signed with the " +
                    "debug key and Play Console would reject it. Copy android/key.properties.example to " +
                    "android/key.properties and point storeFile at the keystore holding the private key " +
                    "for android/upload_cert.der (expected SHA1 $expectedUploadKeySha1)."
            )
        }

        val store = releaseStoreFile
        if (store == null || !store.exists()) {
            throw GradleException(
                "key.properties storeFile does not exist: ${store ?: "(blank)"}. Paths are resolved " +
                    "relative to android/app/ unless absolute."
            )
        }

        val actual = signerSha1Of(
            store = store,
            storePassword = keystoreProperties.getProperty("storePassword"),
            keyAlias = keystoreProperties.getProperty("keyAlias")
        )
        if (!actual.equals(expectedUploadKeySha1, ignoreCase = true)) {
            throw GradleException(
                "Wrong upload key: this keystore signs with SHA1 $actual, but Play Console expects " +
                    "$expectedUploadKeySha1. Fix storeFile/keyAlias in android/key.properties, or request " +
                    "an upload key reset in Play Console if that keystore is lost."
            )
        }

        logger.lifecycle("Upload key verified: SHA1 $actual")
    }
}

// Only the Play artifact is gated; `flutter run --release` keeps working with the debug key.
tasks.matching { it.name == "bundleRelease" }.configureEach {
    dependsOn(tasks.named("verifyReleaseSigning"))
}