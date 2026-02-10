import 'dart:ui';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../../editor/data/draft.dart';
import '../../editor/service/editor_service.dart';
import '../../editor/utils/dialog_util.dart';
import '../utils/editor_localization.dart';
import '../../editor/service/post_export_service.dart';
import '../../editor/component/clip_component.dart';
import '../../editor/service/node_component_service.dart';
import 'undo_redo_buttons.dart';

class PostwriteAppBar extends StatelessWidget implements PreferredSizeWidget {
  final DraftData? draftData;
  final VoidCallback? onLoadDraft;
  final EditorService editorService;
  final Future<bool> Function()? onSaveDraft;
  final bool networkMode;

  const PostwriteAppBar({
    super.key,
    required this.editorService,
    required this.networkMode,
    this.draftData,
    this.onSaveDraft,
    this.onLoadDraft,
  });

  Future<void> _onNextButtonTapped(BuildContext context) async {
    // 업로드 중인 미디어가 있으면 진행 차단
    if (networkMode && editorService.hasUnuploadedMedia()) {
      await DialogUtils.showInfoDialog(
        context,
        title: context.tr('editor_wait_for_media_upload'),
        message: context.tr('editor_media_still_uploading'),
      );
      return;
    }

    // 본문 검증
    if (!editorService.hasNonEmptyBody(context: context)) {
      await DialogUtils.showInfoDialog(
        context,
        title: context.tr('editor_enter_content_first'),
        message: context.tr('editor_body_required'),
      );
      return;
    }

    final sessionKey = draftData?.id ?? 'draft_temp';
    muteAllVideos();
    NodeComponentService().selectNode(null);

    // 문서 내보내기
    String json;
    try {
      json = PostExporter.exportToJsonString(
        pretty: true,
        forPublishing: networkMode,
        // 로컬 모드에서는 "업로드 없음"이 정상 플로우이므로 로컬 경로를 그대로 페이로드에 포함한다.
        allowPartialUpload: !networkMode,
        editorService: editorService,
      );
    } catch (e) {
      await DialogUtils.showInfoDialog(
        context,
        title: context.tr('editor_error'),
        message: context.tr('editor_error_occurred'),
      );

      return;
    }

    // DraftData 메타데이터 주입
    try {
      final map = jsonDecode(json) as Map<String, dynamic>;
      final title = (draftData?.title ?? '').trim();
      final thumbnailUrl = (draftData?.thumbnailUrl ?? '').trim();
      if (title.isNotEmpty) map['title'] = title;
      if (thumbnailUrl.isNotEmpty) map['thumbnailImageUrl'] = thumbnailUrl;
      json = jsonEncode(map);
    } catch (_) {}

    debugPrint('json: $json');
    debugPrint('sessionKey: $sessionKey');
    debugPrint('draftData: ${draftData?.toJson()}');
    debugPrint('draftData: ${draftData?.visibility}');
    debugPrint('draftData: ${draftData?.thumbnailUrl}');
    debugPrint('draftData: ${draftData?.createdAt}');
    debugPrint('draftData: ${draftData?.updatedAt}');
    debugPrint('draftData: ${draftData?.id}');
    debugPrint('draftData: ${draftData?.title}');
    debugPrint('draftData: ${draftData?.content}');
    debugPrint('draftData: ${draftData?.toJson()}');

    // PostExportScreen으로 이동
    /*
    await Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        barrierDismissible: true,
        pageBuilder: (_, __, ___) => PostExportScreen(
          exported: json,
          sessionKey: sessionKey,
          initialAccessLevel: draftData?.visibility,
        ),
      ),
    );*/
  }

  @override
  Widget build(BuildContext context) {
    // ✅ 상태바 배경도 앱바 자체에서 칠한다(외부 TopPadding 의존 제거).
    final bgColor = Theme.of(context).colorScheme.surface;
    return Container(
      color: bgColor,
      child: SafeArea(
        bottom: false,
        child: ClipRRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              decoration: BoxDecoration(color: bgColor),
              height: kToolbarHeight,
              width: MediaQuery.of(context).size.width,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // 왼쪽 버튼들 (뒤로가기 + 언두/리두)
                  Row(
                    children: [
                      SizedBox(width: 4),
                      // 뒤로가기 버튼
                      IconButton(
                        onPressed: () async {
                          Navigator.of(context).maybePop();
                        },
                        icon: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 24,
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withOpacity(0.75),
                        ),
                      ),

                      UndoRedoButtons(
                        editorService: editorService,
                        defaultPadding: EdgeInsets.only(bottom: 4),
                        // androidPadding: ...,  // 필요 시 플랫폼별 조절
                        // iosPadding: ...,
                      ),
                    ],
                  ),

                  // 오른쪽 버튼들
                  Row(
                    children: [
                      // 더보기 메뉴
                      PopupMenuButton<String>(
                        icon: Icon(
                          Icons.more_horiz_rounded,
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withOpacity(0.6),
                          size: 20,
                        ),
                        offset: const Offset(45, 45),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        onSelected: (value) {
                          if (value == 'load') {
                            onLoadDraft?.call();
                          } else if (value == 'save') {
                            onSaveDraft?.call();
                          }
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'load',
                            child: Text(
                              context.tr('editor_load_draft'),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          PopupMenuItem(
                            value: 'save',
                            child: Text(
                              context.tr('editor_save_draft'),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),

                      // 다음 버튼
                      TextButton(
                        onPressed: () => _onNextButtonTapped(context),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                        ),
                        child: Text(
                          context.tr('editor_next'),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
