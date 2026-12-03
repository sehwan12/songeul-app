import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// 서버 프로필 이미지 정책(최대 512px 리사이즈, JPEG 품질 85)에 맞춰
/// 원본 이미지 바이트를 디코딩·리사이즈·JPEG 재인코딩합니다.
///
/// 회원가입(`SignScreen`)과 마이페이지(`MypageScreen`)가 동일한 변환 규칙을 재사용합니다.
Uint8List decodeResizeEncodeProfileImage(Uint8List data) {
  final image = img.decodeImage(data);
  if (image == null) {
    throw Exception('이미지를 디코딩할 수 없습니다.');
  }
  final resized = image.width > 512 ? img.copyResize(image, width: 512) : image;
  return Uint8List.fromList(img.encodeJpg(resized, quality: 85));
}

/// 백그라운드 isolate(`compute`)에서 프로필 이미지를 512px JPEG 바이트로 변환합니다.
Future<Uint8List> resizeProfileImageBytes(Uint8List data) {
  return compute(decodeResizeEncodeProfileImage, data);
}
