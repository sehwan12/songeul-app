# Flutter 기본 보호 규칙
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# Kakao Flutter SDK 및 네이티브 OAuth/직렬화 클래스 보호
-keep class com.kakao.sdk.** { *; }
-dontwarn com.kakao.sdk.**

# Gson / 직렬화 모델 보호 (Kakao SDK 및 플러그인 응답 파싱용)
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.** { *; }

# Firebase / Google Play Services 인증 클래스 보호
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.auth.** { *; }
-dontwarn com.google.firebase.**

# OkHttp / Retrofit 관련 경고 억제
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn javax.annotation.**
