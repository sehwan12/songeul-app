import 'dart:convert';
import 'dart:io';
import 'package:aiwriting_collection/config/app_config.dart';
import 'package:aiwriting_collection/design_system/app_layout.dart';
import 'package:aiwriting_collection/design_system/app_tokens.dart';
import 'package:aiwriting_collection/model/common/image_utils.dart';
import 'package:aiwriting_collection/model/common/type_enum.dart';
import 'package:aiwriting_collection/model/provider/language_provider.dart';
import 'package:aiwriting_collection/utils/age_consent_validator.dart';
import 'package:aiwriting_collection/utils/app_logger.dart';
import 'package:aiwriting_collection/utils/policy_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../api.dart';
import '../../model/provider/login_status.dart';

class SignScreen extends StatefulWidget {
  // ✅ 디버그 프리뷰·테스트용(선택): 릴리즈 빌드에는 영향 없음
  final String? debugEmail;
  final String? debugProvider;
  final DateTime? debugBirthdate;
  final bool useMockApi;

  const SignScreen({
    super.key,
    this.debugEmail,
    this.debugProvider,
    this.debugBirthdate,
    this.useMockApi = false,
  });
  @override
  State<SignScreen> createState() => _SignScreenState();
}

class _SignScreenState extends State<SignScreen> {
  bool _isLoading = false;
  final api = Api();
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _nicknameController = TextEditingController();
  final TextEditingController _guardianNameController = TextEditingController();
  final TextEditingController _guardianContactController =
      TextEditingController();
  final _dateFmt = DateFormat('yyyy.MM.dd'); // 2000.01.01 형식
  DateTime? _birthdate;
  File? _profileImage;
  String _provider = '';

  // 필수 약관 및 만 14세 미만 법정대리인 동의 상태
  bool _agreedToTerms = false;
  bool _agreedToPrivacy = false;
  bool _agreedByGuardian = false;

  /// 선택된 생년월일 기준으로 만 14세 미만 아동(법정대리인 동의 대상)인지 여부입니다.
  bool get _requiresGuardianConsent =>
      _birthdate != null && AgeConsentValidator.isUnderFourteen(_birthdate!);

  /// 필수 약관 및 조건부 법정대리인 동의가 모두 충족되었는지 여부를 반환합니다.
  bool get _hasRequiredConsents =>
      _agreedToTerms &&
      _agreedToPrivacy &&
      (!_requiresGuardianConsent || _agreedByGuardian);
  InputDecoration _deco(String label) => InputDecoration(
    labelText: label,
    filled: true,
    fillColor: Colors.white, // 흰 배경
    labelStyle: const TextStyle(color: Color(0xFF757575)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFE5E5E5)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFE5E5E5)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(
        color: Color(0xFFB6E388),
        width: 2,
      ), // 파스텔 초록 포커스
    ),
  );

  @override
  void initState() {
    super.initState();
    if (kDebugMode && widget.debugBirthdate != null) {
      _birthdate = widget.debugBirthdate;
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _nicknameController.dispose();
    _guardianNameController.dispose();
    _guardianContactController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // ✅ 디버그 프리뷰: 라우트/Firebase 대신 미리 주입한 값 사용
    if (kDebugMode &&
        (widget.debugEmail != null || widget.debugProvider != null)) {
      _provider = widget.debugProvider ?? _provider;
      final overrideEmail = widget.debugEmail ?? '';
      if (_emailController.text != overrideEmail) {
        _emailController.text = overrideEmail;
      }
      AppLogger.debug(
        '회원가입 디버그 프리뷰 초기화 (provider=$_provider)',
        name: 'SignScreen',
      );
      return; // 아래 실제 라우트/Firebase 분기 생략
    }

    final routeArgs = ModalRoute.of(context)?.settings.arguments;
    String? routeProvider;
    String? routeEmail;
    if (routeArgs is Map<String, dynamic>) {
      routeProvider = routeArgs['provider'] as String?;
      routeEmail = routeArgs['email'] as String?;
    } else if (routeArgs is String) {
      routeProvider = routeArgs;
    } else {
      routeProvider = context.read<LoginStatus>().lastProvider;
    }
    _provider = routeProvider ?? '';

    // 이메일은: 라우트에서 온 값 우선, 없으면 FirebaseAuth의 현재 사용자 이메일로 채움
    final firebaseEmail = FirebaseAuth.instance.currentUser?.email;
    final effectiveEmail =
        (routeEmail != null && routeEmail.trim().isNotEmpty)
            ? routeEmail
            : (firebaseEmail ?? '');
    if (_emailController.text != effectiveEmail) {
      _emailController.text = effectiveEmail;
    }

    AppLogger.debug('회원가입 화면 초기화 (provider=$_provider)', name: 'SignScreen');
  }

  @override
  Widget build(BuildContext context) {
    final orientation = MediaQuery.of(context).orientation;
    if (orientation == Orientation.portrait) {
      return _buildPortrait(context);
    } else {
      return _buildLandscape(context);
    }
  }

  Widget _buildPortrait(BuildContext context) {
    final Size screenSize = MediaQuery.of(context).size;
    final double scale = AppLayout.scaleForExtent(
      screenSize.width,
      AppLayout.portraitReferenceWidth,
    );
    final double horizontalPadding = 16 * scale;
    final double verticalSpacingLarge = 24 * scale;
    final double verticalSpacing = 16 * scale;

    final TextStyle textStyle = TextStyle(
      color: Colors.black,
      fontSize: 14 * scale,
    );
    final TextStyle buttonTextStyle = TextStyle(
      color: Colors.black,
      fontSize: 16 * scale,
    );

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: Text(
          '회원가입',
          style: TextStyle(color: Colors.black, fontSize: 20 * scale),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.black),
      ),
      body: _buildBody(
        context,
        scale,
        textStyle,
        buttonTextStyle,
        horizontalPadding,
        verticalSpacing,
        verticalSpacingLarge,
      ),
    );
  }

  Widget _buildLandscape(BuildContext context) {
    final Size screenSize = MediaQuery.of(context).size;
    final double scale = AppLayout.scaleForExtent(
      screenSize.height,
      AppLayout.portraitReferenceWidth,
    );
    final double horizontalPadding = 16 * scale;
    final double verticalSpacingLarge = 24 * scale;
    final double verticalSpacing = 16 * scale;

    final TextStyle textStyle = TextStyle(
      color: Colors.black,
      fontSize: 16 * scale,
    );
    final TextStyle buttonTextStyle = TextStyle(
      color: Colors.black,
      fontSize: 18 * scale,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '회원가입',
          style: TextStyle(color: Colors.black, fontSize: 20 * scale),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.black),
      ),
      body: _buildBody(
        context,
        scale,
        textStyle,
        buttonTextStyle,
        horizontalPadding,
        verticalSpacing,
        verticalSpacingLarge,
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    double scale,
    TextStyle textStyle,
    TextStyle buttonTextStyle,
    double horizontalPadding,
    double verticalSpacing,
    double verticalSpacingLarge,
  ) {
    final bool hasEmail = _emailController.text.isNotEmpty;

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: verticalSpacingLarge),
            // Profile image picker
            _buildProfilePicker(),
            SizedBox(height: verticalSpacingLarge),
            // Email field (read-only)
            Padding(
              padding: EdgeInsets.only(bottom: verticalSpacing),
              child: TextFormField(
                controller: _emailController,
                style: textStyle,
                decoration: _deco('Email'),
                readOnly: hasEmail,
                enabled: !hasEmail,
              ),
            ),
            // Nickname field
            Padding(
              padding: EdgeInsets.only(bottom: verticalSpacing),
              child: TextFormField(
                controller: _nicknameController,
                style: textStyle,
                decoration: _deco('Nickname'),
                validator: (v) => v == null || v.isEmpty ? '닉네임을 입력하세요' : null,
              ),
            ),
            // Birthdate picker
            Padding(
              padding: EdgeInsets.only(bottom: verticalSpacing),
              child: _buildBirthdateBox(),
            ),
            // 필수 이용약관·개인정보처리방침 및 만 14세 미만 법정대리인 동의 영역
            Padding(
              padding: EdgeInsets.only(bottom: verticalSpacingLarge),
              child: _buildConsentSection(textStyle),
            ),
            _buildPrimaryButton(
              onPressed:
                  _isLoading
                      ? null
                      : () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final navigator = Navigator.of(context);
                        final loginStatus = context.read<LoginStatus>();
                        final languageProvider =
                            context.read<LanguageProvider>();

                        void showNotice(String message) {
                          messenger
                            ..hideCurrentSnackBar()
                            ..showSnackBar(SnackBar(content: Text(message)));
                        }

                        // 1) 필수 약관 및 만 14세 미만 법정대리인 동의 여부 선검증
                        if (!_agreedToTerms || !_agreedToPrivacy) {
                          showNotice('필수 이용약관 및 개인정보처리방침에 동의해주세요.');
                          return;
                        }
                        if (_birthdate == null) {
                          showNotice('생년월일을 선택해주세요.');
                          return;
                        }
                        if (_requiresGuardianConsent && !_agreedByGuardian) {
                          showNotice('만 14세 미만 아동은 법정대리인 동의가 필요합니다.');
                          return;
                        }
                        if (!_formKey.currentState!.validate() ||
                            !_hasRequiredConsents) {
                          showNotice('입력값을 확인해주세요.');
                          return;
                        }

                        setState(() => _isLoading = true);
                        try {
                          if (kDebugMode && widget.useMockApi) {
                            await Future.delayed(
                              const Duration(milliseconds: 300),
                            );
                            if (!mounted) return;
                            AppLogger.debug(
                              '회원가입 디버그 프리뷰 완료 (mock, provider=$_provider)',
                              name: 'SignScreen',
                            );
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text('디버그 프리뷰: 회원가입 성공(모의)'),
                              ),
                            );
                            navigator.pushReplacementNamed('/home');
                            return;
                          }

                          final currentUser = FirebaseAuth.instance.currentUser;
                          if (currentUser == null) {
                            throw Exception('인증된 사용자 세션이 없습니다.');
                          }

                          // 강제 갱신된 최신 Firebase ID 토큰 반환값을 직접 사용합니다.
                          final freshIdToken = await currentUser.getIdToken(
                            true,
                          );
                          if (!mounted) return;
                          if (freshIdToken == null || freshIdToken.isEmpty) {
                            throw Exception('인증 토큰 갱신에 실패했습니다.');
                          }

                          _provider = loginStatus.lastProvider ?? _provider;

                          // 서버 정책(최대 5MB, JPEG/PNG/WEBP)에 맞추어 512px JPEG로 사전 변환합니다.
                          Uint8List? resizedProfileBytes;
                          if (_profileImage != null) {
                            final rawImageBytes =
                                await _profileImage!.readAsBytes();
                            resizedProfileBytes =
                                await resizeProfileImageBytes(rawImageBytes);
                          }

                          final payload = <String, dynamic>{
                            'id_token': freshIdToken,
                            'provider': _provider,
                            'email': _emailController.text.trim(),
                            'nickname': _nicknameController.text.trim(),
                            'birthdate': _birthdate!.toIso8601String(),
                            if (resizedProfileBytes != null)
                              'fileBytes': resizedProfileBytes
                            else
                              'filePath': _profileImage?.path,
                            'terms_agreed': _agreedToTerms,
                            'privacy_agreed': _agreedToPrivacy,
                            'policy_version': AppConfig.policyVersion,
                            'agreed_at': DateTime.now().toUtc().toIso8601String(),
                            'is_under_14': _requiresGuardianConsent,
                            if (_requiresGuardianConsent) ...{
                              'guardian_consent': _agreedByGuardian,
                              'guardian_name':
                                  _guardianNameController.text.trim(),
                              'guardian_contact':
                                  _guardianContactController.text.trim(),
                            },
                          };

                          final res = await api.signup(payload);
                          if (res.statusCode != 200 && res.statusCode != 201) {
                            throw Exception('회원가입 요청 실패 (${res.statusCode})');
                          }

                          // 회원가입 응답의 JWT 및 사용자 정보를 세션에 반영합니다.
                          var sessionApplied = false;
                          if (res.bodyBytes.isNotEmpty) {
                            final decoded = jsonDecode(
                              utf8.decode(res.bodyBytes),
                            );
                            if (decoded is Map<String, dynamic>) {
                              sessionApplied = loginStatus.applyAuthResponse(
                                body: decoded,
                                uid: currentUser.uid,
                                email: _emailController.text.trim(),
                              );
                            }
                          }

                          // 서버가 회원가입 응답에 JWT를 포함하지 않은 경우 로그인 API로 세션을 확정합니다.
                          if (!sessionApplied) {
                            final loginRes = await api.login(freshIdToken);
                            if (loginRes.statusCode != 200) {
                              throw Exception(
                                '회원가입 후 세션 동기화 실패 (${loginRes.statusCode})',
                              );
                            }
                            final loginDecoded = jsonDecode(
                              utf8.decode(loginRes.bodyBytes),
                            );
                            if (loginDecoded is! Map<String, dynamic> ||
                                !loginStatus.applyAuthResponse(
                                  body: loginDecoded,
                                  uid: currentUser.uid,
                                  email: _emailController.text.trim(),
                                )) {
                              throw Exception('회원가입 후 세션 정보 파싱에 실패했습니다.');
                            }
                          }

                          // 설정된 사용자 유형에 맞춰 앱 언어를 동기화합니다.
                          if (loginStatus.userType == UserType.FOREIGN) {
                            languageProvider.changeLanguage(const Locale('en'));
                          } else {
                            languageProvider.changeLanguage(const Locale('ko'));
                          }

                          if (!mounted) return;
                          AppLogger.debug(
                            '회원가입 및 세션 동기화 완료',
                            name: 'SignScreen',
                          );
                          navigator.pushReplacementNamed('/home');
                        } catch (e, st) {
                          AppLogger.error(
                            '회원가입 처리 실패',
                            name: 'SignScreen',
                            error: e,
                            stackTrace: st,
                          );
                          await loginStatus.logout();
                          if (!mounted) return;
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text('회원가입에 실패했습니다. 잠시 후 다시 시도해주세요.'),
                            ),
                          );
                        } finally {
                          if (mounted) setState(() => _isLoading = false);
                        }
                      },
              isLoading: _isLoading,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfilePicker() {
    return Center(
      child: GestureDetector(
        onTap: () async {
          final XFile? file = await ImagePicker().pickImage(
            source: ImageSource.gallery,
          );
          if (file != null) setState(() => _profileImage = File(file.path));
        },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // 본체: 파스텔 원형 + 보더 + 그림자
            Container(
              width: 108,
              height: 108,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFEAF7DB), // 연초록 배경
                border: Border.all(color: Color(0xFFE5E5E5)),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 10,
                    offset: Offset(0, 3),
                  ),
                ],
                image:
                    _profileImage != null
                        ? DecorationImage(
                          image: FileImage(_profileImage!),
                          fit: BoxFit.cover,
                        )
                        : null,
              ),
              child:
                  _profileImage == null
                      ? const Icon(
                        Icons.camera_alt,
                        size: 32,
                        color: Color(0xFF4A4A4A),
                      )
                      : null,
            ),

            // 우하단 작은 편집 배지 (카메라 아이콘)
            Positioned(
              right: -4,
              bottom: -4,
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: Color(0xFFE5E5E5)),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.edit,
                  size: 18,
                  color: Color(0xFF7BB661),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBirthdateBox() {
    final label =
        _birthdate == null
            ? '생년월일을 선택해주세요'
            : '생년월일: ${_dateFmt.format(_birthdate!.toLocal())}';

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final date = await showDatePicker(
          context: context,
          initialDate: _birthdate ?? DateTime(2000, 1, 1),
          firstDate: DateTime(1900, 1, 1),
          lastDate: DateTime.now(),
          locale: const Locale('ko'),
          helpText: '생년월일 선택',
          cancelText: '취소',
          confirmText: '확인',
          builder: (context, child) {
            final scheme = ColorScheme.fromSeed(
              seedColor: const Color(0xFF7BB661),
            );
            return Theme(
              data: Theme.of(context).copyWith(
                colorScheme: scheme,
                datePickerTheme: const DatePickerThemeData(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(16)),
                  ),
                  headerHeadlineStyle: TextStyle(fontWeight: FontWeight.w700),
                  headerHelpStyle: TextStyle(fontWeight: FontWeight.w500),
                  elevation: 2,
                ),
              ),
              child: child!,
            );
          },
        );
        if (date != null) {
          setState(() {
            _birthdate = date;
            if (!AgeConsentValidator.isUnderFourteen(date)) {
              _agreedByGuardian = false;
              _guardianNameController.clear();
              _guardianContactController.clear();
            }
          });
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E5E5), width: 1.2),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_month, color: Color(0xFF7BB661)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontSize: 16, color: Color(0xFF333333)),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Color(0xFFBDBDBD),
            ),
          ],
        ),
      ),
    );
  }

  /// 필수 약관·개인정보처리방침 동의 및 만 14세 미만 아동 법정대리인 동의 섹션을 구성합니다.
  Widget _buildConsentSection(TextStyle textStyle) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E5E5), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildConsentRow(
            key: const Key('terms_consent_checkbox'),
            value: _agreedToTerms,
            label: '[필수] 이용약관 동의',
            onChanged: (v) => setState(() => _agreedToTerms = v ?? false),
            onViewPolicy: () => PolicyLauncher.openTermsOfService(context),
          ),
          _buildConsentRow(
            key: const Key('privacy_consent_checkbox'),
            value: _agreedToPrivacy,
            label: '[필수] 개인정보처리방침 동의',
            onChanged: (v) => setState(() => _agreedToPrivacy = v ?? false),
            onViewPolicy: () => PolicyLauncher.openPrivacyPolicy(context),
          ),
          if (_requiresGuardianConsent) ...[
            const Divider(height: 20),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF4FAEC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFB6E388)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '만 14세 미만 아동은 법정대리인(보호자) 동의가 필요합니다.',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF2E5A1C),
                    ),
                  ),
                  const SizedBox(height: 6),
                  _buildConsentRow(
                    key: const Key('guardian_consent_checkbox'),
                    value: _agreedByGuardian,
                    label: '[필수] 법정대리인(보호자) 동의 확인',
                    onChanged:
                        (v) => setState(() => _agreedByGuardian = v ?? false),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    key: const Key('guardian_name_field'),
                    controller: _guardianNameController,
                    style: textStyle,
                    decoration: _deco('법정대리인 성명'),
                    validator:
                        (v) =>
                            _requiresGuardianConsent
                                ? AgeConsentValidator.validateGuardianName(v)
                                : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    key: const Key('guardian_contact_field'),
                    controller: _guardianContactController,
                    style: textStyle,
                    decoration: _deco('법정대리인 이메일 또는 연락처'),
                    validator:
                        (v) =>
                            _requiresGuardianConsent
                                ? AgeConsentValidator.validateGuardianContact(v)
                                : null,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 개별 약관/동의 체크박스 행을 생성하는 공용 헬퍼 위젯입니다.
  Widget _buildConsentRow({
    required Key key,
    required bool value,
    required String label,
    required ValueChanged<bool?> onChanged,
    VoidCallback? onViewPolicy,
  }) {
    return Row(
      children: [
        Checkbox(
          key: key,
          value: value,
          activeColor: const Color(0xFF7BB661),
          onChanged: onChanged,
        ),
        Expanded(
          child: GestureDetector(
            onTap: () => onChanged(!value),
            child: Text(
              label,
              style: const TextStyle(fontSize: 13.5, color: Colors.black87),
            ),
          ),
        ),
        if (onViewPolicy != null)
          TextButton(
            onPressed: onViewPolicy,
            child: const Text(
              '보기',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF466437),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPrimaryButton({
    required VoidCallback? onPressed,
    required bool isLoading,
  }) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary, // 파스텔 그린
        foregroundColor: Colors.black,
        minimumSize: const Size(double.infinity, 56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 1,
      ),
      child:
          isLoading
              ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: Colors.white,
                ),
              )
              : const Text(
                '회원가입 완료',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
    );
  }
}
