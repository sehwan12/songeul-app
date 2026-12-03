import 'package:aiwriting_collection/config/app_config.dart';
import 'package:aiwriting_collection/design_system/app_tokens.dart';
import 'package:flutter/material.dart';

/// 앱에서 제공하는 정책 문서 유형입니다.
enum PolicyDocumentType {
  /// 서비스 이용약관
  termsOfService,

  /// 개인정보처리방침
  privacyPolicy,
}

/// 이용약관 및 개인정보처리방침 원문을 앱 내에서 열람할 수 있는 공용 화면입니다.
///
/// 공식 외부 HTTPS 정책 URL이 아직 연결되지 않았거나 외부 브라우저 실행이 불가한 환경에서도
/// 사용자가 항상 정책 전문을 확인할 수 있도록 폴백(Fallback) 뷰 역할을 수행합니다.
class PolicyDocumentScreen extends StatelessWidget {
  /// 표시할 정책 문서 유형
  final PolicyDocumentType type;

  const PolicyDocumentScreen({super.key, required this.type});

  String get _title => switch (type) {
    PolicyDocumentType.termsOfService => '이용약관',
    PolicyDocumentType.privacyPolicy => '개인정보처리방침',
  };

  List<_PolicySection> get _sections => switch (type) {
    PolicyDocumentType.termsOfService => const [
      _PolicySection(
        heading: '제1조 (목적)',
        body:
            '본 약관은 손글손글(이하 "서비스")이 제공하는 AI 한글 손글씨 학습 및 평가 기능의 이용 조건, '
            '권리·의무 및 책임사항을 규정함을 목적으로 합니다.',
      ),
      _PolicySection(
        heading: '제2조 (회원가입 및 계정 관리)',
        body:
            '이용자는 소셜 로그인(Google, Apple, Kakao) 인증 후 필수 정보를 입력하고 본 약관 및 '
            '개인정보처리방침에 동의함으로써 회원가입을 신청할 수 있습니다. 만 14세 미만 아동의 경우 '
            '개인정보보호법에 따라 법정대리인의 동의가 필요합니다.',
      ),
      _PolicySection(
        heading: '제3조 (서비스 제공 및 변경)',
        body:
            '서비스는 단계별 한글 손글씨 커리큘럼, AI 기반 필기 평가, 연습 문장 생성 및 학습 통계 기능을 제공합니다. '
            '안정적인 서비스 운영을 위해 기능의 일부가 사전 안내 후 변경되거나 점검될 수 있습니다.',
      ),
      _PolicySection(
        heading: '제4조 (이용자의 의무)',
        body:
            '이용자는 타인의 계정이나 개인정보를 도용하거나, 자동화 도구를 이용해 AI 평가·텍스트 생성 API에 '
            '과도한 부하를 유발하는 행위를 해서는 안 됩니다.',
      ),
      _PolicySection(
        heading: '제5조 (계약 해지 및 이용 제한)',
        body:
            '이용자는 언제든지 서비스 탈퇴를 요청할 수 있으며, 관련 법령에 따라 보존이 필요한 경우를 제외하고 '
            '개인정보는 지체 없이 파기됩니다.',
      ),
    ],
    PolicyDocumentType.privacyPolicy => const [
      _PolicySection(
        heading: '1. 수집하는 개인정보 항목',
        body:
            '- 필수 항목: 소셜 로그인 식별자(Firebase UID), 로그인 제공자, 이메일, 닉네임, 생년월일\n'
            '- 선택 항목: 프로필 이미지\n'
            '- 만 14세 미만 아동의 경우 추가 필수 항목: 법정대리인 동의 여부, 법정대리인 성명 및 연락처(이메일 또는 전화번호)\n'
            '- 서비스 이용 과정에서 자동 생성되는 정보: 손글씨 평가 점수, 미션 수행 이력 및 학습 통계',
      ),
      _PolicySection(
        heading: '2. 개인정보의 수집 및 이용 목적',
        body:
            '회원 식별 및 인증, 사용자 유형(아동·성인·외국인)에 맞춘 학습 환경 제공, '
            'AI 한글 손글씨 평가 및 학습 기록 저장, 부정 이용 방지 및 고객 문의를 위해 개인정보를 이용합니다.',
      ),
      _PolicySection(
        heading: '3. 보유 및 이용 기간',
        body:
            '회원 탈퇴 시 또는 수집·이용 목적 달성 시 지체 없이 파기합니다. '
            '단, 관계 법령에 의해 보존 의무가 있는 경우 해당 법령에서 정한 기간 동안 보관합니다.',
      ),
      _PolicySection(
        heading: '4. 만 14세 미만 아동의 개인정보 보호',
        body:
            '만 14세 미만 아동의 개인정보를 수집·이용하는 경우 법정대리인의 동의를 받아 처리하며, '
            '법정대리인은 아동의 개인정보 열람·정정·삭제 및 처리 정지를 요청할 수 있습니다.',
      ),
      _PolicySection(
        heading: '5. 안전성 확보 조치',
        body:
            '모든 네트워크 구간에 HTTPS(TLS) 암호화 통신을 강제하며, 인증 토큰 검증·접근 권한 분리·'
            '릴리스 코드 보호 등 기술적·관리적 보호 조치를 적용하고 있습니다.',
      ),
    ],
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: Text(_title, style: const TextStyle(color: Colors.black)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          children: [
            Text(
              '시행 버전: ${AppConfig.policyVersion}',
              style: const TextStyle(
                fontSize: 12,
                color: Colors.black54,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            for (final section in _sections) ...[
              Text(
                section.heading,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                section.body,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.55,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 18),
            ],
          ],
        ),
      ),
    );
  }
}

class _PolicySection {
  final String heading;
  final String body;

  const _PolicySection({required this.heading, required this.body});
}
