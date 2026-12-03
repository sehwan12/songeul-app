import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';

/// 릴리스 빌드에서의 민감정보 평문 로깅을 원천 차단하기 위한 공용 로거 유틸리티입니다.
///
/// 모든 출력은 [kDebugMode]가 참인 디버그 환경에서만 수행되며,
/// 릴리스/프로파일 빌드에서는 어떠한 로그도 기기 콘솔(`logcat` 등)에 남기지 않습니다.
class AppLogger {
  // 인스턴스화를 방지하기 위한 private 생성자
  AppLogger._();

  /// 디버그 모드에서만 로그를 기록합니다.
  ///
  /// 토큰, 이메일, 생년월일 등 개인정보(PII)나 인증 자격증명은
  /// 디버그 로그에도 포함하지 않도록 호출부에서 유의해야 합니다.
  static void debug(
    String message, {
    String name = 'Songeul',
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (!kDebugMode) return;
    developer.log(
      message,
      name: name,
      error: error,
      stackTrace: stackTrace,
    );
  }

  /// 디버그 모드에서만 오류 로그를 기록합니다.
  ///
  /// 릴리스/프로파일 빌드에서는 스택 트레이스나 예외 세부 정보가 노출되지 않습니다.
  static void error(
    String message, {
    String name = 'Songeul',
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (!kDebugMode) return;
    developer.log(
      message,
      name: name,
      error: error,
      stackTrace: stackTrace,
    );
  }
}
