/// 생년월일 기반 만 14세 미만 아동 판별 및 법정대리인(보호자) 입력 검증 유틸리티입니다.
///
/// 개인정보보호법 제22조의2에 따라 만 14세 미만 아동의 회원가입 시
/// 법정대리인 동의 절차를 일관되게 강제하기 위해 공통 로직을 분리했습니다.
class AgeConsentValidator {
  // 인스턴스화를 방지하기 위한 private 생성자
  AgeConsentValidator._();

  /// 법정대리인 동의가 필요한 기준 만 나이(14세 미만)
  static const int minorAgeThreshold = 14;

  static final RegExp _emailPattern = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );

  static final RegExp _phonePattern = RegExp(r'^0\d{1,2}-?\d{3,4}-?\d{4}$');

  /// 생년월일과 기준 시각([now], 기본값: 현재 로컬 시각)을 바탕으로 정확한 만 나이를 계산합니다.
  static int calculateAge(DateTime birthdate, {DateTime? now}) {
    final reference = (now ?? DateTime.now()).toLocal();
    final localBirth = birthdate.toLocal();

    var age = reference.year - localBirth.year;
    final hasHadBirthdayThisYear =
        reference.month > localBirth.month ||
        (reference.month == localBirth.month && reference.day >= localBirth.day);
    if (!hasHadBirthdayThisYear) {
      age -= 1;
    }
    return age;
  }

  /// 생년월일 기준으로 만 14세 미만 아동인지 여부를 반환합니다.
  static bool isUnderFourteen(DateTime birthdate, {DateTime? now}) {
    return calculateAge(birthdate, now: now) < minorAgeThreshold;
  }

  /// 법정대리인 성명 입력값을 검증합니다.
  static String? validateGuardianName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.length < 2) {
      return '법정대리인 성명을 2자 이상 입력해주세요.';
    }
    return null;
  }

  /// 법정대리인 연락처(이메일 또는 전화번호) 입력값을 검증합니다.
  static String? validateGuardianContact(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return '법정대리인 이메일 또는 연락처를 입력해주세요.';
    }
    final compact = trimmed.replaceAll(' ', '');
    if (_emailPattern.hasMatch(compact) || _phonePattern.hasMatch(compact)) {
      return null;
    }
    return '올바른 이메일 또는 연락처 형식(예: 010-1234-5678)으로 입력해주세요.';
  }
}
