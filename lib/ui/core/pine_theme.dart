import 'package:flutter/material.dart';

/// 松匣的视觉令牌：一处定义，全站引用，避免颜色和间距散落在各页面。
///
/// 界面为「暗色 + 图片背景 + 磨砂玻璃卡」风格：
/// 主色只用于 Logo、主按钮、计数胶囊、密码圆点、开关打开态等强调位置，
/// 正文与边框走半透明白灰，避免满屏发亮。
abstract final class Pine {
  /// 默认主色：荧光绿。
  static const seed = Color(0xFF57F2A6);

  /// 备选主色（樱花粉），设置页里可切换。
  static const sakura = Color(0xFFF07FA8);

  /// 强调色，用于动态验证码、进度等需要提亮的位置。
  static const accent = Color(0xFF57F2A6);

  /// 图片加载前的兜底底色。
  static const canvasDark = Color(0xFF07110C);

  // 深色（当前主用）
  static const darkCanvas = Color(0xFF07110C);
  static const darkSurface = Color(0xFF10201A);
  static const darkInk = Color(0xFFF4FFF9);
  static const darkMuted = Color(0xFFC9E2D4);
  static const darkHairline = Color(0x33FFFFFF);

  // 浅色（保留给系统亮色模式）
  static const lightCanvas = Color(0xFFF5F7F5);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightInk = Color(0xFF14181A);
  static const lightMuted = Color(0xFF6C7674);
  static const lightHairline = Color(0x14202B27);

  /// 玻璃卡底色（叠在图片背景上）。
  static const glass = Color(0x59000000); // 深底玻璃 35%，压住背景保证白字清晰
  static const glassStrong = Color(0x66000000); // 40%
  /// 浅底模式的白色玻璃（深色字压上去仍清楚）
  static const lightGlass = Color(0x8CFFFFFF);
  static const lightGlassStrong = Color(0x99FFFFFF);
  static const lightGlassLine = Color(0x24000000);
  static const glassLine = Color(0x33FFFFFF); // 20%

  // 圆角
  static const rSm = 12.0;
  static const rMd = 16.0;
  static const rLg = 22.0;
  static const rCard = 24.0;

  // 间距
  static const s2 = 2.0;
  static const s4 = 4.0;
  static const s6 = 6.0;
  static const s8 = 8.0;
  static const s10 = 10.0;
  static const s12 = 12.0;
  static const s14 = 14.0;
  static const s16 = 16.0;
  static const s18 = 18.0;
  static const s20 = 20.0;
  static const s24 = 24.0;
  static const s32 = 32.0;

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color canvas(BuildContext context) =>
      isDark(context) ? darkCanvas : lightCanvas;

  static Color surface(BuildContext context) =>
      isDark(context) ? darkSurface : lightSurface;

  static Color ink(BuildContext context) =>
      isDark(context) ? darkInk : lightInk;

  static Color muted(BuildContext context) =>
      isDark(context) ? darkMuted : lightMuted;

  static Color hairline(BuildContext context) =>
      isDark(context) ? darkHairline : lightHairline;

  static Color brand(BuildContext context) =>
      Theme.of(context).colorScheme.primary;
}

/// 从主色推导整套暗色主题。
ThemeData buildPineTheme({
  Color primary = Pine.seed,
  Brightness brightness = Brightness.dark,
  String? fontFamily,
  /// 卡片/弹窗这些块的不透明度（0 全透，1 全实）
  double surfaceOpacity = 0.34,
  /// 文字描边强度（0 = 不描边，用户默认不要）
  double textOutline = 0,
}) {
  final dark = brightness == Brightness.dark;
  // 文字自带描边阴影：不管背景多亮多花，字都立得住，不用靠压暗背景
  // 文字描边默认关闭；用户把强度调大才叠加柔边，不再糊成黑边
  final List<Shadow> _inkShadow = textOutline <= 0.01
      ? const []
      : [
          Shadow(
            color: (dark ? Colors.black : Colors.white)
                .withValues(alpha: 0.55 * textOutline),
            blurRadius: 3 + 4 * textOutline,
            offset: const Offset(0, 1),
          ),
        ];
  // 块的实度：用户调得越大越不透
  final surfaceAlpha = (0.55 + surfaceOpacity.clamp(0.0, 1.0) * 0.45).clamp(0.0, 1.0);

  final base = ColorScheme.fromSeed(seedColor: primary, brightness: brightness);
  final onPrimary = dark
      ? Color.alphaBlend(Colors.black.withValues(alpha: 0.72), primary)
      : Colors.white;
  final scheme = base.copyWith(
    primary: primary,
    onPrimary: onPrimary,
    // 半透明表面：弹窗、弹层、列表块都自动透出背景图
    surface: (dark ? const Color(0xFF12221B) : const Color(0xFFFFFFFF))
        .withValues(alpha: surfaceAlpha),
    onSurface: dark ? Pine.darkInk : Pine.lightInk,
    onSurfaceVariant: dark ? Pine.darkMuted : Pine.lightMuted,
    surfaceContainerLow: (dark ? const Color(0xFF081611) : const Color(0xFFF0F3F0))
        .withValues(alpha: surfaceAlpha),
    surfaceContainer: (dark ? const Color(0xFF10201A) : const Color(0xFFFFFFFF))
        .withValues(alpha: surfaceAlpha),
    surfaceContainerHigh: (dark ? const Color(0xFF172A22) : const Color(0xFFE7EBE8))
        .withValues(alpha: surfaceAlpha),
    outlineVariant: dark ? Pine.darkHairline : Pine.lightHairline,
    secondaryContainer: dark
        ? Color.alphaBlend(primary.withValues(alpha: 0.30), Pine.darkSurface)
        : base.secondaryContainer,
    onSecondaryContainer: dark ? Pine.darkInk : base.onSecondaryContainer,
  );

  final baseText = ThemeData(brightness: brightness).textTheme;

  return ThemeData(
    brightness: brightness,
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: fontFamily,
    scaffoldBackgroundColor: dark ? Pine.darkCanvas : Pine.lightCanvas,
    splashFactory: InkSparkle.splashFactory,
    textTheme: baseText.copyWith(
      headlineMedium: baseText.headlineMedium?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
        fontSize: 18,
        shadows: _inkShadow,
      ),
      titleLarge: baseText.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.2,
        fontSize: 18,
        shadows: _inkShadow,
      ),
      titleMedium: baseText.titleMedium?.copyWith(
        fontWeight: FontWeight.w800,
        fontSize: 18,
        shadows: _inkShadow,
      ),
      titleSmall: baseText.titleSmall?.copyWith(
        fontWeight: FontWeight.w700,
        fontSize: 16,
        shadows: _inkShadow,
      ),
      bodyLarge: baseText.bodyLarge?.copyWith(
        fontSize: 17,
        height: 1.45,
        fontWeight: FontWeight.w600,
        shadows: _inkShadow,
      ),
      bodyMedium: baseText.bodyMedium?.copyWith(
        fontSize: 16,
        height: 1.45,
        fontWeight: FontWeight.w500,
        shadows: _inkShadow,
      ),
      bodySmall: baseText.bodySmall?.copyWith(
        fontSize: 16.5,
        height: 1.4,
        shadows: _inkShadow,
      ),
      labelLarge: baseText.labelLarge?.copyWith(
        fontWeight: FontWeight.w800,
        fontSize: 17,
        shadows: _inkShadow,
      ),
      labelMedium: baseText.labelMedium?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        shadows: _inkShadow,
      ),
      labelSmall: baseText.labelSmall?.copyWith(
        fontSize: 14.5,
        shadows: _inkShadow,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      centerTitle: false,
      iconTheme: IconThemeData(
        color: dark ? Pine.darkInk : Pine.lightInk,
        size: 24,
      ),
      titleTextStyle: baseText.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        fontSize: 22,
        shadows: _inkShadow,
        color: dark ? Pine.darkInk : Pine.lightInk,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: dark ? Pine.darkHairline : Pine.lightHairline,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? Pine.glassStrong : const Color(0x8CFFFFFF),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: Pine.s16,
        vertical: Pine.s16,
      ),
      hintStyle: TextStyle(
        color: dark ? Pine.darkMuted.withValues(alpha: 0.85) : Pine.lightMuted,
        fontSize: 15,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Pine.rMd),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Pine.rMd),
        borderSide: BorderSide(
          color: dark ? Pine.glassLine : Pine.lightHairline,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Pine.rMd),
        borderSide: BorderSide(color: scheme.primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Pine.rMd),
        borderSide: BorderSide(color: scheme.error, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Pine.rMd),
        borderSide: BorderSide(color: scheme.error, width: 1.6),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 56),
        padding: const EdgeInsets.symmetric(horizontal: Pine.s20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Pine.rLg),
        ),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 54),
        foregroundColor: dark ? Pine.darkInk : Pine.lightInk,
        backgroundColor: dark ? Pine.glass : null,
        side: BorderSide(
          color: dark ? Pine.glassLine : Pine.lightHairline,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Pine.rLg),
        ),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: scheme.primary,
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: dark ? Pine.glass : const Color(0x8CFFFFFF),
      selectedColor: scheme.primary,
      side: BorderSide(
        color: dark ? Pine.glassLine : Pine.lightHairline,
      ),
      shape: const StadiumBorder(),
      labelStyle: TextStyle(
        fontSize: 16.5,
        fontWeight: FontWeight.w700,
        color: dark ? Pine.darkInk : Pine.lightInk,
      ),
      secondaryLabelStyle: TextStyle(
        fontSize: 16.5,
        fontWeight: FontWeight.w800,
        color: onPrimary,
      ),
      padding: const EdgeInsets.symmetric(horizontal: Pine.s14, vertical: 8),
      showCheckmark: false,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: onPrimary,
      elevation: 0,
      highlightElevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Pine.rLg),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.primary,
      linearMinHeight: 2,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: dark ? Pine.darkInk : Pine.lightInk,
      textColor: dark ? Pine.darkInk : Pine.lightInk,
      titleTextStyle: baseText.titleMedium?.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: dark ? Pine.darkInk : Pine.lightInk,
        shadows: const [],
      ),
      subtitleTextStyle: baseText.bodySmall?.copyWith(
        fontSize: 15,
        color: dark ? Pine.darkMuted : Pine.lightMuted,
        shadows: const [],
      ),
      minVerticalPadding: 14,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: Pine.s16,
        vertical: 4,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Pine.rMd),
      ),
      leadingAndTrailingTextStyle: TextStyle(
        fontSize: 16,
        color: dark ? Pine.darkMuted : Pine.lightMuted,
      ),
    ),
    cardTheme: CardThemeData(
      color: dark ? Pine.glass : const Color(0x8CFFFFFF),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Pine.rCard),
        side: BorderSide(
          color: dark ? Pine.glassLine : Pine.lightHairline,
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: dark
          ? const Color(0xB312221B)
          : const Color(0xC4FFFFFF),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      titleTextStyle: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: dark ? Pine.darkInk : Pine.lightInk,
      ),
      contentTextStyle: TextStyle(
        fontSize: 15,
        height: 1.45,
        color: dark ? Pine.darkInk : Pine.lightInk,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(
          color: dark ? Pine.glassLine : Pine.lightHairline,
        ),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dark ? const Color(0xB312221B) : const Color(0xC4FFFFFF),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      showDragHandle: true,
      dragHandleColor: dark ? Colors.white24 : Colors.black26,
      dragHandleSize: const Size(44, 4),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: dark ? const Color(0xA3101F19) : const Color(0xB8FFFFFF),
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: dark ? Pine.glassLine : Pine.lightHairline,
        ),
      ),
      textStyle: TextStyle(
        fontSize: 16.5,
        fontWeight: FontWeight.w600,
        color: dark ? Pine.darkInk : Pine.lightInk,
        shadows: const [],
      ),
    ),
    sliderTheme: SliderThemeData(
      trackHeight: 6,
      activeTrackColor: scheme.primary,
      inactiveTrackColor: dark ? Colors.white24 : Colors.black12,
      thumbColor: scheme.primary,
      overlayColor: scheme.primary.withValues(alpha: 0.14),
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 11),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 22),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      side: BorderSide(
        color: dark ? Pine.glassLine : Pine.lightHairline,
        width: 1.4,
      ),
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? scheme.primary
            : Colors.transparent,
      ),
      checkColor: WidgetStatePropertyAll(onPrimary),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? scheme.primary
            : (dark ? Pine.darkMuted : Pine.lightMuted),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        side: WidgetStatePropertyAll(
          BorderSide(color: dark ? Pine.glassLine : Pine.lightHairline),
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: dark ? const Color(0xFF172A22) : null,
      contentTextStyle: TextStyle(
        color: dark ? Pine.darkInk : null,
        fontSize: 16.5,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Pine.rMd),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? onPrimary
            : (dark ? Pine.darkMuted : Colors.white),
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? primary
            : (dark ? Colors.white24 : Colors.black12),
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? primary
            : (dark ? Pine.glassLine : Pine.lightHairline),
      ),
      thumbIcon: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? const Icon(Icons.check, size: 16, color: Colors.black87)
            : null,
      ),
    ),
  );
}
