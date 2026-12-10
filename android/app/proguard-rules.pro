# Flutter Local Notifications + Gson R8 Full-Mode Rules (CRITICAL!)
# Without TypeToken keep rules, R8 Full Mode strips generic Signature from
# `new TypeToken<NotificationDetails>() {}` and `new TypeToken<ArrayList<NotificationDetails>>() {}`,
# causing `RuntimeException: Missing type parameter.` in Release builds when scheduled alarms fire!
-keep class com.dexterous.** { *; }
-dontwarn sun.misc.**
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keep class * extends com.google.gson.TypeAdapter
-keep class * implements com.google.gson.TypeAdapterFactory
-keep class * implements com.google.gson.JsonSerializer
-keep class * implements com.google.gson.JsonDeserializer
-keepclassmembers,allowobfuscation class * {
  @com.google.gson.annotations.SerializedName <fields>;
}

# Google Sign-In - CRITICAL for Release builds
-keep class com.google.android.gms.** { *; }
-keep class com.google.android.gms.auth.** { *; }
-keep class com.google.android.gms.auth.api.signin.** { *; }
-keepclassmembers class com.google.android.gms.auth.api.signin.** { *; }

# Google Play Services
-keep class com.google.android.gms.common.** { *; }
-keep class com.google.android.gms.tasks.** { *; }

# Pigeon (Flutter <-> Android communication) - CRITICAL
-keep class io.flutter.plugins.googlesignin.** { *; }
-keep class dev.flutter.pigeon.** { *; }
-keep class dev.flutter.pigeon.google_sign_in_android.** { *; }

# Flutter
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.embedding.** { *; }

# Supabase / HTTP
-keep class io.supabase.** { *; }
-keep class okhttp3.** { *; }
-keep class okio.** { *; }

# Keep Kotlin Coroutines (used by many plugins)
-keepclassmembers class kotlinx.coroutines.** { *; }
-dontwarn kotlinx.coroutines.**

# Don't warn about missing optional dependencies
-dontwarn com.google.android.gms.**
-dontwarn com.google.android.play.**
-dontwarn io.flutter.**
-dontwarn okhttp3.**
-dontwarn okio.**

# Keep annotations
-keepattributes *Annotation*
-keepattributes Signature
-keepattributes InnerClasses
-keepattributes EnclosingMethod

# Google Play In-App Update & Play Core
-keep class de.ffuf.in_app_update.** { *; }
-keep class com.google.android.play.core.appupdate.** { *; }
-keep class com.google.android.play.core.install.** { *; }
-dontwarn com.google.android.play.core.**

# Package Info Plus
-keep class dev.fluttercommunity.plus.packageinfo.** { *; }

# Sensors Plus (Conquest Map 2.5D Gyroscope)
-keep class dev.fluttercommunity.plus.sensors.** { *; }

# Plan 12: Native Android Home Screen AppWidget Provider
-keep class com.ahfad.alsahaba.battle.widget.** { *; }

# Opt-In Right-Edge Floating Zikr Capsule Overlay
-keep class com.ahfad.alsahaba.battle.overlay.** { *; }

# Native Notification Alarm Verifier & Diagnostics Helper
-keep class com.ahfad.alsahaba.battle.notifications.** { *; }
