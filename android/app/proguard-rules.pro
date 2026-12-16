# Keep JavascriptInterface methods
-keepclassmembers class com.okey3d.game.MainActivity$AndroidBridge {
    @android.webkit.JavascriptInterface <methods>;
}
