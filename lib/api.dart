import 'dart:convert';
import 'dart:io';
import 'package:aiwriting_collection/config/app_config.dart';
import 'package:aiwriting_collection/model/content/mission_record.dart';
import 'package:aiwriting_collection/model/content/practice.dart';
import 'package:aiwriting_collection/model/content/stats.dart';
import 'package:aiwriting_collection/model/content/steps.dart';
import 'package:aiwriting_collection/model/content/user_profile.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

/// 프로필 이미지 최대 허용 크기(5MB, 서버 MAX_PROFILE_IMAGE_BYTES와 일치)
const int maxProfileImageSize = 5 * 1024 * 1024;

/// 백엔드 REST API 통신을 담당하는 싱글톤 클라이언트입니다.
///
/// 기본 서버 주소는 [AppConfig.normalizedApiBaseUrl]을 사용하며,
/// 테스트 또는 별도 환경 주입 시 [baseUrl]과 [client]를 전달할 수 있습니다.
class Api {
  static Api? _instance;
  final http.Client _client;
  final String _baseUrl;
  String? _jwt;

  /// 현재 설정된 JWT 토큰(읽기 전용)을 반환합니다.
  String? get jwt => _jwt;

  /// 현재 사용 중인 정규화된 API 기본 URL을 반환합니다.
  String get baseUrl => _baseUrl;

  /// 서버가 반환한 상대경로(`/static/...`)를 현재 API 호스트 기준의 절대 URL로 변환합니다.
  /// 이미 `http://` 또는 `https://`로 시작하는 경우 그대로 반환합니다.
  String? resolveImageUrl(String? rawUrl) {
    final trimmed = rawUrl?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    // _baseUrl이 '.../api'로 끝나는 경우 정적 파일 루트 호스트 기준으로 결합합니다.
    final rootBase = _baseUrl.replaceFirst(RegExp(r'/api/?$'), '');
    final normalizedPath = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '$rootBase$normalizedPath';
  }

  /// 인증이 필요한 요청에 사용할 공통 JSON 헤더를 생성합니다.
  /// JWT가 비어 있거나 공백뿐인 경우 `Authorization` 헤더를 생략합니다.
  Map<String, String> get _headers {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (_jwt != null && _jwt!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_jwt';
    }
    return headers;
  }

  /// 멀티파트 요청 등 별도 헤더 맵에 유효한 JWT만 안전하게 주입합니다.
  void _attachAuthHeader(Map<String, String> headers) {
    if (_jwt != null && _jwt!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_jwt';
    }
  }

  Api._internal(this._client, this._jwt, this._baseUrl);

  /// 싱글톤 [Api] 인스턴스를 반환합니다.
  factory Api({http.Client? client, String? jwt, String? baseUrl}) {
    _instance ??= Api._internal(
      client ?? http.Client(),
      _normalizeJwt(jwt),
      AppConfig.normalizeBaseUrl(baseUrl ?? AppConfig.normalizedApiBaseUrl),
    );
    return _instance!;
  }

  /// 단위 테스트 간 싱글톤 상태 격리를 위한 초기화 헬퍼입니다.
  @visibleForTesting
  static void resetForTesting() {
    _instance = null;
  }

  /// JWT 문자열의 앞뒤 공백을 제거하고 빈 값이면 `null`로 정규화합니다.
  static String? _normalizeJwt(String? jwt) {
    final trimmed = jwt?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }

  /// 이후 API 요청에 사용할 JWT를 설정합니다.
  /// `null` 또는 빈 문자열을 전달하면 인증 헤더가 제거됩니다.
  void setJwt(String? jwt) {
    _jwt = _normalizeJwt(jwt);
  }

  /// 저장된 JWT를 명시적으로 제거합니다.
  void clearJwt() {
    _jwt = null;
  }

  // --- Helpers: normalize file input and infer content type ---
  String? _extractFilePath(dynamic fileRef) {
    if (fileRef == null) return null;
    if (fileRef is String) {
      var s = fileRef.trim();
      if (s.isEmpty) return null;
      // Handle file:// URIs (iOS/Android)
      if (s.startsWith('file://')) {
        try {
          s = Uri.parse(s).toFilePath();
        } catch (_) {}
      }
      return s;
    }
    if (fileRef is XFile) return fileRef.path;
    if (fileRef is File) return fileRef.path;
    return null;
  }

  MediaType _inferContentType(String path) {
    final p = path.toLowerCase();
    if (p.endsWith('.png')) return MediaType('image', 'png');
    if (p.endsWith('.webp')) return MediaType('image', 'webp');
    if (p.endsWith('.heic') || p.endsWith('.heif')) {
      return MediaType('image', 'heic');
    }
    // default jpeg (includes .jpg / .jpeg / unknown)
    return MediaType('image', 'jpeg');
  }

  /// Firebase ID 토큰으로 백엔드 로그인을 요청합니다.
  Future<http.Response> login(String idToken) {
    return _client.post(
      Uri.parse('$_baseUrl/auth/login'),
      headers: _headers,
      body: jsonEncode({'id_token': idToken}),
    );
  }

  /// 백엔드에 현재 세션의 로그아웃(토큰 폐기)을 요청합니다.
  Future<http.Response> logout() {
    return _client.post(Uri.parse('$_baseUrl/auth/logout'), headers: _headers);
  }

  /// 신규 회원 가입을 요청합니다.
  Future<http.Response> signup(Map<String, dynamic> payload) async {
    final uri = Uri.parse('$_baseUrl/auth/signup');
    final req = http.MultipartRequest('POST', uri);

    // JWT가 필요한 경우에만 Authorization 추가 (대부분의 signup은 불필요)
    _attachAuthHeader(req.headers);

    // 필수 필드 매핑 (키 변형도 수용)
    final idToken = payload['id_token'] ?? payload['idToken'];
    final provider = payload['provider'];
    final email = payload['email'];
    final nickname = payload['nickname'];
    final birthdate =
        payload['birthdate'] ??
        payload['birthdateIso'] ??
        payload['birthdate_iso'];

    if (idToken == null ||
        provider == null ||
        email == null ||
        nickname == null ||
        birthdate == null) {
      throw Exception(
        'signup payload 누락: id_token/provider/email/nickname/birthdate는 필수입니다.',
      );
    }

    req.fields.addAll({
      'id_token': idToken.toString(),
      'provider': provider.toString(),
      'email': email.toString(),
      'nickname': nickname.toString(),
      'birthdate': birthdate.toString(), // ISO 8601 문자열 기대
    });

    // 약관·개인정보·만 14세 미만 법정대리인 동의 이력(선택 메타데이터) 전송
    const optionalConsentFields = <String>[
      'terms_agreed',
      'privacy_agreed',
      'policy_version',
      'agreed_at',
      'is_under_14',
      'guardian_consent',
      'guardian_name',
      'guardian_contact',
    ];
    for (final key in optionalConsentFields) {
      final value = payload[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        req.fields[key] = value.toString();
      }
    }

    // 선택적 파일 업로드: 사전 변환된 바이트(fileBytes) 우선 사용, 없으면 경로(filePath) 사용
    final dynamic rawBytes = payload['fileBytes'];
    if (rawBytes is Uint8List && rawBytes.isNotEmpty) {
      if (rawBytes.lengthInBytes > maxProfileImageSize) {
        final sizeInMb = (maxProfileImageSize / (1024 * 1024)).toStringAsFixed(0);
        throw Exception('이미지 파일이 너무 큽니다. ${sizeInMb}MB 이하의 파일을 선택해주세요.');
      }
      req.files.add(
        http.MultipartFile.fromBytes(
          'file',
          rawBytes,
          filename: 'profile.jpg',
          contentType: MediaType('image', 'jpeg'),
        ),
      );
    } else {
      final fileRef =
          payload['filePath'] ??
          payload['profile_pic_path'] ??
          payload['profile_pic'];
      final path = _extractFilePath(fileRef);
      if (path != null && path.trim().isNotEmpty) {
        // 존재 확인 (fromPath 에서 던지기 전에 미리 명확한 에러를 주자)
        if (!File(path).existsSync()) {
          throw Exception('프로필 이미지 파일을 찾을 수 없습니다: $path');
        }
        req.files.add(
          await http.MultipartFile.fromPath(
            'file',
            path,
            contentType: _inferContentType(path),
          ),
        );
      }
    }

    final streamed = await _client.send(req);
    return await http.Response.fromStream(streamed);
  }

  /// 글씨데이터를 서버에 전송하여 평가 결과를 받습니다.
  /// [isFree]가 true이면 AI 생성 텍스트 등 자유 연습 전용 엔드포인트(`/step/evaluate/free`)를 호출합니다.
  Future<http.Response> submitResult(
    Map<String, dynamic> payload, {
    bool isFree = false,
  }) {
    final endpoint = isFree ? '/step/evaluate/free' : '/step/evaluate';
    return _client.post(
      Uri.parse('$_baseUrl$endpoint'),
      headers: _headers,
      body: jsonEncode(payload),
    );
  }

  /// 서버에서 스텝 목록을 가져와 Steps 객체로 반환합니다.
  Future<List<Steps>> getStepList() async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/data/step'),
      headers: _headers,
    );
    if (res.statusCode != 200) {
      final decodedError = utf8.decode(res.bodyBytes);
      throw Exception('스텝 목록 조회 실패 (${res.statusCode}): $decodedError');
    }
    // **rawBytes** 를 UTF-8로 디코딩
    final decoded = utf8.decode(res.bodyBytes);
    final List<dynamic> jsonList = jsonDecode(decoded);
    return jsonList.map((e) => Steps.fromJson(e)).toList();
  }

  Future<List<Practice>> getPracticeList() async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/data/practice'),
      headers: _headers,
    );
    if (res.statusCode != 200) {
      final decodedError = utf8.decode(res.bodyBytes);
      throw Exception('연습 목록 조회 실패 (${res.statusCode}): $decodedError');
    }
    final decoded = utf8.decode(res.bodyBytes);
    final List<dynamic> jsonList = jsonDecode(decoded);
    return jsonList.map((e) => Practice.fromJson(e)).toList();
  }

  Future<List<MissionRecord>> getMissionRecords(int userId) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/data/missionrecords/$userId'),
      headers: _headers,
    );
    if (res.statusCode != 200) {
      final decodedError = utf8.decode(res.bodyBytes);
      throw Exception('미션 기록 조회 실패 (${res.statusCode}): $decodedError');
    }
    final decoded = utf8.decode(res.bodyBytes);
    final List<dynamic> jsonList = jsonDecode(decoded);
    return jsonList.map((e) => MissionRecord.fromJson(e)).toList();
  }

  // 유저 공부기록 조회
  Future<List<Stats>> getUserStats(int userId) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/user/stats/$userId'),
      headers: _headers,
    );
    if (res.statusCode != 200) {
      final decodedError = utf8.decode(res.bodyBytes);
      throw Exception('유저 공부기록 조회 실패 (${res.statusCode}): $decodedError');
    }
    final decoded = utf8.decode(res.bodyBytes);
    final List<dynamic> jsonList = jsonDecode(decoded);
    return jsonList.map((e) => Stats.fromJson(e)).toList();
  }

  // 마이페이지 프로필 조회
  Future<UserProfile> getUserProfile(int userId) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/user/getProfile/$userId'),
      headers: _headers,
    );
    if (res.statusCode != 200) {
      final decodedError = utf8.decode(res.bodyBytes);
      throw Exception('프로필 조회 실패 (${res.statusCode}): $decodedError');
    }
    final raw = utf8.decode(res.bodyBytes);
    final jsonMap = jsonDecode(raw);
    final payload =
        (jsonMap is Map<String, dynamic> && jsonMap.containsKey('data'))
            ? jsonMap['data']
            : jsonMap;
    return UserProfile.fromJson(payload);
  }

  // 프로필 정보 수정
  Future<void> updateProfile(UpdateProfile profile, int userId) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/user/updateProfile/$userId'),
      headers: _headers,
      body: jsonEncode(profile.toJson()),
    );
    if (res.statusCode != 200) {
      final decodedError = utf8.decode(res.bodyBytes);
      throw Exception('프로필 수정 실패 (${res.statusCode}): $decodedError');
    }
  }

  // 프로필 이미지 수정 (멀티파트 업로드, URL 반환)
  Future<String> uploadProfileImage(Uint8List imageBytes, int userId) async {
    if (imageBytes.lengthInBytes > maxProfileImageSize) {
      final sizeInMb = (maxProfileImageSize / (1024 * 1024)).toStringAsFixed(0);
      throw Exception('이미지 파일이 너무 큽니다. ${sizeInMb}MB 이하의 파일을 선택해주세요.');
    }

    final uri = Uri.parse('$_baseUrl/user/uploadProfileImage/$userId');
    final req = http.MultipartRequest('POST', uri);

    _attachAuthHeader(req.headers);

    req.files.add(
      http.MultipartFile.fromBytes(
        'file',
        imageBytes,
        filename: 'profile.jpg', // 서버에서 파일명을 사용하지 않더라도 명시해주는 것이 좋습니다.
        contentType: MediaType('image', 'jpeg'),
      ),
    );

    final streamed = await _client.send(req);
    final body = await streamed.stream.bytesToString();

    if (streamed.statusCode != 200) {
      throw Exception('프로필 이미지 업로드 실패 (${streamed.statusCode}): $body');
    }

    final decoded = jsonDecode(body);
    final data =
        (decoded is Map<String, dynamic> && decoded.containsKey('data'))
            ? decoded['data']
            : decoded;
    final String? url =
        (data is Map<String, dynamic>)
            ? (data['profile_pic_url'] as String? ?? data['url'] as String?)
            : null;
    if (url == null) {
      throw Exception('응답에 profile_pic_url이 없습니다: $body');
    }
    return url;
  }

  /// AI 연습용 텍스트 생성을 서버에 요청합니다.
  Future<http.Response> requestAiText(Map<String, dynamic> payload) {
    return _client.post(
      Uri.parse('$_baseUrl/text/generate'),
      headers: _headers,
      body: jsonEncode(payload),
    );
  }
}

// 여기에 다른 /practice, /step 등 필요한 API 메서드를 계속 추가…
