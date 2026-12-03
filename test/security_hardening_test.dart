import 'dart:convert';
import 'package:aiwriting_collection/api.dart';
import 'package:aiwriting_collection/config/app_config.dart';
import 'package:aiwriting_collection/generated/app_localizations.dart';
import 'package:aiwriting_collection/model/common/type_enum.dart';
import 'package:aiwriting_collection/model/provider/data_provider.dart';
import 'package:aiwriting_collection/model/provider/language_provider.dart';
import 'package:aiwriting_collection/model/provider/login_status.dart';
import 'package:aiwriting_collection/screen/auth/login_screen.dart';
import 'package:aiwriting_collection/screen/auth/sign_screen.dart';
import 'package:aiwriting_collection/utils/age_consent_validator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

void main() {
  setUp(() {
    Api.resetForTesting();
  });

  group('PF-003: AppConfig HTTPS 검증', () {
    test('릴리스 모드에서는 HTTP API_BASE_URL을 거부한다', () {
      expect(
        () => AppConfig.validateApiBaseUrl(
          'http://example.com/api',
          isRelease: true,
        ),
        throwsStateError,
      );
    });

    test('릴리스 모드에서 유효한 HTTPS API_BASE_URL을 허용한다', () {
      expect(
        () => AppConfig.validateApiBaseUrl(
          'https://api.songeul.app/api/',
          isRelease: true,
        ),
        returnsNormally,
      );
    });

    test('유효하지 않은 스킴이나 빈 호스트를 거부한다', () {
      expect(
        () => AppConfig.validateApiBaseUrl(
          'ftp://api.songeul.app/api',
          isRelease: false,
        ),
        throwsStateError,
      );
      expect(
        () => AppConfig.validateApiBaseUrl(
          'not-a-url',
          isRelease: false,
        ),
        throwsStateError,
      );
    });
  });

  group('PF-006: 인증·세션·게스트·로그아웃 흐름 검증', () {
    test('빈 문자열 또는 공백 JWT 설정 시 Authorization 헤더를 전송하지 않는다', () async {
      final capturedHeaders = <Map<String, String>>[];
      final mockClient = MockClient((request) async {
        capturedHeaders.add(Map<String, String>.from(request.headers));
        return http.Response('[]', 200);
      });

      final api = Api(
        client: mockClient,
        baseUrl: 'https://api.songeul.app/api',
      );
      api.setJwt('   ');
      expect(api.jwt, isNull);

      await api.getStepList();
      expect(capturedHeaders, hasLength(1));
      expect(capturedHeaders.first.containsKey('Authorization'), isFalse);

      api.setJwt('valid-jwt-token');
      await api.getStepList();
      expect(
        capturedHeaders.last['Authorization'],
        equals('Bearer valid-jwt-token'),
      );

      api.clearJwt();
      expect(api.jwt, isNull);
    });

    test('익명 게스트 모드는 실계정 식별자 없이 로컬 체험 상태만 설정한다', () {
      final api = Api(
        client: MockClient((_) async => http.Response('{}', 200)),
        baseUrl: 'https://api.songeul.app/api',
      );
      final loginStatus = LoginStatus(api: api);
      loginStatus.setUser(
        userId: 10,
        uid: 'real-firebase-uid',
        jwt: 'real-jwt',
        email: 'user@example.com',
        userType: UserType.ADULT,
      );

      loginStatus.loginAsGuest();

      expect(loginStatus.isLoggedIn, isTrue);
      expect(loginStatus.isGuest, isTrue);
      expect(loginStatus.userId, isNull);
      expect(loginStatus.jwt, isNull);
      expect(loginStatus.email, isNull);
      expect(loginStatus.uid, equals('guest'));
      expect(api.jwt, isNull);
    });

    test('applyAuthResponse는 필수 필드를 검증하고 세션을 일관되게 설정한다', () {
      final api = Api(
        client: MockClient((_) async => http.Response('{}', 200)),
        baseUrl: 'https://api.songeul.app/api',
      );
      final loginStatus = LoginStatus(api: api);

      final invalid = loginStatus.applyAuthResponse(
        body: {'user_id': 1, 'jwt': ''},
        uid: 'uid-1',
      );
      expect(invalid, isFalse);
      expect(loginStatus.isLoggedIn, isFalse);

      final valid = loginStatus.applyAuthResponse(
        body: {
          'user_id': 42,
          'jwt': 'issued-jwt',
          'user_type': 'FOREIGN',
        },
        uid: 'uid-42',
        email: 'learner@example.com',
      );
      expect(valid, isTrue);
      expect(loginStatus.isLoggedIn, isTrue);
      expect(loginStatus.isGuest, isFalse);
      expect(loginStatus.userId, equals(42));
      expect(loginStatus.jwt, equals('issued-jwt'));
      expect(loginStatus.userType, equals(UserType.FOREIGN));
      expect(api.jwt, equals('issued-jwt'));
    });

    test('logout은 백엔드 로그아웃 API를 먼저 호출한 뒤 JWT를 null로 초기화한다', () async {
      String? logoutAuthHeader;
      var logoutCalled = false;

      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/auth/logout')) {
          logoutCalled = true;
          logoutAuthHeader = request.headers['Authorization'];
          return http.Response(jsonEncode({'ok': true}), 200);
        }
        return http.Response('{}', 200);
      });

      final api = Api(
        client: mockClient,
        baseUrl: 'https://api.songeul.app/api',
      );
      final loginStatus = LoginStatus(api: api);
      loginStatus.setUser(
        userId: 7,
        uid: 'uid-7',
        jwt: 'session-jwt-7',
        email: 'user7@example.com',
        userType: UserType.CHILD,
      );

      await loginStatus.logout();

      expect(logoutCalled, isTrue);
      expect(logoutAuthHeader, equals('Bearer session-jwt-7'));
      expect(loginStatus.isLoggedIn, isFalse);
      expect(loginStatus.isGuest, isFalse);
      expect(loginStatus.userId, isNull);
      expect(loginStatus.uid, isNull);
      expect(loginStatus.jwt, isNull);
      expect(api.jwt, isNull);
    });
  });

  group('PF-014: 약관·개인정보처리방침 및 만 14세 미만 법정대리인 동의 검증', () {
    test('정책 문서 URL은 HTTPS만 허용한다', () {
      expect(
        () => AppConfig.validatePolicyUrl('https://songeul.app/terms'),
        returnsNormally,
      );
      expect(
        () => AppConfig.validatePolicyUrl('http://songeul.app/terms'),
        throwsStateError,
      );
    });

    test('생년월일 기준으로 만 14세 미만 경계를 정확히 판별한다', () {
      final now = DateTime(2026, 12, 3);
      // 생일 하루 전: 만 13세 -> 법정대리인 동의 필요
      expect(
        AgeConsentValidator.isUnderFourteen(DateTime(2012, 12, 4), now: now),
        isTrue,
      );
      // 생일 당일: 만 14세 -> 법정대리인 동의 불필요
      expect(
        AgeConsentValidator.isUnderFourteen(DateTime(2012, 12, 3), now: now),
        isFalse,
      );
      // 성인
      expect(
        AgeConsentValidator.isUnderFourteen(DateTime(2000, 1, 1), now: now),
        isFalse,
      );
    });

    test('법정대리인 성명과 연락처(이메일/전화번호) 형식을 검증한다', () {
      expect(AgeConsentValidator.validateGuardianName('홍길동'), isNull);
      expect(AgeConsentValidator.validateGuardianName('김'), isNotNull);

      expect(
        AgeConsentValidator.validateGuardianContact('parent@example.com'),
        isNull,
      );
      expect(
        AgeConsentValidator.validateGuardianContact('010-1234-5678'),
        isNull,
      );
      expect(
        AgeConsentValidator.validateGuardianContact('invalid-contact'),
        isNotNull,
      );
    });

    test('Api.signup은 약관 및 법정대리인 동의 메타데이터를 멀티파트 필드로 전송한다', () async {
      String capturedBody = '';
      final mockClient = MockClient((request) async {
        capturedBody = request.body;
        return http.Response(jsonEncode({'ok': true}), 200);
      });

      final api = Api(
        client: mockClient,
        baseUrl: 'https://api.songeul.app/api',
      );
      await api.signup({
        'id_token': 'token-123',
        'provider': 'GOOGLE',
        'email': 'child@example.com',
        'nickname': '손글이',
        'birthdate': DateTime(2015, 5, 5).toIso8601String(),
        'terms_agreed': true,
        'privacy_agreed': true,
        'policy_version': '2026-12-03',
        'agreed_at': '2026-12-03T04:00:00Z',
        'is_under_14': true,
        'guardian_consent': true,
        'guardian_name': '김보호자',
        'guardian_contact': 'guardian@example.com',
      });

      expect(capturedBody, contains('name="terms_agreed"'));
      expect(capturedBody, contains('name="privacy_agreed"'));
      expect(capturedBody, contains('name="policy_version"'));
      expect(capturedBody, contains('2026-12-03'));
      expect(capturedBody, contains('name="guardian_consent"'));
      expect(capturedBody, contains('김보호자'));
      expect(capturedBody, contains('guardian@example.com'));
    });

    testWidgets('LoginScreen에서 이용약관 및 개인정보처리방침 원문 화면을 열 수 있다', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => LoginStatus()),
            ChangeNotifierProvider(create: (_) => LanguageProvider()),
            ChangeNotifierProvider(create: (_) => DataProvider()),
          ],
          child: const MaterialApp(
            locale: Locale('ko'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: LoginScreen(),
          ),
        ),
      );

      final termsButton = find.text('이용약관');
      await tester.ensureVisible(termsButton);
      await tester.tap(termsButton);
      await tester.pumpAndSettle();

      expect(find.text('제1조 (목적)'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      final privacyButton = find.text('개인정보처리방침');
      await tester.ensureVisible(privacyButton);
      await tester.tap(privacyButton);
      await tester.pumpAndSettle();

      expect(find.text('1. 수집하는 개인정보 항목'), findsOneWidget);
    });

    testWidgets('SignScreen은 약관 미동의 및 만 14세 미만 법정대리인 미동의 시 가입을 차단한다', (
      WidgetTester tester,
    ) async {
      final minorBirthdate = DateTime.now().subtract(
        const Duration(days: 365 * 10),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => LoginStatus()),
            ChangeNotifierProvider(create: (_) => LanguageProvider()),
          ],
          child: MaterialApp(
            routes: {
              '/home': (_) => const Scaffold(body: Text('HOME_REACHED')),
            },
            home: SignScreen(
              debugEmail: 'minor@example.com',
              debugProvider: 'GOOGLE',
              debugBirthdate: minorBirthdate,
              useMockApi: true,
            ),
          ),
        ),
      );

      // 만 14세 미만 생년월일이므로 법정대리인 동의 영역이 자동 표시되어야 함
      expect(find.byKey(const Key('guardian_consent_checkbox')), findsOneWidget);

      // 1) 필수 약관 미동의 상태에서 제출 시도 -> 차단
      final submitButton = find.text('회원가입 완료');
      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pumpAndSettle();
      expect(find.text('필수 이용약관 및 개인정보처리방침에 동의해주세요.'), findsOneWidget);
      expect(find.text('HOME_REACHED'), findsNothing);

      // 하단 스낵바를 닫은 뒤 약관 2개만 체크하고 법정대리인 미동의 상태에서 제출 -> 차단
      ScaffoldMessenger.of(
        tester.element(find.byType(SignScreen)),
      ).clearSnackBars();
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('terms_consent_checkbox')));
      await tester.tap(find.byKey(const Key('terms_consent_checkbox')));
      await tester.ensureVisible(
        find.byKey(const Key('privacy_consent_checkbox')),
      );
      await tester.tap(find.byKey(const Key('privacy_consent_checkbox')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pumpAndSettle();
      expect(find.text('만 14세 미만 아동은 법정대리인 동의가 필요합니다.'), findsOneWidget);
      expect(find.text('HOME_REACHED'), findsNothing);
    });
  });
}
