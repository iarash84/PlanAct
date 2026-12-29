# Flutter and plugin entry points are discovered by Android/plugin registries.
-keep class io.flutter.** { *; }
-keep class com.iarash.planact.BankSmsReceiver { *; }
-keep class com.dexterous.flutterlocalnotifications.** { *; }

# WorkManager's Room implementation is instantiated reflectively during the
# AndroidX Startup provider, before Flutter starts. R8 must preserve its
# generated no-argument constructor in minified release builds.
-keep class androidx.work.impl.WorkDatabase_Impl { *; }

# Flutter's Android embedding references Play Store deferred-component APIs.
# PlanAct does not use deferred components, so these optional references may be
# absent from the release classpath without preventing R8 optimization.
-dontwarn com.google.android.play.core.**
