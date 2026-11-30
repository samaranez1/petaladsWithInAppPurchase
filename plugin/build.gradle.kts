import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.library")
    id("org.jetbrains.kotlin.android")
}

val pluginName = "GodotPetal"
val pluginPackageName = "com.godotengine.plugin.android.petal"

android {
    namespace = pluginPackageName
    compileSdk = 36

    buildFeatures {
        buildConfig = true
    }

    defaultConfig {
        minSdk = 24
        manifestPlaceholders["godotPluginName"] = pluginName
        manifestPlaceholders["godotPluginPackageName"] = pluginPackageName
        buildConfigField("String", "GODOT_PLUGIN_NAME", "\"${pluginName}\"")
        consumerProguardFiles("proguard-rules.pro")
        setProperty("archivesBaseName", pluginName)
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlin {
        compilerOptions {
            jvmTarget.set(JvmTarget.JVM_17)
        }
    }
}

dependencies {
    implementation("org.godotengine:godot:4.7.2.stable")
    implementation("com.huawei.hms:ads-prime:3.4.91.300")
    implementation("com.huawei.hms:iap:6.13.0.300")
    implementation("com.huawei.agconnect:agconnect-core:1.9.6.300")
}

val copyDebugAARToAddons by tasks.registering(Copy::class) {
    dependsOn(tasks.named("bundleDebugAar"))
    from("build/outputs/aar")
    include("$pluginName-debug.aar")
    into("addons/$pluginName/bin/debug")
}

val copyReleaseAARToAddons by tasks.registering(Copy::class) {
    dependsOn(tasks.named("bundleReleaseAar"))
    from("build/outputs/aar")
    include("$pluginName-release.aar")
    into("addons/$pluginName/bin/release")
}

val cleanDemoAddons by tasks.registering(Delete::class) {
    delete("demo/addons/$pluginName")
}

val copyAddonsToDemo by tasks.registering(Copy::class) {
    dependsOn(cleanDemoAddons, copyDebugAARToAddons, copyReleaseAARToAddons)
    from("addons/$pluginName")
    into("demo/addons/$pluginName")
}

tasks.named("assemble").configure {
    finalizedBy(copyAddonsToDemo)
}

tasks.named<Delete>("clean").configure {
    dependsOn(cleanDemoAddons)
}
