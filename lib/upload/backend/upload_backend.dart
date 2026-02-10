import 'dart:io';
import '../../upload/types/upload_types.dart';

/// 업로드 백엔드 인터페이스
///
/// 다양한 스토리지 서비스(R2, S3, Firebase 등)를 구현할 수 있도록 추상화합니다.
/// 사용자는 이 인터페이스를 구현하여 원하는 스토리지 서비스를 연결할 수 있습니다.
///
/// ## 사용 예시
///
/// ```dart
/// class MyCustomBackend implements UploadBackend {
///   @override
///   Future<UploadResult> uploadFile({
///     required File file,
///     String? fileName,
///     String? pathPrefix,
///     void Function(double progress)? onProgress,
///     dynamic cancelToken,
///   }) async {
///     // 커스텀 업로드 로직
///     return retryOnConnectionFailure(
///       action: () async {
///         final url = await _uploadToStorage(file);
///         return UploadResult(accessUrl: url);
///       },
///     );
///   }
///   // ... 다른 메서드 구현
/// }
/// ```
abstract class UploadBackend {
  // ==========================================
  // 필수 구현 메서드
  // ==========================================

  /// 단일 파일 업로드
  ///
  /// [file] 업로드할 파일
  /// [fileName] 파일명 (선택적, 없으면 file.path에서 추출)
  /// [pathPrefix] 경로 prefix (예: "chat/username", "images/2024")
  /// [onProgress] 진행률 콜백 (0.0 ~ 1.0)
  /// [cancelToken] 취소 토큰 (선택적)
  ///
  /// 반환: UploadResult (accessUrl, url, imageId 등 포함)
  Future<UploadResult> uploadFile({
    required File file,
    String? fileName,
    String? pathPrefix,
    void Function(double progress)? onProgress,
    dynamic cancelToken,
  });

  /// 여러 파일 배치 업로드
  ///
  /// [files] 업로드할 파일 리스트
  /// [pathPrefix] 경로 prefix
  /// [onProgress] 전체 진행률 콜백 (current, total, progress)
  /// [cancelToken] 취소 토큰 (선택적)
  ///
  /// 반환: 각 파일의 UploadResult 리스트 (순서 보장)
  Future<List<UploadResult>> uploadFiles({
    required List<File> files,
    String? pathPrefix,
    void Function(int current, int total, double progress)? onProgress,
    dynamic cancelToken,
  });

  /// 바이트 데이터 업로드
  ///
  /// [bytes] 업로드할 바이트 데이터
  /// [fileName] 파일명 (필수)
  /// [pathPrefix] 경로 prefix
  /// [onProgress] 진행률 콜백 (0.0 ~ 1.0)
  /// [cancelToken] 취소 토큰 (선택적)
  ///
  /// 반환: UploadResult
  Future<UploadResult> uploadBytes({
    required List<int> bytes,
    required String fileName,
    String? pathPrefix,
    void Function(double progress)? onProgress,
    dynamic cancelToken,
  });

  /// 백엔드 초기화 (설정 적용 등)
  Future<void> initialize(Map<String, dynamic> settings);

  /// 백엔드 정리 (리소스 해제 등)
  Future<void> dispose();
}

/// UploadBackend 확장 메서드
///
/// 모든 백엔드 구현체에서 사용할 수 있는 유틸리티 메서드들을 제공합니다.
extension UploadBackendExtension on UploadBackend {
  /// 연결 상태 확인 (선택적)
  ///
  /// 연결이 안되어있으면 false를 반환하고, 2초 대기 후 재시도할 수 있습니다.
  /// 기본 구현은 항상 true를 반환합니다.
  ///
  /// 서브클래스에서 필요시 오버라이드하여 실제 연결 상태를 확인할 수 있습니다.
  Future<bool> checkConnection({Duration? retryDelay}) {
    return Future.value(true);
  }

  /// 연결 실패 시 자동 재시도 헬퍼
  ///
  /// 연결 실패 시 [retryDelay]만큼 대기 후 재시도합니다.
  /// 기본값은 2초이며, 최대 [maxRetries]번까지 재시도합니다.
  ///
  /// ## 사용 예시
  ///
  /// ```dart
  /// @override
  /// Future<UploadResult> uploadFile({...}) async {
  ///   return retryOnConnectionFailure(
  ///     retryDelay: const Duration(seconds: 2),
  ///     maxRetries: 1,
  ///     action: () async {
  ///       // 실제 업로드 로직
  ///       final url = await _uploadToStorage(file);
  ///       return UploadResult(accessUrl: url);
  ///     },
  ///   );
  /// }
  /// ```
  Future<T> retryOnConnectionFailure<T>({
    required Future<T> Function() action,
    Duration retryDelay = const Duration(seconds: 2),
    int maxRetries = 1,
  }) async {
    int attempts = 0;
    while (attempts <= maxRetries) {
      try {
        return await action();
      } catch (e) {
        attempts++;
        if (attempts > maxRetries) {
          rethrow;
        }
        // 연결 실패 시 대기 후 재시도
        await Future.delayed(retryDelay);
      }
    }
    throw StateError('Max retries exceeded');
  }
}
