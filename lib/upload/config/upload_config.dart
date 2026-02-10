import '../../upload/backend/upload_backend.dart';

/// 업로드 설정
///
/// 사용자가 직접 구현한 UploadBackend를 사용합니다.
class UploadConfig {
  /// 사용할 백엔드 (필수)
  final UploadBackend backend;

  /// 동시 업로드 최대 개수
  final int maxConcurrent;

  /// 이미지 업로드 타임아웃
  final Duration imageTimeout;

  /// 비디오 업로드 타임아웃
  final Duration videoTimeout;

  /// 연결 실패 시 대기 시간 (기본 2초)
  final Duration connectionRetryDelay;

  const UploadConfig({
    required this.backend,
    this.maxConcurrent = 5,
    this.imageTimeout = const Duration(minutes: 1),
    this.videoTimeout = const Duration(minutes: 5),
    this.connectionRetryDelay = const Duration(seconds: 2),
  });
}
