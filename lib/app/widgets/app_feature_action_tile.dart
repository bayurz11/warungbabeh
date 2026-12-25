import 'package:flutter/material.dart';

class AppFeatureActionTile extends StatelessWidget {
  const AppFeatureActionTile({
    super.key,
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCompact = MediaQuery.sizeOf(context).width < 600;
    final iconBoxSize = isCompact ? 54.0 : 62.0;
    final iconSize = isCompact ? 23.0 : 26.0;
    final titleStyle =
        (isCompact ? theme.textTheme.labelSmall : theme.textTheme.labelMedium)
            ?.copyWith(
              color: const Color(0xFF004B36),
              fontWeight: FontWeight.w700,
              height: 1.2,
            );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 1 : 3,
            vertical: isCompact ? 4 : 6,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: iconBoxSize,
                height: iconBoxSize,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(isCompact ? 17 : 20),
                  border: Border.all(color: iconColor.withValues(alpha: 0.16)),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF004B36).withValues(alpha: 0.04),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Icon(icon, color: iconColor, size: iconSize),
              ),
              SizedBox(height: isCompact ? 7 : 9),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: titleStyle,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
