import 'package:aiwriting_collection/config/app_config.dart';
import 'package:aiwriting_collection/design_system/app_theme.dart';
import 'package:aiwriting_collection/api.dart';
import 'package:aiwriting_collection/model/provider/data_provider.dart';
import 'package:aiwriting_collection/model/provider/language_provider.dart';
import 'package:aiwriting_collection/model/common/type_enum.dart';
import 'package:aiwriting_collection/screen/home/home_screen.dart';
import 'package:aiwriting_collection/screen/auth/login_screen.dart';
import 'package:aiwriting_collection/screen/auth/sign_screen.dart';
import 'package:aiwriting_collection/screen/statistics/record_screen.dart';
import 'package:aiwriting_collection/screen/free_study/study_screen.dart';
import 'package:aiwriting_collection/screen/mypage_screen.dart';
import 'package:aiwriting_collection/utils/app_logger.dart';
import 'package:aiwriting_collection/widget/common/bottom_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';
import 'package:provider/provider.dart';
import 'model/provider/login_status.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart'; // kDebugMode
import 'package:aiwriting_collection/generated/app_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 릴리스 환경에서 평문 HTTP 통신이 설정되지 않도록 API 주소 정책을 사전 검증합니다.
  AppConfig.validate();

  // .env 에셋 대신 컴파일 시점 --dart-define으로 주입된 키로 카카오 SDK를 초기화합니다.
  KakaoSdk.init(
    nativeAppKey: AppConfig.kakaoNativeAppKey,
    javaScriptAppKey: AppConfig.kakaoJavaScriptAppKey,
  );
  await Firebase.initializeApp();
  final api = Api();
  // Check existing FirebaseAuth session
  final firebaseUser = FirebaseAuth.instance.currentUser;
  bool initialLoggedIn = false;
  int initialId = 0;
  String? initialUid;
  String? initialJwt;
  UserType? initialUserType;

  if (firebaseUser != null) {
    try {
      final idToken = await firebaseUser.getIdToken();
      if (idToken != null && idToken.isNotEmpty) {
        final res = await api.login(idToken);
        if (res.statusCode == 200) {
          final decoded = jsonDecode(utf8.decode(res.bodyBytes));
          if (decoded is Map<String, dynamic> &&
              decoded['user_id'] is int &&
              decoded['jwt'] is String &&
              (decoded['jwt'] as String).trim().isNotEmpty) {
            initialLoggedIn = true;
            initialId = decoded['user_id'] as int;
            initialUid = firebaseUser.uid;
            initialJwt = (decoded['jwt'] as String).trim();
            if (decoded['user_type'] is String) {
              initialUserType = LoginStatus.parseUserType(
                decoded['user_type'] as String,
              );
            }
          }
        }
      }
    } catch (e, st) {
      // 네트워크 오류 또는 응답 파싱 오류 시 비로그인 상태로 전환합니다.
      initialLoggedIn = false;
      AppLogger.error('자동 로그인 실패', name: 'Main', error: e, stackTrace: st);
    }
  }

  Locale? initialLocale;
  if (initialUserType != null) {
    if (initialUserType == UserType.FOREIGN) {
      initialLocale = const Locale('en');
    } else {
      initialLocale = const Locale('ko');
    }
  }

  // Determine logical screen size in dp
  final physicalSize =
      WidgetsBinding.instance.platformDispatcher.views.first.physicalSize;
  final devicePixelRatio =
      WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;
  final logicalSize = physicalSize / devicePixelRatio;
  final bool isTablet = logicalSize.shortestSide >= 600;

  //태블릿이면 가로모드로 고정
  if (isTablet) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) {
            final loginStatus = LoginStatus();
            if (initialLoggedIn && initialUid != null && initialJwt != null) {
              loginStatus.setUser(
                userId: initialId,
                uid: initialUid,
                jwt: initialJwt,
                userType: initialUserType,
              );
            }
            return loginStatus;
          },
        ),
        ChangeNotifierProvider(
          create: (_) => LanguageProvider(initialLocale: initialLocale),
        ),
        ChangeNotifierProxyProvider<LoginStatus, DataProvider>(
          create: (_) => DataProvider()..loadInitialData(),
          update: (_, loginStatus, dataProvider) {
            if (loginStatus.isLoggedIn && loginStatus.userId != null) {
              dataProvider!.loadMissionRecords(loginStatus.userId!);
            } else {
              // User is logged out, clear their specific data
              dataProvider!.clearUserRecords();
            }
            return dataProvider;
          },
        ),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<LanguageProvider>(
      builder: (context, languageProvider, child) {
        return MaterialApp(
          locale: languageProvider.appLocale,
          title: 'MyPen',
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routes: {
            '/login': (context) => LoginScreen(),
            '/home':
                (context) => DefaultTabController(
                  length: 4,
                  child: Scaffold(
                    body: TabBarView(
                      physics: NeverScrollableScrollPhysics(),
                      children: [
                        HomeScreen(),
                        StudyScreen(),
                        RecordScreen(),
                        MypageScreen(),
                      ],
                    ),
                    bottomNavigationBar: Bottom(),
                  ),
                ),
            '/study': (context) => StudyScreen(),
            '/record': (context) => RecordScreen(),
            '/mypage': (context) => MypageScreen(),
            '/sign': (context) => SignScreen(),
            if (kDebugMode)
              '/sign_preview':
                  (context) => const SignScreen(
                    debugEmail: 'preview_user@example.com',
                    debugProvider: 'google',
                    useMockApi: true, // 서버호출 생략
                  ),
          },
          home: Consumer<LoginStatus>(
            builder: (context, loginStatus, child) {
              return loginStatus.isLoggedIn
                  ? DefaultTabController(
                    length: 4,
                    child: Scaffold(
                      body: TabBarView(
                        physics: NeverScrollableScrollPhysics(),
                        children: [
                          HomeScreen(),
                          StudyScreen(),
                          RecordScreen(),
                          MypageScreen(),
                        ],
                      ),
                      bottomNavigationBar: Bottom(),
                    ),
                  )
                  : LoginScreen();
            },
          ),
          builder: (context, child) {
            return Consumer<LoginStatus>(
              builder: (context, loginStatus, _) {
                return Stack(
                  children: [
                    child!,
                    if (loginStatus.isLoggingOut)
                      const Scaffold(
                        backgroundColor: Colors.black45,
                        body: Center(child: CircularProgressIndicator()),
                      ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}
