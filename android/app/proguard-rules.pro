# SQLCipher uses JNI-backed native classes. Keep them available when the
# Android release build runs R8 code shrinking.
-keep class net.sqlcipher.** { *; }
-keep class net.zetetic.** { *; }
