import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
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
/// 文字明暗：自动按背景亮度、强制深色字、强制白色字。
enum PineInkMode { auto, dark, light }

/// 首页搜索框：常驻顶部，或收起来（点右上角放大镜/下拉才出现）。
enum PineSearchMode { inline, hidden }

/// 分组标签样式：圆胶囊，或只有文字没有底。
enum PineChipStyle { pill, label }

enum PinePageSlot {
  home('首页'),
  unlock('解锁页'),
  detail('条目详情'),
  settings('设置页');

  const PinePageSlot(this.label);

  final String label;
}

/// 一键主题套装：一套里包含主色、配套背景和画面参数。
class PineThemeSet {
  const PineThemeSet({
    required this.name,
    required this.primary,
    required this.preset,
    this.veil = 0.30,
    this.surfaceOpacity = 0.34,
    this.inkMode = PineInkMode.auto,
    this.textOutline = 0,
  });

  final String name;
  final Color primary;
  final PineBgPreset preset;
  final double veil;
  final double surfaceOpacity;
  final PineInkMode inkMode;
  final double textOutline;

  static const all = <PineThemeSet>[
    PineThemeSet(
      name: '雾林绿',
      primary: Color(0xFF57F2A6),
      preset: PineBgPreset.forest,
      veil: 0.26,
      surfaceOpacity: 0.30,
    ),
    PineThemeSet(
      name: '墨绿流光',
      primary: Color(0xFF57F2A6),
      preset: PineBgPreset.green,
      veil: 0.30,
      surfaceOpacity: 0.34,
    ),
    PineThemeSet(
      name: '绿叶清透',
      primary: Color(0xFF6ED49A),
      preset: PineBgPreset.leaf,
      veil: 0.24,
      surfaceOpacity: 0.26,
    ),
    PineThemeSet(
      name: '星夜',
      primary: Color(0xFF9BB8D3),
      preset: PineBgPreset.star,
      veil: 0.28,
      surfaceOpacity: 0.30,
    ),
    PineThemeSet(
      name: '石纹银',
      primary: Color(0xFFC2CBD4),
      preset: PineBgPreset.marble,
      veil: 0.26,
      surfaceOpacity: 0.32,
    ),
    PineThemeSet(
      name: '沙丘暖',
      primary: Color(0xFFD9BC97),
      preset: PineBgPreset.dune,
      veil: 0.26,
      surfaceOpacity: 0.32,
    ),
    PineThemeSet(
      name: '水墨',
      primary: Color(0xFFB4A7C9),
      preset: PineBgPreset.ink,
      veil: 0.28,
      surfaceOpacity: 0.30,
    ),
    PineThemeSet(
      name: '几何',
      primary: Color(0xFFE0A9B8),
      preset: PineBgPreset.geo,
      veil: 0.28,
      surfaceOpacity: 0.30,
    ),
  ];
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
  bool _lightSurface = false;
  // 用户自己调的外观参数
  PineInkMode _inkMode = PineInkMode.auto;
  double _surfaceOpacity = 0.34;
  double _textScale = 1.0;
  double _textOutline = 0;
  PineSearchMode _searchMode = PineSearchMode.hidden;
  PineChipStyle _chipStyle = PineChipStyle.label;
  bool _showGroups = false;
  bool _loaded = false;

  Color get primary => _primary;
  PineBgPreset get globalPreset => _globalPreset;
  bool get perPageEnabled => _perPageEnabled;
  double get veil => _veil;
  double get imageBlur => _imageBlur;

  /// 文字明暗
  PineInkMode get inkMode => _inkMode;

  /// 卡片/搜索框/胶囊这些块的不透明度（0 全透，1 全实）
  double get surfaceOpacity => _surfaceOpacity;

  /// 全局字号缩放
  double get textScale => _textScale;

  /// 文字描边强度（0 = 关）
  double get textOutline => _textOutline;

  /// 首页搜索框呈现方式
  PineSearchMode get searchMode => _searchMode;

  /// 分组标签样式
  PineChipStyle get chipStyle => _chipStyle;

  /// 首页是否显示分组标签
  bool get showGroups => _showGroups;

  /// 浅底模式：背景偏亮时用深色字，避免白字看不见
  bool get lightSurface => _lightSurface;
  Brightness get brightness =>
      _lightSurface ? Brightness.light : Brightness.dark;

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

  void setInkMode(PineInkMode value) {
    if (_inkMode == value) return;
    _inkMode = value;
    notifyListeners();
    _persist();
  }

  void setSurfaceOpacity(double value) {
    _surfaceOpacity = value.clamp(0.0, 1.0);
    notifyListeners();
    _persist();
  }

  void setTextScale(double value) {
    _textScale = value.clamp(0.8, 1.5);
    notifyListeners();
    _persist();
  }

  void setTextOutline(double value) {
    _textOutline = value.clamp(0.0, 1.0);
    notifyListeners();
    _persist();
  }

  void setSearchMode(PineSearchMode value) {
    if (_searchMode == value) return;
    _searchMode = value;
    notifyListeners();
    _persist();
  }

  void setChipStyle(PineChipStyle value) {
    if (_chipStyle == value) return;
    _chipStyle = value;
    notifyListeners();
    _persist();
  }

  void setShowGroups(bool value) {
    if (_showGroups == value) return;
    _showGroups = value;
    notifyListeners();
    _persist();
  }

  /// 一键应用主题套装：主色、背景、遮罩、块不透明度、文字明暗一起换。
  void applyThemeSet(PineThemeSet set) {
    _primary = set.primary;
    _globalPreset = set.preset;
    _customGlobalPath = null;
    _veil = set.veil;
    _surfaceOpacity = set.surfaceOpacity;
    _inkMode = set.inkMode;
    _textOutline = set.textOutline;
    _lightSurface = false;
    _pagePresets.clear();
    _pageCustomPaths.clear();
    _perPageEnabled = false;
    notifyListeners();
    _persist();
  }

  /// 一键恢复默认观感（背景图和主题色不动）
  void resetFeel() {
    _inkMode = PineInkMode.auto;
    _surfaceOpacity = 0.34;
    _textScale = 1.0;
    _textOutline = 0;
    _searchMode = PineSearchMode.hidden;
    _chipStyle = PineChipStyle.label;
    _showGroups = false;
    _veil = 0.34;
    _imageBlur = 0;
    notifyListeners();
    _persist();
  }

  void setLightSurface(bool value) {
    if (_lightSurface == value) return;
    _lightSurface = value;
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
      _lightSurface = map['lightSurface'] as bool? ?? _lightSurface;
      _imageBlur = (map['blur'] as num?)?.toDouble() ?? _imageBlur;
      final ink = map['inkMode'];
      if (ink is String) {
        _inkMode = PineInkMode.values.firstWhere(
          (m) => m.name == ink,
          orElse: () => PineInkMode.auto,
        );
      }
      _surfaceOpacity =
          (map['surfaceOpacity'] as num?)?.toDouble() ?? _surfaceOpacity;
      _textScale = (map['textScale'] as num?)?.toDouble() ?? _textScale;
      _textOutline = (map['textOutline'] as num?)?.toDouble() ?? _textOutline;
      final search = map['searchMode'];
      if (search is String) {
        _searchMode = PineSearchMode.values.firstWhere(
          (m) => m.name == search,
          orElse: () => PineSearchMode.hidden,
        );
      }
      final chip = map['chipStyle'];
      if (chip is String) {
        _chipStyle = PineChipStyle.values.firstWhere(
          (m) => m.name == chip,
          orElse: () => PineChipStyle.label,
        );
      }
      _showGroups = map['showGroups'] as bool? ?? _showGroups;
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

  Map<String, Object?> toJson() {
    final pages = <String, String>{
      for (final e in _pagePresets.entries) e.key.name: 'preset:${e.value.name}',
      for (final e in _pageCustomPaths.entries) e.key.name: e.value,
    };
    return {
      'primary': _primary.value,
      'global': _globalPreset.name,
      'customGlobal': _customGlobalPath,
      'perPage': _perPageEnabled,
      'veil': _veil,
      'lightSurface': _lightSurface,
      'blur': _imageBlur,
      'inkMode': _inkMode.name,
      'surfaceOpacity': _surfaceOpacity,
      'textScale': _textScale,
      'textOutline': _textOutline,
      'searchMode': _searchMode.name,
      'chipStyle': _chipStyle.name,
      'showGroups': _showGroups,
      'pages': pages,
    };
  }

  Future<void> _persist() async {
    try {
      final payload = jsonEncode(toJson());
      final file = File('${(await _dir()).path}/$_fileName');
      await file.writeAsString(payload, flush: true);
    } catch (_) {
      // 写失败不打断界面。
    }
  }

  /// 导出外观包：配置 + 所有自定义背景图，打成单个文本文件，方便换手机带走。
  Future<String> exportBundle() async {
    final images = <String, String>{};
    final dir = await _bgDir();
    for (final entity in dir.listSync()) {
      if (entity is File) {
        final name = entity.uri.pathSegments.last;
        images[name] = base64Encode(await entity.readAsBytes());
      }
    }
    return jsonEncode({
      'kind': 'pinevault-ui-appearance',
      'version': 1,
      'config': toJson(),
      'images': images,
    });
  }

  /// 导入外观包：图片写回本地目录，配置立即生效。
  Future<bool> importBundle(String raw) async {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['kind'] != 'pinevault-ui-appearance') {
        return false;
      }
      final images = decoded['images'];
      if (images is Map) {
        final dir = await _bgDir();
        for (final entry in images.entries) {
          final name = entry.key.toString();
          final data = base64Decode(entry.value.toString());
          await File('${dir.path}/$name').writeAsBytes(data, flush: true);
        }
      }
      final config = decoded['config'];
      if (config is Map<String, dynamic>) {
        await File('${(await _dir()).path}/$_fileName')
            .writeAsString(jsonEncode(config), flush: true);
      }
      _pagePresets.clear();
      _pageCustomPaths.clear();
      _loaded = false;
      await load();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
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

  /// 把外观设置和所有自定义背景图打成一个 zip，换手机时带走。
  Future<File> exportToZip(File target) async {
    await _persist();
    final archive = Archive();
    final jsonFile = File('${(await _dir()).path}/$_fileName');
    if (await jsonFile.exists()) {
      final bytes = await jsonFile.readAsBytes();
      archive.addFile(ArchiveFile('ui_appearance.json', bytes.length, bytes));
    }
    final dir = await _bgDir();
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final bytes = await entity.readAsBytes();
      final name = entity.uri.pathSegments.last;
      archive.addFile(ArchiveFile('ui_bg/$name', bytes.length, bytes));
    }
    final data = ZipEncoder().encode(archive);
    await target.writeAsBytes(data, flush: true);
    return target;
  }

  /// 导入外观包：图片落到本机目录，旧机器的绝对路径换成新路径。
  Future<bool> importFromZip(File source) async {
    try {
      final bytes = await source.readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes);
      final dir = await _bgDir();
      final Map<String, String> nameToPath = {};
      Map<String, dynamic>? payload;
      for (final entry in archive) {
        if (!entry.isFile) continue;
        final data = entry.content as List<int>;
        if (entry.name == 'ui_appearance.json') {
          try {
            payload = jsonDecode(utf8.decode(data)) as Map<String, dynamic>;
          } catch (_) {}
          continue;
        }
        if (entry.name.startsWith('ui_bg/')) {
          final name = entry.name.substring('ui_bg/'.length);
          final file = File('${dir.path}/$name');
          await file.writeAsBytes(data, flush: true);
          nameToPath[name] = file.path;
        }
      }
      String? remap(String? oldPath) {
        if (oldPath == null) return null;
        final name = oldPath.split('/').last;
        return nameToPath[name] ?? oldPath;
      }

      if (payload == null) return false;
      final pageMap = (payload['pages'] as Map?) ?? const {};
      _primary = Color((payload['primary'] as num?)?.toInt() ?? _primary.value);
      final presetName = payload['global'] as String?;
      _globalPreset = PineBgPreset.values.firstWhere(
        (item) => item.name == presetName,
        orElse: () => _globalPreset,
      );
      _customGlobalPath = remap(payload['customGlobal'] as String?);
      _perPageEnabled = payload['perPage'] as bool? ?? _perPageEnabled;
      _veil = (payload['veil'] as num?)?.toDouble() ?? _veil;
      _lightSurface = payload['lightSurface'] as bool? ?? _lightSurface;
      _imageBlur = (payload['blur'] as num?)?.toDouble() ?? _imageBlur;
      _pagePresets.clear();
      _pageCustomPaths.clear();
      pageMap.forEach((key, value) {
        final slot = PinePageSlot.values.firstWhere(
          (item) => item.name == key,
          orElse: () => PinePageSlot.home,
        );
        final text = value as String;
        if (text.startsWith('preset:')) {
          final name = text.substring('preset:'.length);
          final preset = PineBgPreset.values.firstWhere(
            (item) => item.name == name,
            orElse: () => _globalPreset,
          );
          _pagePresets[slot] = preset;
        } else {
          final path = remap(text);
          if (path != null) _pageCustomPaths[slot] = path;
        }
      });
      await _persist();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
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
