# Keep app entry activity & MethodChannel bridge
-keep class com.teniqs.reweu_partners.MainActivity { *; }

# Keep flutter_local_notifications receivers and models
-keep class com.dexterous.** { *; }

# Keep Firebase Messaging & Crashlytics
-keep class com.google.firebase.messaging.** { *; }
-keep class com.google.firebase.crashlytics.** { *; }

# Keep flutter_secure_storage & Google Tink crypto primitives
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keep class com.google.crypto.tink.** { *; }
-keep class androidx.security.crypto.** { *; }

# Keep AndroidX Biometric / local_auth
-keep class androidx.biometric.** { *; }
-keep class io.flutter.plugins.localauth.** { *; }
