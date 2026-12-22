import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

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
    (name: '荧光绿', color: Pine.seed),
    (name: '樱花粉', color: Pine.sakura),
    (name: '天青蓝', color: Color(0xFF6FC7FF)),
    (name: '香芋紫', color: Color(0xFFB79BFF)),
    (name: '珊瑚橙', color: Color(0xFFFFA45C)),
    (name: '青柠', color: Color(0xFFC6F26B)),
  ];

  bool _busy = false;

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
          Text(
            '背景图只存在这台手机上，不会写进密码库，也不会上传到 WebDAV。',
            style: TextStyle(fontSize: 12.5, color: Pine.darkMuted, height: 1.5),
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
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.6,
          color: Pine.darkMuted,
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
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: selected ? primary : Pine.darkMuted,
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
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Pine.darkInk,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Pine.darkMuted,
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
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: Pine.darkInk,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    following ? '跟随默认背景' : label,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: following ? Pine.darkMuted : primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: Pine.darkMuted,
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
      backgroundColor: const Color(0xFF10201A),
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
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Pine.darkInk,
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
                    child: const Text(
                      '跟随默认背景',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: Pine.darkInk,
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
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Pine.darkInk,
                ),
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: primary,
              ),
            ),
          ],
        ),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 12.5, color: Pine.darkMuted),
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
                  ? Border.all(color: Colors.white, width: 2.4)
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
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : Pine.darkMuted,
            ),
          ),
        ],
      ),
    );
  }
}
