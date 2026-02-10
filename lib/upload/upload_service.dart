import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import '../../upload/config/upload_config.dart';
import '../../upload/types/upload_types.dart';
import '../../upload/upload_service_interface.dart';
import '../../upload/upload_task.dart';

/// 업로드 서비스 구현
///
/// 백엔드 추상화를 사용하여 다양한 스토리지 서비스를 지원합니다.
/// 의존성 주입을 통해 테스트 가능하고 유연한 구조를 제공합니다.
class UploadService extends ChangeNotifier implements IUploadService {
  // ==========================================
  // 필드
  // ==========================================

  UploadConfig? _config;
  final Map<String, UploadTask> _tasks = {};
  final Set<String> _processingRefIds = {}; // 압축/처리 중인 refId

  // ==========================================
  // 초기화
  // ==========================================

  /// 서비스 초기화
  ///
  /// [config] 업로드 설정 (백엔드 포함)
  Future<void> initialize(UploadConfig config) async {
    _config = config;
    await config.backend.initialize({});
  }

  /// 서비스 정리
  @override
  void dispose() {
    cancelAllUploads();
    // 백엔드 dispose는 비동기이지만, dispose는 동기 메서드이므로 무시
    _config?.backend.dispose().ignore();
    _config = null;
    _tasks.clear();
    _processingRefIds.clear();
    super.dispose();
    super.dispose();
  }

  // ==========================================
  // IUploadService 구현
  // ==========================================

  @override
  bool hasActiveUploadForRef(String refId) {
    return _tasks.values.any(
      (t) => t.refId == refId && t.state == UploadState.uploading,
    );
  }

  @override
  bool hasActiveUploadForAnyRef(Iterable<String> refIds) {
    final refIdSet = refIds.toSet();
    return _tasks.values.any(
      (task) =>
          task.refId != null &&
          refIdSet.contains(task.refId) &&
          task.state == UploadState.uploading,
    );
  }

  @override
  bool isBusyRef(String refId) {
    return _processingRefIds.contains(refId) || hasActiveUploadForRef(refId);
  }

  @override
  bool isBusyAnyRef(Iterable<String> refIds) {
    final refIdSet = refIds.toSet();
    return _processingRefIds.any(refIdSet.contains) ||
        hasActiveUploadForAnyRef(refIds);
  }

  @override
  bool hasActiveCompressionForRef(String refId) {
    return _processingRefIds.contains(refId);
  }

  @override
  UploadTask enqueueFile(
    File file, {
    required UploadKind kind,
    String? refId,
    String? pathPrefix,
  }) {
    if (_config == null) {
      throw StateError(
        'UploadService not initialized. Call initialize() first.',
      );
    }

    final task = UploadTask(
      id: 'upload_${DateTime.now().millisecondsSinceEpoch}_${_tasks.length}',
      kind: kind,
      file: file,
      fileName: file.path.split('/').last,
      refId: refId,
    );

    _tasks[task.id] = task;
    _processTask(task, pathPrefix: pathPrefix);
    notifyListeners();

    return task;
  }

  @override
  UploadTask enqueueBytes(
    List<int> bytes,
    String fileName, {
    required UploadKind kind,
    String? refId,
    String? pathPrefix,
  }) {
    if (_config == null) {
      throw StateError(
        'UploadService not initialized. Call initialize() first.',
      );
    }

    final task = UploadTask(
      id: 'upload_${DateTime.now().millisecondsSinceEpoch}_${_tasks.length}',
      kind: kind,
      bytes: Uint8List.fromList(bytes),
      fileName: fileName,
      refId: refId,
    );

    _tasks[task.id] = task;
    _processTask(task, pathPrefix: pathPrefix);
    notifyListeners();

    return task;
  }

  @override
  Future<List<UploadTask>> enqueueFiles(
    List<File> files, {
    required UploadKind kind,
    String? refId,
    String? Function(File file)? refIdMapper,
    String? pathPrefix,
    Duration timeout = const Duration(seconds: 60),
  }) async {
    if (_config == null) {
      throw StateError(
        'UploadService not initialized. Call initialize() first.',
      );
    }

    if (files.isEmpty) return [];

    // 모든 파일을 업로드 큐에 등록
    final tasks = files
        .map(
          (file) => enqueueFile(
            file,
            kind: kind,
            refId: refId ?? (refIdMapper != null ? refIdMapper(file) : null),
            pathPrefix: pathPrefix,
          ),
        )
        .toList();

    // 모든 업로드 작업이 완료될 때까지 대기
    await Future.wait(
      tasks.map((task) async {
        while (task.state == UploadState.pending ||
            task.state == UploadState.uploading) {
          await Future.delayed(const Duration(milliseconds: 100));
        }
      }),
    ).timeout(
      timeout,
      onTimeout: () {
        throw TimeoutException('배치 업로드 시간이 초과되었습니다.', timeout);
      },
    );

    // 성공한 태스크만 반환
    return tasks.where((task) => task.state == UploadState.success).toList();
  }

  @override
  Future<bool> waitForTask(
    UploadTask task, {
    Duration timeout = const Duration(seconds: 60),
  }) async {
    try {
      final startTime = DateTime.now();
      while (task.state == UploadState.pending ||
          task.state == UploadState.uploading) {
        if (DateTime.now().difference(startTime) > timeout) {
          throw TimeoutException('업로드 시간이 초과되었습니다.', timeout);
        }
        await Future.delayed(const Duration(milliseconds: 100));
      }

      return task.state == UploadState.success;
    } on TimeoutException {
      return false;
    }
  }

  @override
  void cancelUploadForRef(String refId) {
    final tasks = _tasks.values.where((t) => t.refId == refId).toList();
    for (final task in tasks) {
      _cancelTask(task);
    }
  }

  @override
  void cancelUploadsForRefs(Iterable<String> refIds) {
    final refIdSet = refIds.toSet();
    final tasks = _tasks.values
        .where((t) => t.refId != null && refIdSet.contains(t.refId))
        .toList();
    for (final task in tasks) {
      _cancelTask(task);
    }
  }

  @override
  void cancelByRef(String refId) => cancelUploadForRef(refId);

  @override
  void cancelAllUploads() {
    for (final task in _tasks.values.toList()) {
      _cancelTask(task);
    }
  }

  @override
  UploadTask? getTaskForRef(String refId) {
    try {
      return _tasks.values.firstWhere((t) => t.refId == refId);
    } catch (_) {
      return null;
    }
  }

  @override
  List<UploadTask> getActiveTasks() {
    return _tasks.values
        .where(
          (t) =>
              t.state == UploadState.uploading ||
              t.state == UploadState.pending,
        )
        .toList();
  }

  @override
  String debugDumpActiveTasksForRefs(
    Iterable<String> refIds, {
    Set<UploadKind>? kinds,
  }) {
    final refIdSet = refIds.toSet();
    final tasks = _tasks.values.where((task) {
      if (task.refId == null || !refIdSet.contains(task.refId)) {
        return false;
      }
      if (kinds != null && !kinds.contains(task.kind)) {
        return false;
      }
      return task.state == UploadState.uploading ||
          task.state == UploadState.pending;
    }).toList();

    if (tasks.isEmpty) return 'No active tasks';

    final buffer = StringBuffer();
    for (final task in tasks) {
      buffer.writeln(
        'Task ${task.id}: refId=${task.refId}, kind=${task.kind}, state=${task.state}, progress=${task.progress}',
      );
    }
    return buffer.toString();
  }

  // ==========================================
  // 내부 메서드
  // ==========================================

  Future<void> _processTask(UploadTask task, {String? pathPrefix}) async {
    if (_config == null) return;

    task.setState(UploadState.uploading);

    try {
      UploadResult result;

      if (task.file != null) {
        result = await _config!.backend.uploadFile(
          file: task.file!,
          fileName: task.fileName,
          pathPrefix: pathPrefix,
          onProgress: (progress) => task.setProgress(progress),
          cancelToken: task.cancelToken,
        );
      } else if (task.bytes != null) {
        result = await _config!.backend.uploadBytes(
          bytes: task.bytes!,
          fileName: task.fileName,
          pathPrefix: pathPrefix,
          onProgress: (progress) => task.setProgress(progress),
          cancelToken: task.cancelToken,
        );
      } else {
        throw StateError('Task has neither file nor bytes');
      }

      task.url = result.accessUrl ?? result.url;
      task.imageId = result.imageId;
      task.setState(UploadState.success);
      task.setProgress(1.0);
    } catch (e) {
      task.error = e;
      task.setState(UploadState.failed);
    } finally {
      notifyListeners();
    }
  }

  void _cancelTask(UploadTask task) {
    // cancelToken을 통해 취소 (백엔드 구현에 따라)
    task.setState(UploadState.cancelled);
    _tasks.remove(task.id);
    if (task.refId != null) {
      _processingRefIds.remove(task.refId);
    }
    notifyListeners();
  }

  /// 압축/처리 중인 refId 표시 (비디오 압축 등)
  void markRefAsProcessing(String refId) {
    _processingRefIds.add(refId);
    notifyListeners();
  }

  /// 압축/처리 완료 표시
  void markRefAsProcessed(String refId) {
    _processingRefIds.remove(refId);
    notifyListeners();
  }
}
