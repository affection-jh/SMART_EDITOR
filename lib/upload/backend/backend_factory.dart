import '../../upload/config/upload_config.dart';
import '../../upload/backend/upload_backend.dart';

/// 백엔드 팩토리 (예시)
///
/// 이 클래스는 예시일 뿐이며, 사용자는 직접 UploadBackend를 구현하여 사용할 수 있습니다.
/// R2, S3, Firebase 등의 예시 구현은 examples/ 폴더를 참고하세요.
class BackendFactory {
  /// 설정에서 백엔드 반환
  ///
  /// UploadConfig에 설정된 백엔드를 그대로 반환합니다.
  /// 사용자는 직접 UploadBackend를 구현하여 UploadConfig에 전달해야 합니다.
  static UploadBackend getBackend(UploadConfig config) {
    return config.backend;
  }
}
