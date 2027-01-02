# App-specific ProGuard / R8 rules for hazy_mobile.
#
# Note: Flutter Gradle Plugin automatically includes:
# - proguard-android-optimize.txt
# - flutter_proguard_rules.pro (keeps FlutterPlugin implementations)
# - Plugin consumer rules (jni, jni_flutter, webkit, preference, etc.)

# Flutter embedding & plugins safety
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }
-dontwarn com.google.android.play.core.**

# receive_sharing_intent
-keep class com.kasem.receive_sharing_intent.** { *; }

# webview_flutter JS bridge (@JavascriptInterface)
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}
