# Keep Fyle native entrypoints, platform channel, and foreground service safe under R8.
-keep class com.iconicaashu.fyle.MainActivity { *; }
-keep class com.iconicaashu.fyle.FyleNativeChannel { *; }
-keep class com.iconicaashu.fyle.FyleNativeChannel$* { *; }
-keep class com.iconicaashu.fyle.WifiBridgeService { *; }
-keep class com.iconicaashu.fyle.WifiBridgeService$* { *; }

# Flutter engine & platform channel annotations
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# Keep AndroidX FileProvider & Media/Texture playback classes
-keep class androidx.core.content.FileProvider { *; }
-keep class android.media.MediaPlayer { *; }
-keep class android.media.PlaybackParams { *; }
-keep class android.media.MediaMetadataRetriever { *; }
-keep class android.graphics.SurfaceTexture { *; }
-keep class io.flutter.view.TextureRegistry$SurfaceTextureEntry { *; }
