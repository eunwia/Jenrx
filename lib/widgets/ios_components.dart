import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Push a screen using native iOS slide transition and swipe-back gesture.
Future<T?> pushIos<T>(BuildContext context, Widget page) {
  return Navigator.push<T>(
    context,
    CupertinoPageRoute<T>(builder: (_) => page),
  );
}

/// Native iOS confirmation dialog for destructive or important actions.
Future<bool> showIosConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  String confirmLabel = 'Delete',
  String cancelLabel = 'Cancel',
  bool isDestructive = true,
}) async {
  final result = await showCupertinoDialog<bool>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: Text(title),
      content: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(message),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(cancelLabel),
        ),
        CupertinoDialogAction(
          isDestructiveAction: isDestructive,
          isDefaultAction: !isDestructive,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result == true;
}

/// Apple Settings / Health style rounded-square icon badge.
class IosIconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;
  final bool filled;

  const IosIconBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 32,
    this.iconSize = 18,
    this.filled = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: filled ? color : color.withValues(alpha: isDark ? 0.22 : 0.13),
        borderRadius: BorderRadius.circular(size * 0.26),
      ),
      child: Icon(
        icon,
        size: iconSize,
        color: filled ? Colors.white : color,
      ),
    );
  }
}

/// iOS-style circular icon button for navigation bar actions.
class IosNavIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;
  final Color? color;
  final String? tooltip;

  const IosNavIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.color,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final btn = CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size(36, 36),
      onPressed: onPressed,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : Colors.white,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 19,
          color: color ?? (isDark ? AppColors.primaryDark : AppColors.primary),
        ),
      ),
    );
    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: btn);
    }
    return btn;
  }
}

/// Apple Health / iOS 18 Large Title header block placed at the top of scrollable screens.
class IosLargeTitleBar extends StatelessWidget {
  final String title;
  final String? kicker;
  final List<Widget> actions;

  const IosLargeTitleBar({
    super.key,
    required this.title,
    this.kicker,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (kicker != null) ...[
                  Text(
                    kicker!.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      color: AppColors.textSecondary(isDark),
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.9,
                    height: 1.1,
                    color: AppColors.textPrimary(isDark),
                  ),
                ),
              ],
            ),
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(width: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int i = 0; i < actions.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  actions[i],
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Apple Health / Activity-style animated circular progress ring.
class HealthProgressRing extends StatelessWidget {
  final double progress;
  final double size;
  final double strokeWidth;
  final Color color;
  final Color? secondaryColor;
  final Widget? center;

  const HealthProgressRing({
    super.key,
    required this.progress,
    this.size = 96,
    this.strokeWidth = 10,
    required this.color,
    this.secondaryColor,
    this.center,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final trackColor = color.withValues(alpha: isDark ? 0.22 : 0.14);

    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: progress.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) {
          return CustomPaint(
            painter: _HealthRingPainter(
              progress: value,
              strokeWidth: strokeWidth,
              color: color,
              secondaryColor: secondaryColor ?? color,
              trackColor: trackColor,
            ),
            child: Center(child: center),
          );
        },
      ),
    );
  }
}

class _HealthRingPainter extends CustomPainter {
  final double progress;
  final double strokeWidth;
  final Color color;
  final Color secondaryColor;
  final Color trackColor;

  _HealthRingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.color,
    required this.secondaryColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0.001) return;

    final sweepAngle = 2 * math.pi * progress;
    final gradient = SweepGradient(
      startAngle: -math.pi / 2,
      endAngle: -math.pi / 2 + 2 * math.pi,
      colors: [color, secondaryColor, color],
      stops: const [0.0, 0.65, 1.0],
      transform: const GradientRotation(-math.pi / 2),
    );

    final progressPaint = Paint()
      ..shader = gradient.createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, -math.pi / 2, sweepAngle, false, progressPaint);
  }

  @override
  bool shouldRepaint(covariant _HealthRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor;
  }
}

/// Frosted translucent iOS 18 Tab Bar with BackdropFilter blur.
class IosFrostedTabBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<IosTabItem> items;
  final VoidCallback? onCenterAction;
  final String? centerActionTooltip;

  const IosFrostedTabBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
    this.onCenterAction,
    this.centerActionTooltip,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final mid = items.length ~/ 2;

    Widget buildTab(int index) {
      final item = items[index];
      final selected = index == currentIndex;
      final activeColor =
          item.activeColor ?? (isDark ? AppColors.primaryDark : AppColors.primary);
      final inactiveColor =
          isDark ? AppColors.darkTextTertiary : AppColors.lightTextTertiary;

      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onTap(index),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                selected ? item.activeIcon : item.icon,
                size: 24,
                color: selected ? activeColor : inactiveColor,
              ),
              const SizedBox(height: 2),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  letterSpacing: -0.1,
                  color: selected ? activeColor : inactiveColor,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final primary = isDark ? AppColors.primaryDark : AppColors.primary;
    Widget? centerButton;
    if (onCenterAction != null) {
      final btn = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onCenterAction,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: primary,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: primary.withValues(alpha: isDark ? 0.35 : 0.28),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(
              CupertinoIcons.add,
              size: 24,
              color: Colors.white,
            ),
          ),
        ),
      );
      centerButton = centerActionTooltip != null
          ? Tooltip(message: centerActionTooltip!, child: btn)
          : btn;
    }

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          padding: EdgeInsets.only(bottom: bottomInset),
          decoration: BoxDecoration(
            color: (isDark ? const Color(0xFF141416) : const Color(0xFFF9F9FB))
                .withValues(alpha: isDark ? 0.84 : 0.86),
            border: Border(
              top: BorderSide(
                color: AppColors.separator(isDark).withValues(alpha: isDark ? 0.55 : 0.45),
                width: 0.5,
              ),
            ),
          ),
          child: SizedBox(
            height: 58,
            child: Row(
              children: [
                for (int i = 0; i < mid; i++) buildTab(i),
                if (centerButton != null) centerButton,
                for (int i = mid; i < items.length; i++) buildTab(i),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class IosTabItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final Color? activeColor;

  const IosTabItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.activeColor,
  });
}
