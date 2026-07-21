# Keep cryptography classes
-keep class com.google.crypto.tink.** { *; }
-keep class com.google.errorprone.annotations.** { *; }
-keep class javax.annotation.** { *; }
-keep class javax.annotation.concurrent.** { *; }

# Keep flutter_secure_storage classes
-keep class com.it_nomads.fluttersecurestorage.** { *; }

# Standard Flutter rules
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.**  { *; }
-keep class io.flutter.plugins.**  { *; }

# Keep Google Play Core classes
-keep class com.google.android.play.core.** { *; }
-keep class com.google.android.gms.** { *; }

# Keep Google annotations
-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**
-dontwarn com.google.android.play.core.**
-dontwarn com.google.api.client.http.**
-dontwarn com.google.android.gms.**

# Keep all public classes and members
-keep,allowobfuscation,allowshrinking class com.google.crypto.tink.**
-keep,allowobfuscation,allowshrinking class com.google.errorprone.annotations.**
-keep,allowobfuscation,allowshrinking class com.google.android.play.core.**
