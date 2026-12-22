import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'pine_theme.dart';

/// 内置背景图。图片放在 assets/ui/bg/ 下，随安装包一起分发。
enum PineBgPreset {
  green('墨绿流光', 'assets/ui/bg/green.jpg'),
  star('星空', 'assets/ui/bg/star.jpg'),
  leaf('绿叶', 'assets/ui/bg/leaf.jpg'),
  marble('石纹', 'assets/ui/bg/marble.jpg'),
  dune('沙丘', 'assets/ui/bg/dune.jpg'),
  ink('水墨', 'assets/ui/bg/ink.jpg'),
  geo('几何', 'assets/ui/bg/geo.jpg'),
  forest('雾林', 'assets/ui/bg/forest.jpg');

  const PineBgPreset(this.label, this.asset);

  final String label;
  final String asset;
}

/// 可以单独指定背景的页面。
enum PinePageSlot {
  home('首页'),
  unlock('解锁页'),
  detail('条目详情'),
  settings('设置页');

  const PinePageSlot(this.label);

  final String label;
}

/// 某个页面最终使用的背景。
class PineBgSelection {
  const PineBgSelection({this.assetPath, this.filePath});

  final String? assetPath;
  final String? filePath;

  bool get isEmpty => assetPath == null && filePath == null;
}

/// 外观偏好：主色、背景图、逐页背景、画面参数。全部存在本地应用目录，
/// 不进加密库、不上传同步。
class PineAppearance extends ChangeNotifier {
  PineAppearance({this.storageDirectoryOverride});

  /// 测试时可以指定目录，避免依赖真实路径。
  final Directory? storageDirectoryOverride;

  static const _fileName = 'ui_appearance.json';

  Color _primary = Pine.seed;
  PineBgPreset _globalPreset = PineBgPreset.green;
  String? _customGlobalPath;
  final Map<PinePageSlot, PineBgPreset> _pagePresets = {};
  final Map<PinePageSlot, String> _pageCustomPaths = {};
  bool _perPageEnabled = false;
  double _veil = 0.34;
  double _imageBlur = 0;
  bool _loaded = false;

  Color get primary => _primary;
  PineBgPreset get globalPreset => _globalPreset;
  bool get perPageEnabled => _perPageEnabled;
  double get veil => _veil;
  double get imageBlur => _imageBlur;

  bool pageHasOwn(PinePageSlot slot) =>
      _pagePresets.containsKey(slot) || _pageCustomPaths.containsKey(slot);

  /// 全局自定义背景的本地路径（没设过就是 null）
  String? get globalCustomPath => _customGlobalPath;

  /// 某个页面单独指定的内置背景
  PineBgPreset? pagePreset(PinePageSlot slot) => _pagePresets[slot];

  /// 某个页面单独指定的自定义图片
  String? pageCustomPath(PinePageSlot slot) => _pageCustomPaths[slot];

  PineBgSelection resolve(PinePageSlot slot) {
    if (_perPageEnabled) {
      final custom = _pageCustomPaths[slot];
      if (custom != null) {
        final f = File(custom);
        if (f.existsSync()) {
          return PineBgSelection(filePath: custom);
        }
      }
      final preset = _pagePresets[slot];
      if (preset != null) {
        return PineBgSelection(assetPath: preset.asset);
      }
    }
    final customGlobal = _customGlobalPath;
    if (customGlobal != null && File(customGlobal).existsSync()) {
      return PineBgSelection(filePath: customGlobal);
    }
    return PineBgSelection(assetPath: _globalPreset.asset);
  }

  /// 用户自定义图片的统一处理：复制进应用目录，避免原图被删后失效。
  Future<void> adoptCustomImage(PinePageSlot? slot, File source) async {
    final dir = await _bgDir();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final target = File('${dir.path}/bg_${slot?.name ?? 'all'}_$stamp.jpg');
    await source.copy(target.path);
    if (slot == null) {
      _customGlobalPath = target.path;
    } else {
      _pageCustomPaths[slot] = target.path;
      _pagePresets.remove(slot);
      _perPageEnabled = true;
    }
    notifyListeners();
    await _persist();
  }

  void setPrimary(Color color) {
    if (_primary.value == color.value) return;
    _primary = color;
    notifyListeners();
    _persist();
  }

  void setGlobalPreset(PineBgPreset preset) {
    _globalPreset = preset;
    _customGlobalPath = null;
    notifyListeners();
    _persist();
  }

  void setPagePreset(PinePageSlot slot, PineBgPreset? preset) {
    if (preset == null) {
      _pagePresets.remove(slot);
      _pageCustomPaths.remove(slot);
    } else {
      _pagePresets[slot] = preset;
      _pageCustomPaths.remove(slot);
    }
    notifyListeners();
    _persist();
  }

  void setPageFollowGlobal(PinePageSlot slot) {
    _pagePresets.remove(slot);
    _pageCustomPaths.remove(slot);
    notifyListeners();
    _persist();
  }

  void setPerPageEnabled(bool value) {
    _perPageEnabled = value;
    notifyListeners();
    _persist();
  }

  void setVeil(double value) {
    _veil = value.clamp(0.0, 0.9);
    notifyListeners();
    _persist();
  }

  void setImageBlur(double value) {
    _imageBlur = value.clamp(0.0, 20.0);
    notifyListeners();
    _persist();
  }

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final file = File('${(await _dir()).path}/$_fileName');
      if (!file.existsSync()) return;
      final map = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final primary = map['primary'];
      if (primary is int) _primary = Color(primary);
      final global = map['global'];
      if (global is String) {
        _globalPreset = PineBgPreset.values.firstWhere(
          (p) => p.name == global,
          orElse: () => PineBgPreset.green,
        );
      }
      _customGlobalPath = map['customGlobal'] as String?;
      _perPageEnabled = map['perPage'] == true;
      _veil = (map['veil'] as num?)?.toDouble() ?? _veil;
      _imageBlur = (map['blur'] as num?)?.toDouble() ?? _imageBlur;
      final pages = map['pages'];
      if (pages is Map) {
        pages.forEach((key, value) {
          final slot = PinePageSlot.values.firstWhere(
            (s) => s.name == key,
            orElse: () => PinePageSlot.home,
          );
          if (value is String && value.startsWith('preset:')) {
            final name = value.substring(7);
            final preset = PineBgPreset.values.firstWhere(
              (p) => p.name == name,
              orElse: () => PineBgPreset.green,
            );
            _pagePresets[slot] = preset;
          } else if (value is String) {
            _pageCustomPaths[slot] = value;
          }
        });
      }
      notifyListeners();
    } catch (_) {
      // 偏好读取失败时保持默认外观，不影响密码库使用。
    }
  }

  Future<void> _persist() async {
    try {
      final pages = <String, String>{
        for (final e in _pagePresets.entries) e.key.name: 'preset:${e.value.name}',
        for (final e in _pageCustomPaths.entries) e.key.name: e.value,
      };
      final payload = jsonEncode({
        'primary': _primary.value,
        'global': _globalPreset.name,
        'customGlobal': _customGlobalPath,
        'perPage': _perPageEnabled,
        'veil': _veil,
        'blur': _imageBlur,
        'pages': pages,
      });
      final file = File('${(await _dir()).path}/$_fileName');
      await file.writeAsString(payload, flush: true);
    } catch (_) {
      // 写失败不打断界面。
    }
  }

  Future<Directory> _dir() async {
    final base =
        storageDirectoryOverride ?? await getApplicationSupportDirectory();
    if (!base.existsSync()) {
      await base.create(recursive: true);
    }
    return base;
  }

  Future<Directory> _bgDir() async {
    final base = await _dir();
    final dir = Directory('${base.path}/ui_bg');
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }
}

/// 便捷读取：页面里 context.pineAppearance
extension PineAppearanceContext on BuildContext {
  PineAppearance get pineAppearance =>
      PineAppearanceScope.of(this);
}

/// 通过 InheritedNotifier 下发外观状态，避免把 controller 塞进每个页面构造参数。
class PineAppearanceScope extends InheritedNotifier<PineAppearance> {
  const PineAppearanceScope({
    super.key,
    required PineAppearance appearance,
    required super.child,
  }) : super(notifier: appearance);

  static final PineAppearance _fallback = PineAppearance();

  static PineAppearance of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<PineAppearanceScope>();
    // 单独 pump 某个页面（例如测试）时没有 Scope，退回默认外观，不让页面崩。
    return scope?.notifier ?? _fallback;
  }
}
