import java.util.Properties
import java.io.FileInputStream
import java.util.Base64

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Configuración de firma de release cargada desde android/key.properties (NO versionado).
// C21: si el archivo no existe, la compilación de release se detiene (ver más abajo) y
// `flutter run --release` deja de funcionar a propósito en máquinas sin keystore: el
// release ya no cae en la firma de debug. `flutter run` en depuración no cambia. Para
// compilar un release, crear el keystore y el key.properties (ver key.properties.example).
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.example.ulima_plus"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.ulima_plus"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        // Debug COMPARTIDO: keystore versionado (android/app/debug.keystore) para que
        // TODO el equipo firme sus builds debug (flutter run) con el MISMO SHA-1,
        // registrado una sola vez en Firebase (así el chat conecta en cualquier
        // laptop del equipo). Un debug keystore no es secreto (pass "android").
        getByName("debug") {
            storeFile = file("debug.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
        if (hasReleaseKeystore) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = (keystoreProperties["storeFile"] as String?)?.let { file(it) }
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // C21: la versión de publicación solo se firma con la clave de
            // publicación. Sin key.properties no hay respaldo de debug: la tarea
            // preReleaseBuild de más abajo detiene la compilación.
            if (hasReleaseKeystore) signingConfig = signingConfigs.getByName("release")
        }
    }
}

// C21: sin android/key.properties la versión de publicación no se compila.
tasks.configureEach {
    if (name == "preReleaseBuild") {
        doFirst {
            if (!hasReleaseKeystore) {
                throw GradleException(
                    "Falta android/key.properties: la versión de publicación solo se firma " +
                        "con la clave de publicación (C21).",
                )
            }
        }
    }
}

flutter {
    source = "../.."
}

// C26: la versión de publicación solo se compila con una API_BASE_URL https.
// Flutter pasa los --dart-define a Gradle como la propiedad dart-defines (cada
// uno en base64, separados por comas).
val apiBaseUrl: String? = (project.findProperty("dart-defines") as String?)
    ?.split(",")
    ?.map { String(Base64.getDecoder().decode(it)) }
    ?.firstOrNull { it.startsWith("API_BASE_URL=") }
    ?.substringAfter("=")
tasks.configureEach {
    if (name == "preReleaseBuild") {
        doFirst {
            if (apiBaseUrl == null || !apiBaseUrl.startsWith("https://")) {
                throw GradleException(
                    "C26: API_BASE_URL debe usar https en release (recibido: $apiBaseUrl).",
                )
            }
        }
    }
}
