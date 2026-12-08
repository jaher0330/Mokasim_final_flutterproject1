import 'package:flutter/material.dart';

/// Navy -> purple header used by all admin screens.
/// Use it as `appBar: GradientAppBar(...)`.
class GradientAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final bool showBack;
  final VoidCallback? onBack;

  /// Optional row under the title (tabs, filter chips).
  final Widget? bottom;

  /// Height of [bottom] when it is not a PreferredSizeWidget (like TabBar).
  final double bottomHeight;

  const GradientAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.showBack = true,
    this.onBack,
    this.bottom,
    this.bottomHeight = 48,
  });

  static const _navy = Color(0xFF1B2559);
  static const _purple = Color(0xFF7C5CE0);

  double get _rowHeight => subtitle == null ? 64 : 84;

  double get _bottomH {
    final b = bottom;
    if (b == null) return 0;
    if (b is PreferredSizeWidget) return b.preferredSize.height;
    return bottomHeight;
  }

  @override
  Size get preferredSize => Size.fromHeight(_rowHeight + 20 + _bottomH);

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    final top = MediaQuery.of(context).padding.top;

    return Container(
      height: preferredSize.height + top,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [_navy, _purple],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -20,
            top: -30,
            child: CircleAvatar(
                radius: 60,
                backgroundColor: Colors.white.withValues(alpha: 0.07)),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(8, top + 8, 12, 12),
            child: Column(
              children: [
                SizedBox(
                  height: _rowHeight,
                  child: Row(
                    children: [
                      if (showBack && canPop)
                        IconButton(
                          icon: const Icon(Icons.arrow_back_ios_new_rounded,
                              color: Colors.white, size: 20),
                          onPressed:
                              onBack ?? () => Navigator.of(context).maybePop(),
                        )
                      else
                        const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800)),
                            if (subtitle != null)
                              Text(subtitle!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.8),
                                      fontSize: 13)),
                          ],
                        ),
                      ),
                      ...actions,
                    ],
                  ),
                ),
                if (bottom != null) SizedBox(height: _bottomH, child: bottom),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// White pill button for the header ("Add Product", "Add Category").
class HeaderActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final VoidCallback? onTap;

  const HeaderActionButton({
    super.key,
    required this.label,
    this.icon = Icons.add_rounded,
    this.onPressed,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onPressed ?? onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: const Color(0xFF1B2559)),
              const SizedBox(width: 4),
              Text(label,
                  style: const TextStyle(
                      color: Color(0xFF1B2559),
                      fontWeight: FontWeight.w700,
                      fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }
}