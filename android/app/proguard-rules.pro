# ── Flutter ───────────────────────────────────────────────────────────────────
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# ── Firebase (Auth, Firestore, Messaging) ─────────────────────────────────────
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-keepclassmembers class * extends com.google.firebase.firestore.FirestoreOpenHelper { *; }
# Firestore uses reflection for serialization.
-keepclassmembers,allowobfuscation class * {
  @com.google.firebase.firestore.PropertyName <fields>;
  @com.google.firebase.firestore.PropertyName <methods>;
}

# ── Mobile Scanner (zxing) ────────────────────────────────────────────────────
-keep class com.google.zxing.** { *; }
-keep class com.journeyapps.barcodescanner.** { *; }

# ── flutter_local_notifications + timezone ───────────────────────────────────
-keep class com.dexterous.** { *; }
-keep class net.sourceforge.zbar.** { *; }

# ── image_picker / camera ─────────────────────────────────────────────────────
-keep class io.flutter.plugins.imagepicker.** { *; }

# ── Kotlin metadata for reflection (Riverpod uses minimal reflection) ────────
-keepattributes *Annotation*, InnerClasses, Signature, EnclosingMethod
-dontwarn kotlin.**
-dontwarn kotlinx.**

# ── Flutter deferred components (unused — app ships as a single module) ──────
# R8 sees these references in Flutter's embedding but the classes are only
# present if you actually use Play Feature Delivery. Tell R8 to ignore.
-dontwarn com.google.android.play.core.**
-keep class io.flutter.embedding.engine.deferredcomponents.** { *; }

# ── Misc ──────────────────────────────────────────────────────────────────────
# Don't warn on missing classes for optional plugin transitive deps.
-dontwarn org.bouncycastle.**
-dontwarn org.conscrypt.**
-dontwarn org.openjsse.**
