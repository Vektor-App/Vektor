allprojects {
    repositories {
        google()
        mavenCentral()
    }

    // After a dependency change: ./gradlew :app:dependencies --write-locks
    // It leaves out releaseRuntimeClasspath of kotlin-stdlib-common, without which
    // the release APK does not build: add it to that line by hand.
    dependencyLocking {
        lockAllConfigurations()
        // The Flutter version pins the engine; its set depends on the target platform.
        ignoredDependencies.add("io.flutter:*")
    }

    // patrol brings a vulnerable http4k. Forced here and not by a constraint of the app,
    // because the plugin itself must be compiled against the same version.
    configurations.configureEach { resolutionStrategy.force("org.http4k:http4k-core:6.49.0.0") }

    // Tools of the Android Gradle Plugin (lint, test platform): it sets their versions,
    // with known vulnerabilities, and they are not part of the app.
    configurations
        .matching { it.name == "androidLintTool" || it.name.startsWith("unified-test-platform-") }
        .configureEach { resolutionStrategy.deactivateDependencyLocking() }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
