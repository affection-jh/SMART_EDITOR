import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:super_editor/super_editor.dart';
import '../../editor/component/clip_component.dart';
import '../../editor/component/divider_component.dart';
import '../../editor/component/link_component.dart';
import '../../editor/component/pageview_image_component.dart';
import '../../editor/component/row_image_component.dart';
import '../../editor/component/paragraph_component.dart';
import '../../editor/component/single_image_component.dart';
import '../../editor/data/draft.dart';
import '../../editor/service/document_restore_service.dart';
import '../../editor/service/drag_service.dart';
import '../../editor/service/editor_service.dart';
import '../../editor/service/post_reader_scroll_preload_service.dart';
import '../../editor/style/style_sheet.dart';
import '../../editor/utils/scrollbar_util.dart';
import '../../editor/postreader/post_reader_appbar.dart';
import '../../editor/postreader/post_reader_bottombar.dart';

/// 읽기 전용: DraftData 기반으로 문서를 렌더링합니다.
class PostReaderScreen extends StatefulWidget {
  const PostReaderScreen({super.key, required this.draft});
  final DraftData draft;

  @override
  State<PostReaderScreen> createState() => _PostReaderScreenState();
}

class _PostReaderScreenState extends State<PostReaderScreen> {
  // 문서 및 에디터
  late MutableDocument _document;
  late final MutableDocumentComposer _composer;
  late Editor _editor;
  late EditorService _editorService;
  late DragService _dragService;
  late final FocusNode _readOnlyFocus;

  // UI 상태
  final ScrollController _scrollCtrl = ScrollController();
  final GlobalKey _layoutKey = GlobalKey();
  bool _showAppBar = true;
  bool _showBottomBar = true;
  double _currentScrollOffset = 0.0;
  int _bottomBarAnimationDuration = 300;

  // 프리로드
  final PostReaderScrollPreloadService _scrollPreloadService =
      PostReaderScrollPreloadService();

  // 컴포넌트 빌더 캐싱
  List<ComponentBuilder>? _cachedComponentBuilders;
  double? _cachedScreenWidth;
  bool? _cachedIsDarkMode;

  @override
  void initState() {
    super.initState();
    _initializeDocument();
    _initializeServices();
    _scrollCtrl.addListener(_onScroll);
  }

  /// 문서 초기화
  void _initializeDocument() {
    final documentRestoreService = DocumentRestoreService();
    _document = documentRestoreService.restoreFromDraftData(widget.draft);
  }

  /// 서비스 초기화
  void _initializeServices() {
    _composer = MutableDocumentComposer();
    _editor = createDefaultDocumentEditor(
      document: _document,
      composer: _composer,
    );
    _editorService = EditorService(
      editor: _editor,
      document: _document,
      enableInitialStateSave: false,
    );
    _editorService.setDocumentLayoutKey(_layoutKey);
    _dragService = DragService(editorService: _editorService);
    _readOnlyFocus = FocusNode(canRequestFocus: false);
  }

  /// 스크롤 리스너
  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;

    final offset = _scrollCtrl.offset;
    final delta = offset - _currentScrollOffset;
    const threshold = 10.0;

    bool nextShowAppBar = _showAppBar;
    if (delta < -threshold) {
      nextShowAppBar = true;
    } else if (delta > threshold) {
      nextShowAppBar = false;
    }

    if (nextShowAppBar != _showAppBar || offset != _currentScrollOffset) {
      setState(() {
        _showAppBar = nextShowAppBar;
        _showBottomBar = nextShowAppBar;
        _currentScrollOffset = offset;
        _bottomBarAnimationDuration = 300;
      });
    }

    // 프리로드 트리거
    if (delta > threshold && !_scrollPreloadService.isPreloading) {
      _scrollPreloadService.preloadNextBatch(
        draft: widget.draft,
        context: context,
        mounted: () => mounted,
      );
    }
  }

  /// 컴포넌트 빌더 생성
  List<ComponentBuilder> _buildComponentBuilders(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    if (_cachedComponentBuilders != null &&
        _cachedScreenWidth == screenWidth &&
        _cachedIsDarkMode == isDarkMode) {
      return _cachedComponentBuilders!;
    }

    final builders = [
      SingleImageComponentBuilder(
        screenWidth: screenWidth,
        dragService: _dragService,
        isEditing: false,
        isDarkMode: isDarkMode,
      ),
      RowImageComponentBuilder(
        screenWidth: screenWidth,
        dragService: _dragService,
        isEditing: false,
        isDarkMode: isDarkMode,
      ),
      PageViewImageComponentBuilder(
        screenWidth: screenWidth,
        dragService: _dragService,
        isEditing: false,
        isDarkMode: isDarkMode,
      ),
      LinkComponentBuilder(isEditing: false, isDarkMode: isDarkMode),
      DividerComponentBuilder(),
      ClipComponentBuilder(
        screenWidth: screenWidth,
        dragService: _dragService,
        isDarkMode: isDarkMode,
      ),
      CustomParagraphComponentBuilder(
        dragService: _dragService,
        editorService: _editorService,
        isEditing: false,
      ),
    ];

    _cachedComponentBuilders = builders;
    _cachedScreenWidth = screenWidth;
    _cachedIsDarkMode = isDarkMode;

    return builders;
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _readOnlyFocus.dispose();
    _editorService.dispose();
    _scrollPreloadService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final barHeight = kToolbarHeight + MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: theme.colorScheme.background,
      body: Stack(
        children: [
          // 메인 콘텐츠
          ScrollbarUtil.buildScrollbar(
            controller: _scrollCtrl,
            child: CustomScrollView(
              controller: _scrollCtrl,
              slivers: [
                // 상단 여백
                SliverToBoxAdapter(child: SizedBox(height: barHeight + 20)),

                // 문서
                SliverToBoxAdapter(
                  child: Builder(
                    builder: (context) {
                      return SuperEditor(
                        editor: _editor,
                        stylesheet: buildCustomStylesheet(
                          context,
                          isReadOnly: true,
                        ),
                        selectionStyle: SelectionStyles(
                          selectionColor: Colors.transparent,
                          highlightEmptyTextBlocks: false,
                        ),
                        componentBuilders: _buildComponentBuilders(context),
                        documentLayoutKey: _layoutKey,
                        focusNode: _readOnlyFocus,
                        gestureMode: DocumentGestureMode.mouse,
                      );
                    },
                  ),
                ),

                // 하단 여백
                SliverToBoxAdapter(child: SizedBox(height: 100)),
              ],
            ),
          ),

          // 앱바
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: PostReaderAppBar(
              showAppBar: _showAppBar,
              title: widget.draft.title,
              scrollOffset: _currentScrollOffset,
              onBack: () => Navigator.of(context).pop(),
              animationDuration: _bottomBarAnimationDuration,
            ),
          ),

          // 바텀바
          PostReaderBottomBar(
            showBottomBar: _showBottomBar,
            animationDuration: _bottomBarAnimationDuration,
            likeCount: 0,
            commentCount: 0,
            isLiked: false,
          ),
        ],
      ),
    );
  }
}
