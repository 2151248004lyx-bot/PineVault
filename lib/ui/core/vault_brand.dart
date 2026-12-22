import 'package:flutter/material.dart';

import 'pine_theme.dart';

/// 松匣标识：圆角方章里的松针盾牌，深浅色各一套渐变。
class VaultBrand extends StatelessWidget {
  const VaultBrand({super.key, this.compact = false, this.showName = true});

  final bool compact;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 36.0 : 60.0;
    final dark = Pine.isDark(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? const [Color(0xFF1F5F4B), Color(0xFF0F2E25)]
                  : const [Color(0xFF176B52), Color(0xFF0E4636)],
            ),
            borderRadius: BorderRadius.circular(size * 0.29),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                top: size * 0.10,
                left: size * 0.14,
                right: size * 0.14,
                child: Container(
                  height: size * 0.30,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(size * 0.20),
                  ),
                ),
              ),
              Icon(
                Icons.shield_rounded,
                size: size * 0.52,
                color: const Color(0xFFEAF6F0),
              ),
            ],
          ),
        ),
        if (showName) ...[
          const SizedBox(width: Pine.s12),
          Text(
            '松匣',
            style:
                (compact
                        ? Theme.of(context).textTheme.titleLarge
                        : Theme.of(context).textTheme.headlineMedium)
                    ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ],
    );
  }
}
