import 'dart:io';
import 'package:dio/dio.dart';
import 'package:http_parser/http_parser.dart';
import '../../upload/backend/upload_backend.dart';
import '../../upload/types/upload_types.dart';

/// 서버를 거치는 업로드 백엔드 구현
///
/// HTTP 서버를 통해 파일을 업로드하는 기본 구현입니다.
/// Dio를 사용하여 multipart/form-data 형식으로 파일을 전송합니다.
///
/// ## 사용 예시
///
/// ```dart
/// final backend = ServerUploadBackend(
///   dio: Dio(),
///   getUsername: () async => 'username',
///   baseUrl: '/api/images/upload', // 선택적
/// );
///
/// await backend.initialize({});
///
/// final result = await backend.uploadFile(
///   file: File('path/to/image.jpg'),
///   fileName: 'image.jpg',
///   onProgress: (progress) => print('Progress: $progress'),
/// );
/// ```
class ServerUploadBackend implements UploadBackend {
  final Dio dio;
  final Future<String?> Function() getUsername;
  final String? baseUrl;

  ServerUploadBackend({
    required this.dio,
    required this.getUsername,
    this.baseUrl,
  });

  // ==========================================
  // UploadBackend 구현
  // ==========================================

  @override
  Future<void> initialize(Map<String, dynamic> settings) async {
    // 서버 업로드는 초기화 불필요
  }

  @override
  Future<void> dispose() async {
    // 리소스 정리 불필요
  }

  @override
  Future<UploadResult> uploadFile({
    required File file,
    String? fileName,
    String? pathPrefix,
    void Function(double progress)? onProgress,
    dynamic cancelToken,
  }) async {
    // 파일을 바이트로 읽어서 uploadBytes로 위임
    return retryOnConnectionFailure(
      action: () async {
        final bytes = await file.readAsBytes();
        return uploadBytes(
          bytes: bytes,
          fileName: fileName ?? file.path.split('/').last,
          pathPrefix: pathPrefix,
          onProgress: onProgress,
          cancelToken: cancelToken,
        );
      },
    );
  }

  @override
  Future<List<UploadResult>> uploadFiles({
    required List<File> files,
    String? pathPrefix,
    void Function(int current, int total, double progress)? onProgress,
    dynamic cancelToken,
  }) async {
    final results = <UploadResult>[];

    for (int i = 0; i < files.length; i++) {
      final file = files[i];
      final result = await uploadFile(
        file: file,
        pathPrefix: pathPrefix,
        onProgress: (progress) {
          // 전체 진행률 계산: (완료된 파일 수 + 현재 파일 진행률) / 전체 파일 수
          final totalProgress = (i + progress) / files.length;
          onProgress?.call(i + 1, files.length, totalProgress);
        },
        cancelToken: cancelToken,
      );
      results.add(result);
    }

    return results;
  }

  @override
  Future<UploadResult> uploadBytes({
    required List<int> bytes,
    required String fileName,
    String? pathPrefix,
    void Function(double progress)? onProgress,
    dynamic cancelToken,
  }) async {
    return retryOnConnectionFailure(
      action: () async {
        // 1. 사용자명 가져오기
        final username = await getUsername();
        if (username == null) {
          throw Exception('username is null');
        }

        // 2. FormData 생성
        final mediaType = _createMediaType(fileName);
        final formData = FormData.fromMap({
          'uid': username,
          'file': MultipartFile.fromBytes(
            bytes,
            filename: fileName,
            contentType: mediaType,
          ),
        });

        // 3. 업로드 요청
        final endpoint = baseUrl ?? '/api/images/upload';
        onProgress?.call(0.3); // 초기 진행률

        try {
          final response = await dio.post(
            endpoint,
            data: formData,
            options: Options(
              sendTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(seconds: 20),
            ),
            cancelToken: cancelToken as CancelToken?,
            onSendProgress: (sent, total) {
              if (total > 0) {
                // 진행률: 30% (초기) + 70% (전송 진행률)
                onProgress?.call(0.3 + (sent / total) * 0.7);
              }
            },
          );

          onProgress?.call(1.0); // 완료

          // 4. 응답 처리
          if (response.statusCode == 200) {
            final data = response.data as Map<String, dynamic>;
            return _parseResponse(data);
          } else {
            throw Exception(
              'upload failed ${response.statusCode}: ${response.data}',
            );
          }
        } catch (e) {
          // 취소된 경우는 그대로 전파
          if (e is DioException && e.type == DioExceptionType.cancel) {
            rethrow;
          }
          // 그 외는 연결 실패로 판단하여 재시도
          throw Exception('upload failed: $e');
        }
      },
    );
  }

  // ==========================================
  // 내부 헬퍼 메서드
  // ==========================================

  /// 서버 응답을 UploadResult로 변환
  UploadResult _parseResponse(Map<String, dynamic> data) {
    return UploadResult(
      accessUrl: data['accessUrl']?.toString() ?? data['url']?.toString(),
      url: data['url']?.toString() ?? data['accessUrl']?.toString(),
      imageId: data['imageId']?.toString() ?? data['id']?.toString(),
      metadata: data,
    );
  }

  /// 파일 확장자로부터 MediaType 생성
  MediaType _createMediaType(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();

    // 이미지 타입
    if (ext == 'jpg' || ext == 'jpeg') return MediaType('image', 'jpeg');
    if (ext == 'png') return MediaType('image', 'png');
    if (ext == 'gif') return MediaType('image', 'gif');
    if (ext == 'webp') return MediaType('image', 'webp');
    if (ext == 'heic' || ext == 'heif') return MediaType('image', 'heic');

    // 비디오 타입
    if (ext == 'mp4') return MediaType('video', 'mp4');
    if (ext == 'mov') return MediaType('video', 'quicktime');
    if (ext == 'm4v') return MediaType('video', 'x-m4v');

    // 기본값
    return MediaType('application', 'octet-stream');
  }
}
