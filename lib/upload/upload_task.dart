import 'dart:io';
import 'package:flutter/foundation.dart';
import '../../upload/types/upload_types.dart';

/// 업로드 태스크
///
/// 업로드 진행 상황을 추적하고 관리하는 클래스
class UploadTask extends ChangeNotifier {
  final String id;
  final UploadKind kind;
  final File? file;
  final Uint8List? bytes;
  final String fileName;

  /// 노드/플레이스홀더 등 상위 객체를 식별하기 위한 참조 ID (선택)
  final String? refId;

  /// 네트워크 요청 취소용 토큰 (dynamic으로 처리하여 다양한 백엔드 지원)
  final dynamic cancelToken;

  UploadState state = UploadState.pending;
  double progress = 0.0;
  String? url;
  String? imageId;
  Object? error;
  int attempt = 0;

  /// ✅ success/failed/cancelled 시점 (태스크 정리용)
  DateTime? finalizedAt;

  UploadTask({
    required this.id,
    required this.kind,
    required this.fileName,
    this.file,
    this.bytes,
    this.refId,
    this.cancelToken,
  });

  void _setProgress(double value) {
    progress = value.clamp(0.0, 1.0);
    notifyListeners();
  }

  void _setState(UploadState s) {
    state = s;
    // ✅ 최종 상태면 시각 기록, 진행 중 상태로 돌아가면 초기화
    if (s == UploadState.success ||
        s == UploadState.failed ||
        s == UploadState.cancelled) {
      finalizedAt ??= DateTime.now();
    } else {
      finalizedAt = null;
    }
    notifyListeners();
  }

  /// 내부 사용: UploadService에서만 호출
  void setProgress(double value) => _setProgress(value);
  void setState(UploadState s) => _setState(s);
}
