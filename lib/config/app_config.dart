import 'package:flutter/foundation.dart';

/// 앱 전역 환경 설정 및 보안 정책 검증을 담당하는 중앙 설정 클래스입니다.
///
/// 민감하거나 환경별로 달라지는 설정값은 `.env` 에셋 번들링 대신
/// 컴파일 시점 `--dart-define` 인자를 통해 주입합니다.
/// 예시:
/// `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api --dart-define=KAKAO_NATIVE_APP_KEY=...`
class AppConfig {
  // 인스턴스화를 방지하기 위한 private 생성자
  AppConfig._();

  /// 백엔드 API 기본 URL입니다.
  /// 별도 `--dart-define=API_BASE_URL=...` 지정이 없으면 HTTPS 운영 기본값을 사용합니다.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.songeul.app/api',
  );

  /// 끝 슬래시(`/`)가 제거된 정규화 API 기본 URL을 반환합니다.
  static String get normalizedApiBaseUrl => normalizeBaseUrl(apiBaseUrl);

  /// URL 문자열의 앞뒤 공백 및 말미 슬래시(`/`)를 제거해 일관된 형식으로 정규화합니다.
  static String normalizeBaseUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    return trimmed.replaceFirst(RegExp(r'/+$'), '');
  }

  /// 카카오 네이티브 앱 키 (`--dart-define=KAKAO_NATIVE_APP_KEY=...`)
  static const String kakaoNativeAppKey = String.fromEnvironment(
    'KAKAO_NATIVE_APP_KEY',
  );

  /// 카카오 JavaScript 앱 키 (`--dart-define=KAKAO_JAVASCRIPT_APP_KEY=...`)
  static const String kakaoJavaScriptAppKey = String.fromEnvironment(
    'KAKAO_JAVASCRIPT_APP_KEY',
  );

  /// 공식 이용약관 HTTPS URL (`--dart-define=TERMS_OF_SERVICE_URL=https://...`)
  /// 미지정 시 앱 내 정책 문서 화면으로 원문을 제공합니다.
  static const String termsOfServiceUrl = String.fromEnvironment(
    'TERMS_OF_SERVICE_URL',
  );

  /// 공식 개인정보처리방침 HTTPS URL (`--dart-define=PRIVACY_POLICY_URL=https://...`)
  /// 미지정 시 앱 내 정책 문서 화면으로 원문을 제공합니다.
  static const String privacyPolicyUrl = String.fromEnvironment(
    'PRIVACY_POLICY_URL',
  );

  /// 현재 적용 중인 이용약관·개인정보처리방침 버전 식별자입니다.
  static const String policyVersion = String.fromEnvironment(
    'POLICY_VERSION',
    defaultValue: '2026-12-03',
  );

  /// 앱 시작 시 필수 보안 설정(HTTPS 강제 및 정책 URL 형식 등)을 검증합니다.
  ///
  /// 릴리스 빌드에서 평문 HTTP URL이 설정된 경우 [StateError]를 발생시켜
  /// 안전하지 않은 전송 구성을 즉시 차단합니다.
  static void validate() {
    validateApiBaseUrl(apiBaseUrl, isRelease: kReleaseMode);
    if (termsOfServiceUrl.trim().isNotEmpty) {
      validatePolicyUrl(termsOfServiceUrl);
    }
    if (privacyPolicyUrl.trim().isNotEmpty) {
      validatePolicyUrl(privacyPolicyUrl);
    }
  }

  /// 외부 약관·개인정보처리방침 URL이 유효한 HTTPS 주소인지 검증합니다.
  static Uri validatePolicyUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        !uri.hasScheme ||
        uri.host.isEmpty ||
        uri.scheme.toLowerCase() != 'https') {
      throw StateError('정책 문서 URL은 반드시 유효한 HTTPS 주소여야 합니다: $rawUrl');
    }
    return uri;
  }

  /// 전달된 API 기본 URL의 형식과 전송 프로토콜(HTTPS)을 검증하는 재사용 유틸리티입니다.
  ///
  /// - [rawUrl]: 검증할 API 기본 URL 문자열
  /// - [isRelease]: 릴리스 모드 여부 (테스트 시 명시적으로 주입 가능)
  static Uri validateApiBaseUrl(
    String rawUrl, {
    bool isRelease = kReleaseMode,
  }) {
    final trimmed = rawUrl.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        !uri.hasScheme ||
        uri.host.isEmpty ||
        (uri.scheme != 'https' && uri.scheme != 'http')) {
      throw StateError('유효하지 않은 API_BASE_URL 형식입니다: $rawUrl');
    }
    if (isRelease && uri.scheme != 'https') {
      throw StateError('릴리스 빌드에서는 반드시 HTTPS API_BASE_URL을 사용해야 합니다.');
    }
    return uri;
  }
}
