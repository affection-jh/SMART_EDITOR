import 'dart:io';
import 'package:flutter/foundation.dart';
import '../../upload/types/upload_types.dart';
import '../../upload/upload_task.dart';

/// 업로드 서비스 인터페이스
///
/// 업로드 기능을 제공하는 서비스의 추상 인터페이스입니다.
/// 이 인터페이스를 통해 다양한 구현체를 주입받을 수 있습니다.
/// ChangeNotifier를 확장하여 상태 변경을 알릴 수 있습니다.
abstract class IUploadService extends ChangeNotifier {
  /// 특정 refId에 대한 업로드가 진행 중인지 확인
  bool hasActiveUploadForRef(String refId);

  /// 여러 refId 중 하나라도 업로드 중인지 확인
  bool hasActiveUploadForAnyRef(Iterable<String> refIds);

  /// 특정 refId가 업로드/압축 중인지 확인 (busy 상태)
  bool isBusyRef(String refId);

  /// 여러 refId 중 하나라도 busy 상태인지 확인
  bool isBusyAnyRef(Iterable<String> refIds);

  /// 특정 refId가 압축/처리 중인지 확인 (업로드 제외)
  bool hasActiveCompressionForRef(String refId);

  /// 파일을 업로드 큐에 추가
  UploadTask enqueueFile(
    File file, {
    required UploadKind kind,
    String? refId,
    String? pathPrefix,
  });

  /// 바이트 데이터를 업로드 큐에 추가
  UploadTask enqueueBytes(
    List<int> bytes,
    String fileName, {
    required UploadKind kind,
    String? refId,
    String? pathPrefix,
  });

  /// 여러 파일을 배치로 업로드 큐에 추가
  ///
  /// 모든 파일을 등록하고 완료될 때까지 대기합니다.
  /// [files] 업로드할 파일 목록
  /// [kind] 업로드 종류
  /// [refId] 참조 ID (각 파일에 동일하게 적용, null이면 각 파일마다 다른 refId 사용)
  /// [refIdMapper] 각 파일에 대한 개별 refId를 반환하는 함수 (refId가 null일 때 사용)
  /// [pathPrefix] 경로 접두사
  /// [timeout] 타임아웃 (기본 60초)
  ///
  /// 반환값: 성공한 업로드 태스크 목록
  Future<List<UploadTask>> enqueueFiles(
    List<File> files, {
    required UploadKind kind,
    String? refId,
    String? Function(File file)? refIdMapper,
    String? pathPrefix,
    Duration timeout = const Duration(seconds: 60),
  });

  /// 단일 업로드 태스크가 완료될 때까지 대기
  ///
  /// [task] 대기할 업로드 태스크
  /// [timeout] 타임아웃 (기본 60초)
  ///
  /// 반환값: 업로드가 성공하면 true, 실패/취소/타임아웃이면 false
  Future<bool> waitForTask(
    UploadTask task, {
    Duration timeout = const Duration(seconds: 60),
  });

  /// 특정 refId의 업로드 취소
  void cancelUploadForRef(String refId);

  /// 여러 refId의 업로드 취소
  void cancelUploadsForRefs(Iterable<String> refIds);

  /// 특정 refId의 업로드 취소 (기존 호환성)
  @Deprecated('Use cancelUploadForRef instead')
  void cancelByRef(String refId) => cancelUploadForRef(refId);

  /// 모든 업로드 취소
  void cancelAllUploads();

  /// 특정 refId의 업로드 태스크 가져오기
  UploadTask? getTaskForRef(String refId);

  /// 모든 활성 업로드 태스크 가져오기
  List<UploadTask> getActiveTasks();

  /// 디버그용: 특정 refId들에 대한 활성 태스크 덤프
  String debugDumpActiveTasksForRefs(
    Iterable<String> refIds, {
    Set<UploadKind>? kinds,
  });
}
