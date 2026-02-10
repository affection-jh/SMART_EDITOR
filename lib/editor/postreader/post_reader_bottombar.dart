import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// PostReader 바텀바
/// 확장성을 고려하여 좋아요/댓글 아이콘을 포함하지만 기능은 제거되었습니다.
class PostReaderBottomBar extends StatelessWidget {
  final bool showBottomBar;
  final int animationDuration;
  final VoidCallback? onLikeTap;
  final VoidCallback? onCommentTap;
  final int? likeCount;
  final int? commentCount;
  final bool isLiked;

  const PostReaderBottomBar({
    super.key,
    required this.showBottomBar,
    this.animationDuration = 300,
    this.onLikeTap,
    this.onCommentTap,
    this.likeCount,
    this.commentCount,
    this.isLiked = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return AnimatedPositioned(
      duration: Duration(milliseconds: animationDuration),
      curve: Curves.easeInOut,
      bottom: showBottomBar ? 0 : -kToolbarHeight - safeBottom,
      left: 0,
      right: 0,
      child: Container(
        color: theme.colorScheme.surface,
        padding: EdgeInsets.only(bottom: safeBottom),
        child: Container(
          height: kToolbarHeight,
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: theme.colorScheme.outline.withOpacity(0.1),
                width: 1,
              ),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              // 좋아요 버튼 (확장성 고려)
              if (likeCount != null)
                _ActionButton(
                  icon: isLiked ? Icons.favorite : Icons.favorite_border,
                  svgPath: null,
                  label: _formatCount(likeCount!),
                  color: isLiked ? Colors.red : null,
                  onTap: onLikeTap,
                ),

              // 댓글 버튼 (확장성 고려)
              if (commentCount != null)
                _ActionButton(
                  icon: Icons.comment_outlined,
                  svgPath: null,
                  label: _formatCount(commentCount!),
                  onTap: onCommentTap,
                ),

              // 공유 버튼 (확장성 고려)
              _ActionButton(
                icon: Icons.share_outlined,
                svgPath: null,
                label: '공유',
                onTap: null, // 추후 구현
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatCount(int count) {
    if (count == 0) return '';
    if (count < 1000) return count.toString();
    if (count < 1000000) return '${(count / 1000).toStringAsFixed(1)}K';
    return '${(count / 1000000).toStringAsFixed(1)}M';
  }
}

/// 액션 버튼 위젯
/// icon 또는 svgPath 중 하나를 제공해야 합니다.
class _ActionButton extends StatelessWidget {
  final IconData? icon;
  final String? svgPath;
  final String label;
  final Color? color;
  final VoidCallback? onTap;

  const _ActionButton({
    this.icon,
    this.svgPath,
    required this.label,
    this.color,
    this.onTap,
  }) : assert(
         (icon != null) != (svgPath != null),
         'icon 또는 svgPath 중 하나만 제공해야 합니다.',
       );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final iconColor = color ?? theme.colorScheme.onSurface.withOpacity(0.75);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null)
              Icon(icon, size: 24, color: iconColor)
            else if (svgPath != null)
              SvgPicture.asset(
                svgPath!,
                width: 24,
                height: 24,
                colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
              ),
            if (label.isNotEmpty) ...[
              const SizedBox(width: 4),
              Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(color: iconColor),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
