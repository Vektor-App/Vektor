// The same version as in app/android/settings.gradle.kts.
plugins {
    id("com.android.application") version "9.3.1"
}

repositories {
    google()
    mavenCentral()
}

// After a dependency change: app/android/gradlew --project-dir tool/notification_poster
// dependencies --write-locks
dependencyLocking { lockAllConfigurations() }

// As in app/android/build.gradle.kts: the plugin sets the versions of its own tools.
configurations
    .matching { it.name == "androidLintTool" || it.name.startsWith("unified-test-platform-") }
    .configureEach { resolutionStrategy.deactivateDependencyLocking() }

android {
    namespace = "app.vektor.poster"
    compileSdk = 36

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "app.vektor.poster"
        minSdk = 26
        targetSdk = 36
        versionCode = 1
        versionName = "1"
    }
}
