import 'package:aiwriting_collection/config/app_config.dart';
import 'package:aiwriting_collection/screen/policy/policy_document_screen.dart';
import 'package:aiwriting_collection/utils/app_logger.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// 로그인·회원가입 등 여러 화면에서 이용약관 및 개인정보처리방침을 일관되게 열람하기 위한 공용 유틸리티입니다.
///
/// `--dart-define`으로 공식 HTTPS URL이 설정되어 있으면 외부 브라우저로 연결하고,
/// 미설정이거나 외부 브라우저 실행에 실패하면 앱 내 [PolicyDocumentScreen]으로 원문을 표시합니다.
class PolicyLauncher {
  // 인스턴스화를 방지하기 위한 private 생성자
  PolicyLauncher._();

  /// 이용약관 원문을 엽니다.
  static Future<void> openTermsOfService(BuildContext context) {
    return openPolicy(context, PolicyDocumentType.termsOfService);
  }

  /// 개인정보처리방침 원문을 엽니다.
  static Future<void> openPrivacyPolicy(BuildContext context) {
    return openPolicy(context, PolicyDocumentType.privacyPolicy);
  }

  /// 지정된 정책 문서([type])를 공식 HTTPS URL 또는 인앱 화면으로 엽니다.
  static Future<void> openPolicy(
    BuildContext context,
    PolicyDocumentType type,
  ) async {
    final rawUrl = switch (type) {
      PolicyDocumentType.termsOfService => AppConfig.termsOfServiceUrl,
      PolicyDocumentType.privacyPolicy => AppConfig.privacyPolicyUrl,
    };

    if (rawUrl.trim().isNotEmpty) {
      try {
        final uri = AppConfig.validatePolicyUrl(rawUrl);
        final launched = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        if (launched) return;
      } catch (e, st) {
        AppLogger.error(
          '외부 정책 URL 열기 실패 - 인앱 문서 화면으로 폴백합니다.',
          name: 'PolicyLauncher',
          error: e,
          stackTrace: st,
        );
      }
    }

    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PolicyDocumentScreen(type: type)),
    );
  }
}
