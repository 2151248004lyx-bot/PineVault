import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/app_feedback.dart';
import '../../core/pine_appearance.dart';
import '../../core/pine_background.dart';
import '../../core/pine_theme.dart';

/// 外观与背景设置：内置背景、自定义图片、逐页指定、画面参数、主题色。
class AppearanceScreen extends StatefulWidget {
  const AppearanceScreen({super.key});

  @override
  State<AppearanceScreen> createState() => _AppearanceScreenState();
}

class _AppearanceScreenState extends State<AppearanceScreen> {
  static const _themeColors = <({String name, Color color})>[
    (name: '雾松绿', color: Color(0xFF8FD6B4)),
    (name: '藕粉', color: Color(0xFFE0A9B8)),
    (name: '雾蓝', color: Color(0xFF9BB8D3)),
    (name: '灰紫', color: Color(0xFFB4A7C9)),
    (name: '暖沙', color: Color(0xFFD9BC97)),
    (name: '月灰', color: Color(0xFFC2CBD4)),
  ];

  bool _busy = false;

  Future<void> _exportBundle() async {
    try {
      final raw = await context.pineAppearance.exportBundle();
      await FilePicker.saveFile(
        dialogTitle: '保存松匣外观包（含背景图）',
        fileName: '松匣外观包.pineui',
        bytes: utf8.encode(raw),
        mimeType: 'application/octet-stream',
      );
      if (!mounted) return;
      showAppMessage(context, '外观包已保存（含背景图），换手机导入即可');
    } catch (error) {
      if (mounted) showAppMessage(context, '导出失败：$error');
    }
  }

  Future<void> _importBundle() async {
    try {
      final picked = await FilePicker.pickFile(type: FileType.any);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final ok = await context.pineAppearance.importBundle(
        utf8.decode(bytes, allowMalformed: true),
      );
      if (!mounted) return;
      showAppMessage(
        context,
        ok ? '外观包已导入，背景和配色已还原' : '这个文件不是松匣外观包',
      );
    } catch (error) {
      if (mounted) showAppMessage(context, '导入失败：$error');
    }
  }

  Future<void> _pickCustom(PinePageSlot? slot) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final picked = await FilePicker.pickFile(type: FileType.image);
      final path = picked?.path;
      if (path == null) return;
      if (!mounted) return;
      await context.pineAppearance.adoptCustomImage(slot, File(path));
      if (mounted) {
        showAppMessage(context, slot == null ? '已换成你的图片' : '${slot.label}已换成你的图片');
      }
    } catch (_) {
      if (mounted) showAppMessage(context, '没选到图片，再试一次');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appearance = context.pineAppearance;
    final selection = appearance.resolve(PinePageSlot.settings);

    return PinePage(
      assetPath: selection.assetPath,
      file: selection.filePath == null ? null : File(selection.filePath!),
      veil: appearance.veil,
      imageBlur: appearance.imageBlur,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('外观与背景'),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          Pine.s16,
          Pine.s8,
          Pine.s16,
          40,
        ),
        children: [
          const _SectionLabel('一键主题套装'),
          const SizedBox(height: Pine.s10),
          _ThemeSetStrip(
            appearance: appearance,
            current: appearance.primary,
          ),
          const SizedBox(height: Pine.s20),
          const _SectionLabel('内置背景图'),
          const SizedBox(height: Pine.s10),
          _PresetGrid(
            selected: appearance.globalPreset,
            customPath: appearance.globalCustomPath,
            onSelect: appearance.setGlobalPreset,
            onCustom: () => _pickCustom(null),
          ),
          const SizedBox(height: Pine.s20),
          const _SectionLabel('每个页面单独设置'),
          const SizedBox(height: Pine.s10),
          PineGlassCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SwitchRow(
                  title: '逐页指定背景',
                  subtitle: '关闭时所有页面跟随上面的默认背景',
                  value: appearance.perPageEnabled,
                  onChanged: appearance.setPerPageEnabled,
                ),
                if (appearance.perPageEnabled)
                  for (final slot in PinePageSlot.values)
                    _PageRow(
                      slot: slot,
                      appearance: appearance,
                      onPick: () => _pickCustom(slot),
                    ),
              ],
            ),
          ),
          const SizedBox(height: Pine.s20),
          const _SectionLabel('文字与卡片明暗'),
          const SizedBox(height: Pine.s10),
          PineGlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '界面明暗',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '背景亮就用深色字，背景暗就用浅色字',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _ModeChip(
                        label: '深色背景·浅色字',
                        selected: !appearance.lightSurface,
                        onTap: () => appearance.setLightSurface(false),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ModeChip(
                        label: '浅色背景·深色字',
                        selected: appearance.lightSurface,
                        onTap: () => appearance.setLightSurface(true),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: Pine.s20),
          const _SectionLabel('字号与块'),
          const SizedBox(height: Pine.s10),
          PineGlassCard(
            child: Column(
              children: [
                _SliderRow(
                  title: '整体字号',
                  subtitle: '嫌字小就往右拉，全 App 一起变大',
                  value: appearance.textScale,
                  min: 0.8,
                  max: 1.5,
                  label: '${(appearance.textScale * 100).round()}%',
                  onChanged: appearance.setTextScale,
                ),
                const Divider(height: 20),
                _SliderRow(
                  title: '卡片不透明度',
                  subtitle: '越小越透，背景就露得越多',
                  value: appearance.surfaceOpacity,
                  min: 0,
                  max: 1,
                  label: '${(appearance.surfaceOpacity * 100).round()}%',
                  onChanged: appearance.setSurfaceOpacity,
                ),
                const Divider(height: 20),
                _SliderRow(
                  title: '文字描边',
                  subtitle: '0 就是不要黑边，字才干净',
                  value: appearance.textOutline,
                  min: 0,
                  max: 1,
                  label: appearance.textOutline <= 0.01
                      ? '关'
                      : '${(appearance.textOutline * 100).round()}%',
                  onChanged: appearance.setTextOutline,
                ),
              ],
            ),
          ),
          const SizedBox(height: Pine.s20),
          const _SectionLabel('文字明暗'),
          const SizedBox(height: Pine.s10),
          Row(
            children: [
              Expanded(
                child: _ModeChip(
                  label: '自动',
                  selected: appearance.inkMode == PineInkMode.auto,
                  onTap: () => appearance.setInkMode(PineInkMode.auto),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ModeChip(
                  label: '深色字',
                  selected: appearance.inkMode == PineInkMode.light,
                  onTap: () => appearance.setInkMode(PineInkMode.light),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ModeChip(
                  label: '白色字',
                  selected: appearance.inkMode == PineInkMode.dark,
                  onTap: () => appearance.setInkMode(PineInkMode.dark),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '自动 = 按背景图的亮度自己挑，亮背景用深色字，暗背景用白色字',
            style: TextStyle(
              fontSize: 15,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: Pine.s20),
          const _SectionLabel('首页顶部'),
          const SizedBox(height: Pine.s10),
          PineGlassCard(
            child: Column(
              children: [
                _SwitchRow(
                  title: '搜索框常驻',
                  subtitle: '关掉后收成右上角放大镜，点它或往下拉才出来',
                  value: appearance.searchMode == PineSearchMode.inline,
                  onChanged: (v) => appearance.setSearchMode(
                    v ? PineSearchMode.inline : PineSearchMode.hidden,
                  ),
                ),
                const Divider(height: 1),
                _SwitchRow(
                  title: '显示分组标签',
                  subtitle: '关掉后首页只留密码列表，不挡背景',
                  value: appearance.showGroups,
                  onChanged: appearance.setShowGroups,
                ),
              ],
            ),
          ),
          const SizedBox(height: Pine.s14),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: appearance.resetFeel,
              icon: const Icon(Icons.restart_alt_rounded, size: 20),
              label: const Text('恢复默认观感'),
            ),
          ),
          const SizedBox(height: Pine.s8),
          const _SectionLabel('画面效果'),
          const SizedBox(height: Pine.s10),
          PineGlassCard(
            child: Column(
              children: [
                _SliderRow(
                  title: '压暗程度',
                  subtitle: '数值越小，背景越亮越清楚',
                  value: appearance.veil,
                  min: 0,
                  max: 0.9,
                  label: '${(appearance.veil * 100).round()}%',
                  onChanged: appearance.setVeil,
                ),
                const Divider(height: 20),
                _SliderRow(
                  title: '背景模糊',
                  subtitle: '0 就是完全清晰，纹理看得见',
                  value: appearance.imageBlur,
                  min: 0,
                  max: 20,
                  label: appearance.imageBlur == 0
                      ? '清晰'
                      : appearance.imageBlur.round().toString(),
                  onChanged: appearance.setImageBlur,
                ),
              ],
            ),
          ),
          const SizedBox(height: Pine.s20),
          const _SectionLabel('主题色'),
          const SizedBox(height: Pine.s10),
          PineGlassCard(
            child: Wrap(
              spacing: Pine.s12,
              runSpacing: Pine.s12,
              children: [
                for (final item in _themeColors)
                  _ColorDot(
                    name: item.name,
                    color: item.color,
                    selected: appearance.primary.value == item.color.value,
                    onTap: () => appearance.setPrimary(item.color),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Pine.s16),
          Row(
            children: [
              Expanded(
                child: PineGlassButton(
                  onTap: _exportBundle,
                  child: const Text('导出外观包'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PineGlassButton(
                  onTap: _importBundle,
                  child: const Text('导入外观包'),
                ),
              ),
            ],
          ),
          const SizedBox(height: Pine.s12),
          Text(
            '背景图只存在这台手机上。换手机前点“导出外观包”存一份（可丢进坚果云），'
            '新手机装好后点“导入外观包”就能还原背景和配色。',
            style: TextStyle(
              fontSize: 16.5,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.6,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _PresetGrid extends StatelessWidget {
  const _PresetGrid({
    required this.selected,
    required this.customPath,
    required this.onSelect,
    required this.onCustom,
  });

  final PineBgPreset selected;
  final String? customPath;
  final ValueChanged<PineBgPreset> onSelect;
  final VoidCallback onCustom;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: Pine.s10,
      crossAxisSpacing: Pine.s10,
      childAspectRatio: 0.86,
      children: [
        for (final preset in PineBgPreset.values)
          _Thumb(
            label: preset.label,
            child: Image.asset(preset.asset, fit: BoxFit.cover),
            selected: customPath == null && selected == preset,
            onTap: () => onSelect(preset),
          ),
        _Thumb(
          label: customPath == null ? '自定义' : '我的图',
          child: customPath == null
              ? Center(
                  child: Icon(
                    Icons.add_photo_alternate_outlined,
                    color: primary,
                    size: 24,
                  ),
                )
              : Image.file(File(customPath!), fit: BoxFit.cover),
          selected: customPath != null,
          dashed: customPath == null,
          onTap: onCustom,
        ),
      ],
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({
    required this.label,
    required this.child,
    required this.selected,
    required this.onTap,
    this.dashed = false,
  });

  final String label;
  final Widget child;
  final bool selected;
  final VoidCallback onTap;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Pine.glass,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? primary : Pine.glassLine,
                  width: selected ? 2.4 : 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: child,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: selected
                          ? primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Pine.s16, Pine.s12, Pine.s12, Pine.s12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 16.5,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _PageRow extends StatelessWidget {
  const _PageRow({
    required this.slot,
    required this.appearance,
    required this.onPick,
  });

  final PinePageSlot slot;
  final PineAppearance appearance;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final custom = appearance.pageCustomPath(slot);
    final preset = appearance.pagePreset(slot);
    final following = custom == null && preset == null;
    final label = custom != null
        ? '我的图'
        : preset?.label ?? '跟随默认';

    return InkWell(
      onTap: () => _showPicker(context),
      child: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Pine.glassLine)),
        ),
        padding: const EdgeInsets.fromLTRB(
          Pine.s16,
          Pine.s12,
          Pine.s16,
          Pine.s12,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 54,
              height: 38,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: custom != null
                    ? Image.file(File(custom), fit: BoxFit.cover)
                    : Image.asset(preset?.asset ?? PineBgPreset.green.asset,
                        fit: BoxFit.cover),
              ),
            ),
            const SizedBox(width: Pine.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    slot.label,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    following ? '跟随默认背景' : label,
                    style: TextStyle(
                      fontSize: 16.5,
                      color: following
                          ? Theme.of(context).colorScheme.onSurfaceVariant
                          : primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showPicker(BuildContext context) async {
    final primary = Theme.of(context).colorScheme.primary;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Pine.s16, 0, Pine.s16, Pine.s16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${slot.label}的背景',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: Pine.s12),
                GestureDetector(
                  onTap: () {
                    Navigator.pop(sheetContext);
                    appearance.setPageFollowGlobal(slot);
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: Pine.s16,
                      vertical: Pine.s14,
                    ),
                    decoration: BoxDecoration(
                      color: Pine.glass,
                      borderRadius: BorderRadius.circular(Pine.rMd),
                      border: Border.all(color: Pine.glassLine),
                    ),
                    child: Text(
                      '跟随默认背景',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: Pine.s12),
                GridView.count(
                  crossAxisCount: 4,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: Pine.s10,
                  crossAxisSpacing: Pine.s10,
                  childAspectRatio: 0.86,
                  children: [
                    for (final preset in PineBgPreset.values)
                      _Thumb(
                        label: preset.label,
                        child: Image.asset(preset.asset, fit: BoxFit.cover),
                        selected: appearance.pagePreset(slot) == preset,
                        onTap: () {
                          Navigator.pop(sheetContext);
                          appearance.setPagePreset(slot, preset);
                        },
                      ),
                    _Thumb(
                      label: '相册',
                      child: Center(
                        child: Icon(
                          Icons.add_photo_alternate_outlined,
                          color: primary,
                          size: 24,
                        ),
                      ),
                      selected: appearance.pageCustomPath(slot) != null,
                      onTap: () {
                        Navigator.pop(sheetContext);
                        onPick();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.min,
    required this.max,
    required this.label,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final double value;
  final double min;
  final double max;
  final String label;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: primary,
              ),
            ),
          ],
        ),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 16.5,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 5,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 11),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
          ),
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    required this.name,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: selected
                  ? Border.all(
                      color: Theme.of(context).colorScheme.onPrimary,
                      width: 2.4,
                    )
                  : Border.all(color: Pine.glassLine),
            ),
            child: selected
                ? const Icon(Icons.check, size: 20, color: Color(0xFF062016))
                : null,
          ),
          const SizedBox(height: 5),
          Text(
            name,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: selected
                  ? Theme.of(context).colorScheme.onPrimary
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// 明暗模式二选一按钮
class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: selected
              ? scheme.primary.withValues(alpha: 0.24)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Center(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              color: selected ? scheme.primary : scheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _ThemeSetStrip extends StatelessWidget {
  const _ThemeSetStrip({required this.appearance, required this.current});

  final PineAppearance appearance;
  final Color current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 132,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: PineThemeSet.all.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final set = PineThemeSet.all[index];
          final active =
              appearance.globalCustomPath == null &&
              appearance.globalPreset == set.preset;
          return GestureDetector(
            onTap: () {
              appearance.applyThemeSet(set);
              showAppMessage(context, '已换成「${set.name}」套装，可继续微调');
            },
            child: Container(
              width: 108,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(Pine.rCard),
                border: Border.all(
                  color: active ? set.primary : Colors.white24,
                  width: active ? 2 : 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(set.preset.asset, fit: BoxFit.cover),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.10),
                          Colors.black.withValues(alpha: 0.62),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 10,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: set.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          set.name,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (active)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Icon(
                        Icons.check_circle,
                        size: 20,
                        color: set.primary,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
