import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'pine_appearance.dart';
import 'pine_luminance.dart';
import 'pine_theme.dart';

/// 全局图片背景：铺满整屏，上面盖一层可调深浅的压暗遮罩，
/// 内容叠在遮罩之上。没有图片时退回纯色底。
class PineBackground extends StatelessWidget {
  const PineBackground({
    super.key,
    required this.child,
    this.assetPath,
    this.file,
    this.veil = 0.34,
    this.imageBlur = 0,
    this.fallbackColor = Pine.canvasDark,
  });

  final Widget child;

  /// 内置背景图（assets 路径）
  final String? assetPath;

  /// 自定义背景图（用户相册选的图片，已复制到应用目录）
  final File? file;

  /// 压暗程度，0 最透亮，1 最暗
  final double veil;

  /// 背景自身的模糊（0 = 清晰可见）
  final double imageBlur;

  final Color fallbackColor;

  @override
  Widget build(BuildContext context) {
    Widget background;
    if (file != null) {
      background = Image.file(
        file!,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => ColoredBox(color: fallbackColor),
      );
    } else if (assetPath != null && assetPath!.isNotEmpty) {
      background = Image.asset(
        assetPath!,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => ColoredBox(color: fallbackColor),
      );
    } else {
      background = ColoredBox(color: fallbackColor);
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        if (imageBlur > 0)
          ImageFiltered(
            imageFilter: ui.ImageFilter.blur(
              sigmaX: imageBlur,
              sigmaY: imageBlur,
            ),
            child: background,
          )
        else
          background,
        // 压暗遮罩：保证文字在任何图片上都读得清
        IgnorePointer(
          child: ColoredBox(
            color: const Color(0xFF0E0A0E).withValues(alpha: veil),
          ),
        ),
        // 顶部再压一层，让状态栏和标题始终清晰
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.22),
                  Colors.transparent,
                ],
                stops: const [0, 0.28],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// 页面骨架：透明 Scaffold + 图片背景，AppBar 悬浮在背景上。
class PinePage extends StatefulWidget {
  const PinePage({
    super.key,
    required this.child,
    this.appBar,
    this.assetPath,
    this.file,
    this.veil = 0.34,
    this.imageBlur = 0,
    this.floatingActionButton,
    this.bottomNavigationBar,
    this.resizeToAvoidBottomInset = true,
  });

  final Widget child;
  final PreferredSizeWidget? appBar;
  final String? assetPath;
  final File? file;
  final double veil;
  final double imageBlur;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;
  final bool resizeToAvoidBottomInset;

  @override
  State<PinePage> createState() => _PinePageState();
}

class _PinePageState extends State<PinePage> {
  double? _luminance;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(PinePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.assetPath != oldWidget.assetPath ||
        widget.file?.path != oldWidget.file?.path) {
      _resolve();
    }
  }

  Future<void> _resolve() async {
    final key = widget.file?.path ?? widget.assetPath ?? '';
    if (key.isEmpty) {
      if (_luminance != null && mounted) setState(() => _luminance = null);
      return;
    }
    final value = await PineLuminance.of(key, isFile: widget.file != null);
    if (mounted && value != _luminance) setState(() => _luminance = value);
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final appearance = context.pineAppearance;
    // 文字明暗：自动按背景亮度判，也可由用户强制深色字/白色字
    final auto = _luminance == null
        ? base.brightness
        : (_luminance! >= PineLuminance.threshold
              ? Brightness.light
              : Brightness.dark);
    final brightness = switch (appearance.inkMode) {
      PineInkMode.auto => auto,
      PineInkMode.dark => Brightness.dark,
      PineInkMode.light => Brightness.light,
    };

    final page = Scaffold(
      backgroundColor: brightness == Brightness.dark
          ? Pine.darkCanvas
          : Pine.lightCanvas,
      extendBody: true,
      extendBodyBehindAppBar: true,
      resizeToAvoidBottomInset: widget.resizeToAvoidBottomInset,
      appBar: widget.appBar,
      floatingActionButton: widget.floatingActionButton,
      bottomNavigationBar: widget.bottomNavigationBar,
      body: PineBackground(
        assetPath: widget.assetPath,
        file: widget.file,
        veil: widget.veil,
        imageBlur: widget.imageBlur,
        child: SafeArea(bottom: false, child: widget.child),
      ),
    );

    if (brightness == base.brightness) return page;
    return Theme(
      data: buildPineTheme(
        primary: base.colorScheme.primary,
        brightness: brightness,
        surfaceOpacity: appearance.surfaceOpacity,
        textOutline: appearance.textOutline,
      ),
      child: page,
    );
  }
}

/// 磨砂玻璃卡：半透明白 + 细描边 + 大圆角。
/// 默认不做实时模糊（列表里几十张卡同时模糊会掉帧），
/// 需要更强玻璃感时把 [blurSigma] 调大，但只建议用在单张卡上。
class PineGlassCard extends StatelessWidget {
  const PineGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(
      horizontal: Pine.s16,
      vertical: Pine.s14,
    ),
    this.margin = EdgeInsets.zero,
    this.radius = Pine.rCard,
    this.onTap,
    this.onLongPress,
    this.highlighted = false,
    this.blurSigma = 0,
    this.color,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets margin;
  final double radius;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// 选中态：主色描边 + 主色淡底
  final bool highlighted;
  final double blurSigma;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final isLight = Theme.of(context).brightness == Brightness.light;
    // 块的不透明度由用户在外观页自己调：0 几乎全透，1 接近实心
    final opacity = context.pineAppearance.surfaceOpacity.clamp(0.0, 1.0);
    final glassAlpha = (0.10 + opacity * 0.62).clamp(0.0, 0.85);
    final lightGlass = Colors.white.withValues(alpha: glassAlpha);
    final lightGlassLine = Colors.black.withValues(alpha: 0.10 + opacity * 0.10);
    final darkGlass = Colors.black.withValues(alpha: glassAlpha);
    final bg =
        color ??
        (highlighted
            ? primary.withValues(alpha: 0.30)
            : (isLight ? lightGlass : darkGlass));
    final border =
        borderColor ??
        (highlighted
            ? primary.withValues(alpha: 0.95)
            : (isLight
                  ? lightGlassLine
                  : Colors.white.withValues(alpha: 0.14 + opacity * 0.12)));

    Widget content = DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border, width: highlighted ? 1.4 : 1),
      ),
      child: Padding(padding: padding, child: child),
    );

    if (blurSigma > 0) {
      content = ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: content,
        ),
      );
    }

    content = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: content,
    );

    if (onTap != null || onLongPress != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(radius),
          child: content,
        ),
      );
    }

    return Padding(padding: margin, child: content);
  }
}

/// 玻璃圆形按钮（顶栏用），带轻模糊。
class PineGlassButton extends StatelessWidget {
  const PineGlassButton({
    super.key,
    required this.child,
    this.onTap,
    this.size = 44,
    this.filled = false,
    this.tooltip,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double size;
  final bool filled;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    final button = ClipOval(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: filled ? primary : Pine.glassStrong,
            shape: BoxShape.circle,
            border: Border.all(
              color: filled ? primary : Pine.glassLine,
            ),
          ),
          child: Center(
            child: IconTheme(
              data: IconThemeData(
                color: filled ? onPrimary : Pine.ink(context),
                size: size * 0.5,
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
    final tappable = onTap == null
        ? button
        : InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: button,
          );
    return tooltip == null ? tappable : Tooltip(message: tooltip!, child: tappable);
  }
}

/// 压在图片上的文字使用轻微投影，保证对比度。
const pineTextShadow = <Shadow>[
  Shadow(color: Color(0x66000000), blurRadius: 5, offset: Offset(0, 1.5)),
];
