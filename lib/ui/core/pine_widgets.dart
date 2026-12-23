import 'package:flutter/material.dart';

import 'pine_theme.dart';

/// 统一的信息容器：无阴影、细描边，靠留白分组。
class PineCard extends StatelessWidget {
  const PineCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Pine.s16),
    this.onTap,
    this.onLongPress,
    this.highlighted = false,
    this.radius = Pine.rLg,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool highlighted;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: highlighted
          ? Color.alphaBlend(
              scheme.primary.withValues(alpha: 0.10),
              Pine.surface(context),
            )
          : Pine.surface(context),
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(radius),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: highlighted
                  ? scheme.primary.withValues(alpha: 0.45)
                  : Pine.hairline(context),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// 条目首字母徽标：颜色由标题派生，同一标题永远同一色，方便扫读。
class PineAvatar extends StatelessWidget {
  const PineAvatar({
    super.key,
    required this.label,
    this.size = 40,
    this.favorite = false,
  });

  final String label;
  final double size;
  final bool favorite;

  static const _palette = <Color>[
    Color(0xFF2F7D64),
    Color(0xFF3D6FA8),
    Color(0xFF8A5A3B),
    Color(0xFF6B5B95),
    Color(0xFFA2543F),
    Color(0xFF3F7A8C),
  ];

  @override
  Widget build(BuildContext context) {
    final initial = label.trim().isEmpty ? '?' : label.trim().characters.first;
    final code = initial.toLowerCase().codeUnitAt(0);
    final color = _palette[code.abs() % _palette.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: Pine.isDark(context) ? 0.28 : 0.12),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Text(
        initial.toUpperCase(),
        style: TextStyle(
          fontSize: size * 0.42,
          fontWeight: FontWeight.w700,
          color: Pine.isDark(context) ? Colors.white : color,
        ),
      ),
    );
  }
}

/// 段落小标题，用来切分设置页里的功能块。
class PineSectionLabel extends StatelessWidget {
  const PineSectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Pine.s4, Pine.s16, Pine.s4, Pine.s8),
      child: Row(
        children: [
          Text(
            text,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Pine.muted(context),
              letterSpacing: 0.4,
            ),
          ),
          const Spacer(),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// 轻量提示条，用于同步进度、冲突提示这类不需要打断操作的信息。
class PineNotice extends StatelessWidget {
  const PineNotice({
    super.key,
    required this.message,
    this.icon = Icons.info_outline,
    this.action,
  });

  final String message;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(Pine.s16, Pine.s8, Pine.s16, 0),
      padding: const EdgeInsets.fromLTRB(Pine.s12, Pine.s8, Pine.s8, Pine.s8),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(Pine.rSm),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: scheme.primary),
          const SizedBox(width: Pine.s8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Pine.ink(context),
              ),
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

/// 空状态：一句话说明 + 一个动作，避免大片留白里只有一行灰字。
class PineEmpty extends StatelessWidget {
  const PineEmpty({
    super.key,
    required this.title,
    this.hint,
    this.action,
    this.icon = Icons.inbox_outlined,
  });

  final String title;
  final String? hint;
  final Widget? action;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Pine.s24),
        child: Container(
          padding: const EdgeInsets.fromLTRB(Pine.s24, Pine.s24, Pine.s24, Pine.s24),
          decoration: BoxDecoration(
            // 直接压在背景图上的文字给一块半透明底衬，避免白字糊在亮背景里
            color: dark ? const Color(0x73000000) : const Color(0x8CFFFFFF),
            borderRadius: BorderRadius.circular(Pine.rLg),
            border: Border.all(
              color: dark ? const Color(0x33FFFFFF) : const Color(0x24000000),
            ),
          ),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: Pine.hairline(context),
                borderRadius: BorderRadius.circular(Pine.rMd),
              ),
              child: Icon(icon, color: Pine.muted(context)),
            ),
            const SizedBox(height: Pine.s16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontSize: 23,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (hint case final text?) ...[
              const SizedBox(height: Pine.s8),
              Text(
                text,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 16.5,
                  height: 1.5,
                  color: Pine.muted(context),
                ),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: Pine.s20),
              action!,
            ],
          ],
          ),
        ),
      ),
    );
  }
}
