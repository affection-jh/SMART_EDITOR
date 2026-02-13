import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import '../theme/app_theme.dart';
import 'editor/config/emum_config.dart';
import 'editor/data/draft.dart';
import 'editor/postwrite/postwrite_appbar.dart';
import 'editor/postwrite/postwrite_screen.dart';
import 'editor/postreader/post_reader_screen.dart';
import 'editor/service/post_export_service.dart';
import 'upload/upload_init.dart';
import 'upload/service/upload_service.dart';

/// 테스트용 초기 드래프트 데이터
DraftData _initialDraftData() {
  final now = DateTime.now();
  final content = {
    'title': '테스트 제목',
    'content': {
      'nodes': [
        {
          'id': 'title_1',
          'type': 'paragraph',
          'text': '테스트 제목',
          'isTitle': true,
        },
        {'id': 'para_1', 'type': 'paragraph', 'text': '본문 내용입니다.'},
      ],
    },
  };
  return DraftData(
    id: 'draft_test_1',
    title: '테스트 제목',
    content: jsonEncode(content),
    createdAt: now,
    updatedAt: now,
    visibility: AccessLevel.public,
    thumbnailUrl: null,
  );
}

/// 호스트 앱에서 설정할 API 기본 URL
const _apiBaseUrl = 'https://api.doppy.app';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final uploadService = await UploadInit.ensureInitialized(
    apiBaseUrl: _apiBaseUrl,
  );
  runApp(MyApp(uploadService: uploadService));
}

class MyApp extends StatelessWidget {
  final UploadService uploadService;

  const MyApp({super.key, required this.uploadService});

  @override
  Widget build(BuildContext context) {
    final uploadService = this.uploadService;
    late final OnPublishCallback onPublish;
    onPublish =
        (
          BuildContext navContext, {
          required String title,
          required String? thumbnailImageUrl,
          required String accessLevel,
          required String exportedJson,
          bool isEditMode = false,
          String? existingPostId,
        }) async {
          final payload = PostExporter.buildPublishPayload(
            title: title,
            thumbnailImageUrl: thumbnailImageUrl,
            accessLevel: accessLevel,
            exportedJson: exportedJson,
          );
          debugPrint(
            '발행 페이로드 (${isEditMode ? "수정" : "생성"}): ${jsonEncode(payload)}',
          );

          void pushReader(DraftData draft) {
            if (!navContext.mounted) return;
            Navigator.of(navContext).push(
              MaterialPageRoute(
                builder: (_) => PostReaderScreen(
                  draft: draft,
                  onEdit: (editDraft) {
                    Navigator.of(navContext).push(
                      MaterialPageRoute(
                        builder: (_) => PostwriteScreen(
                          draftData: editDraft,
                          isEditMode: true,
                          networkMode: false,
                          enableAutoSave: true,
                          uploadService: uploadService,
                          autoSaveInterval: const Duration(seconds: 30),
                          onPublish: onPublish,
                        ),
                      ),
                    );
                  },
                ),
              ),
            );
          }

          if (isEditMode) {
            // TODO: 수정 API 호출 (existingPostId, payload)
            if (!navContext.mounted) return;
            final now = DateTime.now();
            final draft = DraftData(
              id: existingPostId ?? 'unknown',
              title: (payload['title'] as String?) ?? '',
              content: jsonEncode(payload),
              createdAt: now,
              updatedAt: now,
              visibility: (payload['accessLevel'] == 'private')
                  ? AccessLevel.private
                  : AccessLevel.public,
              thumbnailUrl: payload['thumbnailImageUrl'] as String?,
            );
            pushReader(draft);
            return;
          }

          final now = DateTime.now();
          final draft = DraftData(
            id: 'reader_${now.millisecondsSinceEpoch}',
            title: (payload['title'] as String?) ?? '',
            content: jsonEncode(payload),
            createdAt: now,
            updatedAt: now,
            visibility: (payload['accessLevel'] == 'private')
                ? AccessLevel.private
                : AccessLevel.public,
            thumbnailUrl: payload['thumbnailImageUrl'] as String?,
          );
          pushReader(draft);
        };

    return MaterialApp(
      title: 'Flutter Demo',
      theme: AppTheme.darkTheme,
      darkTheme: AppTheme.darkTheme,
      debugShowCheckedModeBanner: false,
      locale: const Locale('ko', 'KR'),
      supportedLocales: const [Locale('ko', 'KR'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: PostwriteScreen(
        networkMode: true,
        enableAutoSave: true,
        draftData: _initialDraftData(),
        onPublish: onPublish,
        uploadService: uploadService,
        autoSaveInterval: const Duration(seconds: 30),
      ),
    );
  }
}
