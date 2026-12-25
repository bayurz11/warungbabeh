# Flutter's Gradle plugin supplies the required engine rules. Keep plugin
# registrants that may be discovered through reflection by platform code.
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**
