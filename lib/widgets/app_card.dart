import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Borderless Apple Health / iOS 18 grouped card surface.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? backgroundColor;
  final Border? border;
  final BorderRadius? borderRadius;
  final VoidCallback? onTap;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = EdgeInsets.zero,
    this.backgroundColor,
    this.border,
    this.borderRadius,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final r = borderRadius ?? BorderRadius.circular(16);

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: backgroundColor ?? defaultBg,
        borderRadius: r,
        border: border,
      ),
      child: ClipRRect(
        borderRadius: r,
        child: Material(
          color: Colors.transparent,
          child: onTap != null
              ? InkWell(
                  onTap: onTap,
                  splashFactory: NoSplash.splashFactory,
                  highlightColor: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
                  borderRadius: r,
                  child: Padding(
                    padding: padding,
                    child: child,
                  ),
                )
              : Padding(
                  padding: padding,
                  child: child,
                ),
        ),
      ),
    );
  }
}

/// Authentic iOS inset-grouped list section with hairline inset dividers.
class InsetGroupedSection extends StatelessWidget {
  final String? title;
  final Widget? trailing;
  final String? footnote;
  final List<Widget> children;
  final EdgeInsetsGeometry margin;
  final double dividerIndent;

  const InsetGroupedSection({
    super.key,
    this.title,
    this.trailing,
    this.footnote,
    required this.children,
    this.margin = const EdgeInsets.symmetric(vertical: 8),
    this.dividerIndent = 16,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final headerColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final dividerColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final defaultBg = isDark ? AppColors.darkCard : AppColors.lightCard;

    return Container(
      margin: margin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null || trailing != null) ...[
            Padding(
              padding: const EdgeInsets.only(left: 16, right: 8, bottom: 7),
              child: Row(
                children: [
                  if (title != null)
                    Expanded(
                      child: Text(
                        title!.toUpperCase(),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                          color: headerColor,
                        ),
                      ),
                    ),
                  if (trailing != null) trailing!,
                ],
              ),
            ),
          ],
          Container(
            decoration: BoxDecoration(
              color: defaultBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int i = 0; i < children.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 0.5,
                        thickness: 0.5,
                        color: dividerColor.withValues(alpha: isDark ? 0.7 : 0.55),
                        indent: dividerIndent,
                        endIndent: 0,
                      ),
                    children[i],
                  ],
                ],
              ),
            ),
          ),
          if (footnote != null) ...[
            Padding(
              padding: const EdgeInsets.only(left: 16, right: 16, top: 7),
              child: Text(
                footnote!,
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? AppColors.darkTextTertiary : AppColors.lightTextTertiary,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
