import 'package:flutter/foundation.dart';

/// 업로드 상태
enum UploadState { pending, uploading, success, failed, cancelled }

/// 업로드 종류
enum UploadKind {
  /// 이미지 업로드
  image,

  /// 비디오 업로드
  video,
}

/// 취소 토큰 클래스
///
/// 장시간 비동기 작업(압축 등)을 외부에서 취소할 수 있도록 하는 클래스
class CancellationToken extends ChangeNotifier {
  bool _isCancelled = false;
  bool get isCancelled => _isCancelled;

  void cancel() {
    if (!_isCancelled) {
      _isCancelled = true;
      notifyListeners();
    }
  }
}

/// 업로드 결과
class UploadResult {
  final String? accessUrl;
  final String? url;
  final String? imageId;
  final Map<String, dynamic>? metadata;

  const UploadResult({this.accessUrl, this.url, this.imageId, this.metadata});

  /// accessUrl 또는 url 중 사용 가능한 것 반환
  String? get effectiveUrl => accessUrl ?? url;

  /// Map으로 변환 (기존 호환성)
  Map<String, dynamic> toMap() {
    return {
      if (accessUrl != null) 'accessUrl': accessUrl,
      if (url != null) 'url': url,
      if (imageId != null) 'imageId': imageId,
      if (metadata != null) ...metadata!,
    };
  }
}
