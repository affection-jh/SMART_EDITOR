import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import '../../upload/types/upload_types.dart';
import '../media/editor/video_specs.dart';

/// 비디오 처리 유틸리티 클래스
///
/// 비디오 압축, 썸네일 생성, 파일 검증 등의 기능을 제공합니다.
/// 외부 의존성(FFmpeg, VideoThumbnail 등)은 콜백을 통해 주입됩니다.
class VideoUploadUtils {
  /// 최대 업로드 가능한 비디오 파일 크기 (300MB)
  static const int maxVideoSizeBytes = 300 * 1024 * 1024;
  static const int maxVideoSizeMB = 300;

  /// 현재 압축 중인 세션 추적 (취소용)
  static final Map<String, CancellationToken> _activeCompressions = {};

  /// 비디오 파일 확장자 검증 (mp4, mov, m4v만 허용)
  static bool validateExtension(String filePath) {
    final String ext = filePath.split('.').last.toLowerCase();
    return const {'mp4', 'mov', 'm4v'}.contains(ext);
  }

  /// 비디오 파일 크기 검증 (최대 300MB)
  static Future<bool> validateFileSize(String filePath) async {
    try {
      final int bytes = await File(filePath).length();
      return bytes <= maxVideoSizeBytes;
    } catch (e) {
      debugPrint('[VideoUploadUtils] 파일 크기 검증 실패: $e');
      return true; // 크기를 확인할 수 없으면 서버에서 최종 검증
    }
  }

  /// 비디오에서 썸네일 생성
  ///
  /// 외부 구현체(FFmpeg, VideoThumbnail)를 콜백으로 받아 처리합니다.
  ///
  /// [videoPath] 원본 비디오 파일 경로
  /// [quality] 썸네일 품질 (0-100)
  /// [position] 썸네일 추출 위치 (밀리초)
  /// [trimSpec] 트림 구간 정보
  /// [editSpec] 편집 옵션 정보
  /// [generateWithFFmpeg] FFmpeg 기반 썸네일 생성 콜백
  /// [generateWithLibrary] 라이브러리 기반 썸네일 생성 콜백 (VideoThumbnail/VideoCompress 등)
  static Future<File?> generateThumbnail({
    required String videoPath,
    int quality = 50,
    int position = 500,
    VideoTrimSpec? trimSpec,
    VideoEditSpec? editSpec,
    Future<File?> Function({
      required String videoPath,
      required int quality,
      required VideoTrimSpec? trimSpec,
      required VideoEditSpec? editSpec,
    })?
    generateWithFFmpeg,
    Future<File?> Function({
      required String videoPath,
      required int quality,
      required int position,
    })?
    generateWithLibrary,
  }) async {
    try {
      debugPrint(
        '[VideoUploadUtils] 썸네일 생성 시작: $videoPath (quality=$quality, position=${position}ms)',
      );

      // trim/edit spec이 있으면 FFmpeg로 썸네일 생성
      if (trimSpec != null || editSpec != null) {
        if (generateWithFFmpeg != null) {
          return await generateWithFFmpeg(
            videoPath: videoPath,
            quality: quality,
            trimSpec: trimSpec,
            editSpec: editSpec,
          );
        }
      }

      // 라이브러리 기반 썸네일 생성
      if (generateWithLibrary != null) {
        return await generateWithLibrary(
          videoPath: videoPath,
          quality: quality,
          position: position,
        );
      }

      debugPrint('[VideoUploadUtils] 썸네일 생성 콜백이 제공되지 않음');
      return null;
    } catch (e) {
      debugPrint('[VideoUploadUtils] 썸네일 생성 실패: $e');
      return null;
    }
  }

  /// 비디오 압축
  ///
  /// FFmpeg를 사용한 H.264 재인코딩을 수행합니다.
  /// 외부 구현체를 콜백으로 받아 처리합니다.
  ///
  /// [videoPath] 원본 비디오 파일 경로
  /// [cancellationToken] 취소 토큰
  /// [trimSpec] 트림 구간 정보
  /// [editSpec] 편집 옵션 정보
  /// [compressWithFFmpeg] FFmpeg 기반 압축 콜백
  static Future<File?> compressVideo({
    required String videoPath,
    CancellationToken? cancellationToken,
    VideoTrimSpec? trimSpec,
    VideoEditSpec? editSpec,
    required Future<File?> Function({
      required String videoPath,
      required String outputPath,
      required VideoTrimSpec? trimSpec,
      required VideoEditSpec? editSpec,
      required CancellationToken cancellationToken,
    })
    compressWithFFmpeg,
  }) async {
    final compressionId =
        '${videoPath}_${DateTime.now().millisecondsSinceEpoch}';
    final token = cancellationToken ?? CancellationToken();
    _activeCompressions[compressionId] = token;

    try {
      // 취소 확인
      if (token.isCancelled) {
        debugPrint('[VideoUploadUtils] 압축이 이미 취소됨');
        _activeCompressions.remove(compressionId);
        return null;
      }

      final originalSize = await File(videoPath).length();
      debugPrint(
        '[VideoUploadUtils] 원본 크기: ${(originalSize / 1024 / 1024).toStringAsFixed(2)}MB',
      );

      // 임시 출력 파일 경로 생성
      final tempDir = Directory.systemTemp;
      final outputPath =
          '${tempDir.path}/processed_${DateTime.now().millisecondsSinceEpoch}.mp4';

      // FFmpeg 압축 실행
      final outputFile = await compressWithFFmpeg(
        videoPath: videoPath,
        outputPath: outputPath,
        trimSpec: trimSpec,
        editSpec: editSpec,
        cancellationToken: token,
      );

      // 취소 확인
      if (token.isCancelled) {
        debugPrint('[VideoUploadUtils] 압축이 취소됨');
        if (outputFile != null && await outputFile.exists()) {
          try {
            await outputFile.delete();
          } catch (_) {}
        }
        _activeCompressions.remove(compressionId);
        return null;
      }

      if (outputFile == null || !await outputFile.exists()) {
        debugPrint('[VideoUploadUtils] 압축 실패 - 출력 파일 없음');
        _activeCompressions.remove(compressionId);
        return null;
      }

      final compressedSize = await outputFile.length();
      final compressionRatio = (1 - compressedSize / originalSize) * 100;

      debugPrint('[VideoUploadUtils] ✅ 압축 완료!');
      debugPrint(
        '[VideoUploadUtils] 압축 크기: ${(compressedSize / 1024 / 1024).toStringAsFixed(2)}MB',
      );
      debugPrint(
        '[VideoUploadUtils] 압축률: ${compressionRatio.toStringAsFixed(1)}%',
      );

      // 압축 후 크기가 300MB를 초과하면 null 반환
      if (compressedSize > maxVideoSizeBytes) {
        debugPrint(
          '[VideoUploadUtils] ⚠️ 압축 후에도 파일이 너무 큽니다 (${(compressedSize / 1024 / 1024).toStringAsFixed(2)}MB > ${maxVideoSizeMB}MB)',
        );
        try {
          await outputFile.delete();
        } catch (_) {}
        _activeCompressions.remove(compressionId);
        return null;
      }

      _activeCompressions.remove(compressionId);
      return outputFile;
    } catch (e) {
      debugPrint('[VideoUploadUtils] 비디오 압축 중 오류: $e');
      _activeCompressions.remove(compressionId);
      return null;
    }
  }

  /// 모든 진행 중인 압축 취소
  static void cancelAllCompressions() {
    debugPrint('[VideoUploadUtils] 모든 압축 취소 요청');
    for (final token in _activeCompressions.values) {
      token.cancel();
    }
    _activeCompressions.clear();
  }

  /// 에러 메시지를 사용자 친화적으로 변환
  static String buildErrorMessage(Object? err) {
    String message = '영상 업로드에 실패했습니다.';
    try {
      if (err is HttpException) {
        message = err.message;
      } else if (err is DioException) {
        final data = err.response?.data;
        if (data is String && data.isNotEmpty) {
          message = data;
        } else if (data is Map<String, dynamic>) {
          message =
              (data['message']?.toString() ??
              data['error']?.toString() ??
              message);
        } else {
          message = err.message ?? message;
        }
      } else if (err != null) {
        message = err.toString();
      }
    } catch (_) {}

    final lower = message.toLowerCase();

    // 1. 파일 크기 초과
    final tooLarge =
        lower.contains('400') ||
        lower.contains('413') ||
        lower.contains('payload too large') ||
        lower.contains('request entity too large') ||
        lower.contains('file too large') ||
        lower.contains('too large') ||
        lower.contains('size limit') ||
        lower.contains('용량 초과') ||
        lower.contains('너무 큽') ||
        lower.contains('크기가 너무 큽') ||
        lower.contains('파일 크기가');
    if (tooLarge) {
      return '파일이 너무 큽니다\n최대 ${maxVideoSizeMB}MB까지만 업로드 가능합니다.';
    }

    // 2. 파일 형식 오류
    final formatError =
        lower.contains('validation_error') ||
        lower.contains('형식의 동영상') ||
        lower.contains('video/mp4') ||
        lower.contains('형식') ||
        lower.contains('format');
    if (formatError) {
      return '지원하지 않는 파일 형식입니다\nmp4, mov, m4v 형식의 영상만 업로드 가능합니다';
    }

    // 3. 서버 메시지가 무의미/누락일 때
    final looksNullish =
        lower.contains('video upload failed null') ||
        lower.contains('null: null') ||
        lower.trim() == 'null' ||
        message.trim().isEmpty;
    if (looksNullish) {
      return '업로드에 실패했습니다.\n네트워크상태를 확인해주세요';
    }

    // 4. 기타 에러
    return '영상 업로드에 실패했습니다.\n잠시 후 다시 시도해주세요';
  }

  /// 🎯 FFmpeg 명령어 구성 헬퍼
  ///
  /// trim+edit+압축을 한 번에 처리하는 FFmpeg 명령어를 생성합니다.
  ///
  /// [videoPath] 입력 비디오 파일 경로
  /// [outputPath] 출력 비디오 파일 경로
  /// [trimSpec] 트림 구간 정보
  /// [editSpec] 편집 옵션 정보
  static String buildFFmpegCommand({
    required String videoPath,
    required String outputPath,
    VideoTrimSpec? trimSpec,
    VideoEditSpec? editSpec,
  }) {
    final List<String> inputArgs = [];
    final List<String> videoFilters = [];
    final List<String> outputArgs = [];

    // 1. 입력 파일
    inputArgs.add('-i "$videoPath"');

    // 2. 트림 처리
    if (trimSpec != null) {
      final startSeconds = trimSpec.startSeconds;
      final duration = trimSpec.endSeconds - trimSpec.startSeconds;
      if (startSeconds > 0) {
        inputArgs.insert(0, '-ss ${startSeconds.toStringAsFixed(3)}');
      }
      if (duration > 0) {
        inputArgs.add('-t ${duration.toStringAsFixed(3)}');
      }
    }

    // 3. 비디오 필터 구성
    if (editSpec != null) {
      final filters = <String>[];

      // 회전 처리 (90도 단위)
      if (editSpec.rotationQuarterTurns > 0) {
        final turns = editSpec.rotationQuarterTurns % 4;
        if (turns == 1) {
          filters.add('transpose=1');
        } else if (turns == 2) {
          filters.add('transpose=1,transpose=1');
        } else if (turns == 3) {
          filters.add('transpose=2');
        }
      }

      // 미세 회전 (도 단위)
      if (editSpec.rotation != 0) {
        final radians = editSpec.rotation * math.pi / 180;
        filters.add('rotate=$radians:fillcolor=black@0:ow=iw:oh=ih');
      }

      // 플립 처리
      if (editSpec.flipHorizontal) filters.add('hflip');
      if (editSpec.flipVertical) filters.add('vflip');

      // 크롭 처리
      if (editSpec.cropRectImage != null) {
        final rect = editSpec.cropRectImage!;
        final w = rect.width.round();
        final h = rect.height.round();
        final x = rect.left.round();
        final y = rect.top.round();
        filters.add('crop=$w:$h:$x:$y');
      }

      // 밝기, 대비, 채도 조정
      final adjustments = <String>[];
      if (editSpec.brightness != 0.0) {
        final val = (editSpec.brightness / 100.0).clamp(-1.0, 1.0);
        adjustments.add('brightness=$val');
      }
      if (editSpec.contrast != 0.0) {
        final val = (1.0 + editSpec.contrast / 100.0).clamp(0.0, 2.0);
        adjustments.add('contrast=$val');
      }
      if (editSpec.saturation != 0.0) {
        final val = (1.0 + editSpec.saturation / 100.0).clamp(0.0, 2.0);
        adjustments.add('saturation=$val');
      }
      if (adjustments.isNotEmpty) {
        filters.add('eq=${adjustments.join(":")}');
      }

      // 휘도 조정
      if (editSpec.luminance != 0.0) {
        final gamma = (1.0 + editSpec.luminance / 100.0).clamp(0.1, 3.0);
        filters.add('eq=gamma_r=$gamma:gamma_g=$gamma:gamma_b=$gamma');
      }

      // 노출 조정
      if (editSpec.exposure != 0.0) {
        final exposure = (editSpec.exposure / 100.0 * 3.0).clamp(-3.0, 3.0);
        if (exposure > 0) {
          final blackPoint = (exposure / 3.0 * 0.1).clamp(0.0, 0.1);
          filters.add(
            'colorlevels=rimin=$blackPoint:gimin=$blackPoint:bimin=$blackPoint',
          );
        } else {
          final whitePoint = (1.0 + exposure / 3.0 * 0.1).clamp(0.9, 1.0);
          filters.add(
            'colorlevels=rimax=$whitePoint:gimax=$whitePoint:bimax=$whitePoint',
          );
        }
      }

      // 선명도
      if (editSpec.sharpness > 0.0) {
        final amount = (editSpec.sharpness / 100.0 * 1.5).clamp(0.0, 2.0);
        filters.add('unsharp=5:5:$amount');
      }

      // 색온도
      if (editSpec.temperature != 0.0) {
        final val = (editSpec.temperature / 100.0).clamp(-1.0, 1.0);
        filters.add('colorbalance=rs=$val:gs=0:bs=${-val}');
      }

      // 흐림 효과
      if (editSpec.blur > 0.0) {
        final radius = (editSpec.blur / 100.0 * 20.0).clamp(0.0, 20.0);
        filters.add('boxblur=luma_radius=$radius:luma_power=1');
      }

      // 비네팅 효과
      if (editSpec.vignette > 0.0) {
        final intensity = (editSpec.vignette / 100.0).clamp(0.0, 1.0);
        final aspect = 1.0 - (intensity * 0.5);
        filters.add('vignette=PI/4:aspect=$aspect:mode=0');
      }

      // 재생 속도 조절 (비디오)
      if (editSpec.playbackSpeed != 1.0 && editSpec.playbackSpeed > 0) {
        final ptsScale = 1.0 / editSpec.playbackSpeed;
        filters.add('setpts=${ptsScale.toStringAsFixed(6)}*PTS');
      }

      if (filters.isNotEmpty) {
        videoFilters.add('-vf "${filters.join(",")}"');
      }

      // 재생 속도 조절 (오디오)
      if (editSpec.playbackSpeed != 1.0 && editSpec.playbackSpeed > 0) {
        final speed = editSpec.playbackSpeed.clamp(0.5, 2.0);
        if (speed != 1.0) {
          videoFilters.add('-af "atempo=$speed"');
        }
      }
    }

    // 4. 출력 인코딩 옵션 (H.264, 고품질)
    outputArgs.addAll([
      '-vcodec libx264',
      '-preset veryfast',
      '-crf 20',
      '-x264opts keyint=24:min-keyint=24:no-scenecut',
      '-pix_fmt yuv420p',
      '-profile:v main',
      '-level 3.1',
      '-acodec aac',
      '-movflags +faststart',
      '-y',
      '"$outputPath"',
    ]);

    // 명령어 조합
    final commandParts = <String>[];
    commandParts.addAll(inputArgs);
    commandParts.addAll(videoFilters);
    commandParts.addAll(outputArgs);

    return commandParts.join(' ');
  }
}
