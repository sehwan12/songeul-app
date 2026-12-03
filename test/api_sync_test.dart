import 'dart:convert';

import 'package:aiwriting_collection/api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  tearDown(() {
    Api.resetForTesting();
  });

  group('서버-앱 연동 정합성 테스트', () {
    test('maxProfileImageSize는 서버 제한과 동일한 5MB여야 한다', () {
      expect(maxProfileImageSize, 5 * 1024 * 1024);
    });

    test('resolveImageUrl은 /static 상대경로를 API 호스트 루트 기준 절대 URL로 변환한다', () {
      final api = Api(
        baseUrl: 'https://api.songeul.app/api',
        client: MockClient((_) async => http.Response('{}', 200)),
      );

      expect(
        api.resolveImageUrl('/static/profile/user_1.jpg'),
        'https://api.songeul.app/static/profile/user_1.jpg',
      );
      expect(
        api.resolveImageUrl('https://cdn.songeul.app/avatar.jpg'),
        'https://cdn.songeul.app/avatar.jpg',
      );
      expect(api.resolveImageUrl('   '), isNull);
    });

    test('submitResult는 isFree 옵션에 따라 정규/자유 연습 엔드포인트를 구분해 호출한다', () async {
      final requestedPaths = <String>[];
      final api = Api(
        baseUrl: 'https://api.songeul.app/api',
        jwt: 'test-jwt',
        client: MockClient((request) async {
          requestedPaths.add(request.url.path);
          return http.Response(jsonEncode({'avg_score': 90.0}), 200);
        }),
      );

      await api.submitResult({'user_id': 1}, isFree: false);
      await api.submitResult({'user_id': 1}, isFree: true);

      expect(requestedPaths, ['/api/step/evaluate', '/api/step/evaluate/free']);
    });
  });
}
