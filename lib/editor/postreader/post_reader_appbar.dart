import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// PostReader 앱바
/// 스크롤에 따라 표시/숨김을 처리합니다.
class PostReaderAppBar extends StatelessWidget implements PreferredSizeWidget {
  final bool showAppBar;
  final String title;
  final double scrollOffset;
  final VoidCallback onBack;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final int animationDuration;

  // 아이콘 설정 (icon 또는 svgPath 중 하나만 제공)
  final IconData? backIcon;
  final String? backSvgPath;
  final IconData? editIcon;
  final String? editSvgPath;
  final IconData? deleteIcon;
  final String? deleteSvgPath;

  const PostReaderAppBar({
    super.key,
    required this.showAppBar,
    required this.title,
    required this.scrollOffset,
    required this.onBack,
    this.onEdit,
    this.onDelete,
    this.animationDuration = 300,
    this.backIcon,
    this.backSvgPath,
    this.editIcon,
    this.editSvgPath,
    this.deleteIcon,
    this.deleteSvgPath,
  }) : assert(
         (backIcon != null) != (backSvgPath != null),
         'backIcon 또는 backSvgPath 중 하나만 제공해야 합니다.',
       ),
       assert(
         editIcon == null || editSvgPath == null,
         'editIcon과 editSvgPath를 동시에 제공할 수 없습니다.',
       ),
       assert(
         deleteIcon == null || deleteSvgPath == null,
         'deleteIcon과 deleteSvgPath를 동시에 제공할 수 없습니다.',
       );

  @override
  Size get preferredSize => Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bgColor = theme.colorScheme.surface;
    final topPadding = MediaQuery.paddingOf(context).top;
    final barHeight = kToolbarHeight + topPadding;

    return AnimatedContainer(
      duration: Duration(milliseconds: animationDuration),
      curve: Curves.easeInOut,
      height: showAppBar ? barHeight : 0,
      child: Container(
        color: bgColor,
        child: SafeArea(
          bottom: false,
          child: Container(
            height: kToolbarHeight,
            padding: EdgeInsets.only(top: topPadding),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // 왼쪽: 뒤로가기 버튼
                IconButton(
                  onPressed: onBack,
                  icon: _buildIcon(
                    icon: backIcon ?? Icons.arrow_back_ios_new_rounded,
                    svgPath: backSvgPath,
                    size: 24,
                    color: theme.colorScheme.onSurface.withOpacity(0.75),
                  ),
                ),

                // 중앙: 제목 (스크롤 오프셋에 따라 표시)
                if (scrollOffset > 50)
                  Expanded(
                    child: Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  )
                else
                  const Spacer(),

                // 오른쪽: 액션 버튼들
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (onEdit != null)
                      IconButton(
                        onPressed: onEdit,
                        icon: _buildIcon(
                          icon: editIcon ?? Icons.edit_outlined,
                          svgPath: editSvgPath,
                          size: 24,
                          color: theme.colorScheme.onSurface.withOpacity(0.75),
                        ),
                      ),
                    if (onDelete != null)
                      IconButton(
                        onPressed: onDelete,
                        icon: _buildIcon(
                          icon: deleteIcon ?? Icons.delete_outline,
                          svgPath: deleteSvgPath,
                          size: 24,
                          color: theme.colorScheme.error,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 아이콘 또는 SVG를 빌드하는 헬퍼 메서드
  Widget _buildIcon({
    IconData? icon,
    String? svgPath,
    required double size,
    required Color color,
  }) {
    if (svgPath != null) {
      return SvgPicture.asset(
        svgPath,
        width: size,
        height: size,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      );
    }
    return Icon(icon, size: size, color: color);
  }
}
