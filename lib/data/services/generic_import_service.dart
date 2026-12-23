import 'dart:convert';
import 'dart:typed_data';

import 'package:fast_gbk/fast_gbk.dart';

import '../../domain/models/totp_config.dart';
import '../models/kdbx_transfer_data.dart';
import 'totp_service.dart';

/// 通用备份导入：不看文件后缀，只按内容识别。
/// 依次尝试：JSON → 带分隔符表格 → 键值块（应用/账号/密码）→ 无表头按列猜。
/// 编码依次尝试：UTF-8(BOM) → UTF-16(BOM/零字节) → UTF-8 → GBK。
class GenericImportService {
  const GenericImportService({TotpService totpService = const TotpService()})
    : _totpService = totpService;

  final TotpService _totpService;

  static const _defaultGroup = '导入';

  KdbxImportData decode(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw const FormatException('文件是空的，没有读到内容');
    }
    final text = _decodeText(bytes);
    if (text.trim().isEmpty) {
      throw const FormatException('文件里只有空白，没有可导入的内容');
    }
    final trimmed = text.trimLeft();
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      final entries = _decodeJson(trimmed);
      if (entries.isNotEmpty) return KdbxImportData(entries: entries);
    }

    // 键值块（含账号本子模板）优先：特征明确，不会被误当成表格
    final blocks = _tryKeyValueBlocks(trimmed);
    if (blocks.isNotEmpty && _looksLikeKeyValue(trimmed)) {
      return KdbxImportData(entries: blocks);
    }

    final table = _tryDelimited(trimmed);
    if (table != null && table.isNotEmpty) {
      return KdbxImportData(entries: table);
    }

    if (blocks.isNotEmpty) {
      return KdbxImportData(entries: blocks);
    }

    throw FormatException(_failureHint(trimmed));
  }

  /// 认不出时给出更具体的中文提示，方便用户判断自己的文件结构。
  String _failureHint(String text) {
    final lines = const LineSplitter()
        .convert(text)
        .where((line) => line.trim().isNotEmpty)
        .toList();
    if (lines.isEmpty) return '文件里没有可读的行';
    final first = lines.first;
    final pieces = first
        .split(RegExp(r'[,;\t|]'))
        .where((part) => part.trim().isNotEmpty)
        .length;
    final hint = pieces > 1 ? '第一行看起来分成 $pieces 列' : '第一行是整段文字，没有分隔符号';
    return '没认出密码在哪一列（$hint）。可以在文件第一行加一行列名，例如：名称,账号,密码';
  }

  // ---------------------------------------------------------------- 编码

  String _decodeText(Uint8List bytes) {
    // UTF-8 BOM
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      return utf8.decode(bytes.sublist(3), allowMalformed: true);
    }
    // UTF-16 BOM
    if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
      return _decodeUtf16(bytes.sublist(2), littleEndian: true);
    }
    if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
      return _decodeUtf16(bytes.sublist(2), littleEndian: false);
    }
    // 没有 BOM 但零字节很多：多半是 UTF-16
    if (_looksLikeUtf16(bytes)) {
      final littleEndian = bytes.length > 1 && bytes[1] == 0x00;
      return _decodeUtf16(bytes, littleEndian: littleEndian);
    }
    // 先按严格 UTF-8，不行再 GBK（中文 txt 最常见的两种）
    try {
      return utf8.decode(bytes);
    } on FormatException {
      try {
        return gbk.decode(bytes);
      } catch (_) {
        return utf8.decode(bytes, allowMalformed: true);
      }
    }
  }

  bool _looksLikeUtf16(Uint8List bytes) {
    final limit = bytes.length < 400 ? bytes.length : 400;
    if (limit < 4) return false;
    var zeros = 0;
    for (var i = 0; i < limit; i++) {
      if (bytes[i] == 0) zeros++;
    }
    return zeros > limit * 0.3;
  }

  String _decodeUtf16(Uint8List bytes, {required bool littleEndian}) {
    final units = <int>[];
    for (var i = 0; i + 1 < bytes.length; i += 2) {
      units.add(
        littleEndian
            ? bytes[i] | (bytes[i + 1] << 8)
            : (bytes[i] << 8) | bytes[i + 1],
      );
    }
    return String.fromCharCodes(units);
  }

  // ---------------------------------------------------------------- 表格

  List<KdbxImportEntry>? _tryDelimited(String text) {
    final delimiter = _detectDelimiter(text);
    if (delimiter == null) return null;
    final rows = _splitRows(text, delimiter);
    if (rows.length < 2) return null;

    Map<String, int>? columns;
    var dataStart = 0;
    for (var i = 0; i < rows.length && i < 5; i++) {
      final mapping = _mapHeader(rows[i]);
      if (mapping != null) {
        columns = mapping;
        dataStart = i + 1;
        break;
      }
    }

    final entries = <KdbxImportEntry>[];
    if (columns != null) {
      for (final row in rows.skip(dataStart)) {
        final entry = _entryFromColumns(row, columns);
        if (entry != null) entries.add(entry);
      }
      return entries;
    }

    // 没有表头：按列数猜（名称 / 账号 / 密码 / 备注）
    var start = rows.isNotEmpty && _looksLikeHeaderRow(rows.first) ? 1 : 0;
    for (final row in rows.skip(start)) {
      final entry = _entryFromPositional(row);
      if (entry != null) entries.add(entry);
    }
    return entries;
  }

  /// 首行全是短词、没有数字和 @、也没有点：基本就是列名。
  bool _looksLikeHeaderRow(List<String> row) {
    final cells = row
        .map((cell) => cell.trim())
        .where((cell) => cell.isNotEmpty);
    if (cells.isEmpty) return false;
    for (final cell in cells) {
      if (cell.length > 8) return false;
      if (RegExp(r'[0-9@]').hasMatch(cell)) return false;
      if (cell.contains('.')) return false;
    }
    return true;
  }

  Map<String, int>? _mapHeader(List<String> row) {
    final mapping = <String, int>{};
    for (var index = 0; index < row.length; index++) {
      final key = _matchField(_normalizeKey(row[index]));
      if (key == null) continue;
      mapping.putIfAbsent(key, () => index);
    }
    if (mapping.containsKey('password')) return mapping;
    return null;
  }

  String? _matchField(String normalized) {
    bool hit(List<String> keys) =>
        keys.map(_normalizeKey).any((key) => key == normalized);

    if (hit(_passwordKeys)) return 'password';
    if (hit(_titleKeys)) return 'title';
    if (hit(_usernameKeys)) return 'username';
    if (hit(_urlKeys)) return 'url';
    if (hit(_notesKeys)) return 'notes';
    if (hit(_groupKeys)) return 'group';
    if (hit(_totpKeys)) return 'totp';
    if (normalized == 'fav' ||
        normalized == 'favorite' ||
        normalized == '收藏') {
      return 'favorite';
    }
    if (hit(_tagsKeys)) return 'tags';
    return null;
  }

  KdbxImportEntry? _entryFromColumns(
    List<String> row,
    Map<String, int> columns,
  ) {
    String read(String field) {
      final index = columns[field];
      if (index == null || index >= row.length) return '';
      return row[index].trim();
    }

    return _build(
      title: read('title'),
      username: read('username'),
      password: read('password'),
      url: read('url'),
      notes: read('notes'),
      group: read('group'),
      otp: read('totp'),
      favorite: read('favorite'),
    );
  }

  /// 无表头时按位置猜：1 列=密码，2 列=账号+密码，3 列=名称+账号+密码，
  /// 4 列以上=名称+账号+密码+备注。
  KdbxImportEntry? _entryFromPositional(List<String> row) {
    final cells = row.map((cell) => cell.trim()).toList();
    if (cells.every((cell) => cell.isEmpty)) return null;
    while (cells.isNotEmpty && cells.last.isEmpty) {
      cells.removeLast();
    }
    return switch (cells.length) {
      1 => _build(password: cells[0], title: ''),
      2 => _build(username: cells[0], password: cells[1], title: ''),
      3 => _build(title: cells[0], username: cells[1], password: cells[2]),
      _ => _build(
        title: cells[0],
        username: cells[1],
        password: cells[2],
        notes: cells.sublist(3).join(' '),
      ),
    };
  }

  // ---------------------------------------------------------------- 键值块

  /// 文本里是否真的出现「字段名：」这种行，避免把普通表格误判成键值块。
  bool _looksLikeKeyValue(String text) {
    var hits = 0;
    for (final raw in const LineSplitter().convert(text)) {
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('---')) continue;
      final match = RegExp(r'^([^:：]{1,10})[:：]').firstMatch(line);
      if (match == null) continue;
      if (_matchField(_normalizeKey(match.group(1)!)) != null) {
        hits++;
        if (hits >= 2) return true;
      }
    }
    return false;
  }

  /// 识别「名称：xxx / 账号：xxx / 密码：xxx」这种一块一块的 txt，
  /// 包括「账号本子」的模板格式：前面有模板说明、值可以写在下一行（多行值）。
  List<KdbxImportEntry> _tryKeyValueBlocks(String text) {
    final lines = const LineSplitter().convert(text);
    final entries = <KdbxImportEntry>[];
    final values = <String, StringBuffer>{};
    var skipBlock = false;
    String? field;

    void reset() {
      values.clear();
      field = null;
    }

    void flush() {
      if (values.isEmpty) {
        reset();
        return;
      }
      String read(String key) => values[key]?.toString().trim() ?? '';

      // 多行值：密码只取第一行，其余内容并入备注，避免把说明文字当成密码的一部分
      var password = read('password');
      final extraLines = <String>[];
      if (password.contains('\n')) {
        final parts = password.split('\n');
        password = parts.first.trim();
        extraLines.addAll(
          parts.skip(1).map((line) => line.trim()).where((line) => line.isNotEmpty),
        );
      }
      var notes = read('notes');
      if (extraLines.isNotEmpty) {
        notes = [notes, ...extraLines].where((v) => v.isNotEmpty).join('\n');
      }

      final entry = _build(
        title: read('title'),
        username: read('username'),
        password: password,
        url: read('url'),
        notes: notes,
        group: read('group'),
        otp: read('totp'),
        tagsValue: read('tags'),
      );
      if (entry != null) entries.add(entry);
      reset();
    }

    for (final raw in lines) {
      final line = raw.trim();
      // 模板说明块：用 ------ 分隔，里面的内容整段跳过
      if (line.startsWith('---') || line.startsWith('===')) {
        skipBlock = !skipBlock;
        continue;
      }
      if (skipBlock) continue;
      if (line.contains('模板说明')) continue;
      if (line.toUpperCase().replaceAll(' ', '').startsWith('ACCOUNTBOX')) {
        continue;
      }
      if (line.isEmpty) {
        flush();
        continue;
      }
      final match = RegExp(r'^([^:：]{1,10})[:：]\s*(.*)$').firstMatch(line);
      if (match != null) {
        final key = _matchField(_normalizeKey(match.group(1)!));
        if (key != null) {
          // 新的「名称」意味着上一条已经写完
          if (key == 'title' &&
              (values.containsKey('title') || values.containsKey('password'))) {
            flush();
          }
          field = key;
          values[key] = StringBuffer(match.group(2)!.trim());
          continue;
        }
      }
      // 不是字段行：作为上一个字段的续行（值写在下一行的情况）
      final current = field;
      if (current == null) continue;
      final buffer = values[current];
      if (buffer == null) continue;
      if (buffer.isNotEmpty) buffer.write('\n');
      buffer.write(line);
    }
    flush();
    return entries;
  }

  // ---------------------------------------------------------------- 组装

  KdbxImportEntry? _build({
    String title = '',
    String username = '',
    String password = '',
    String url = '',
    String notes = '',
    String group = '',
    String otp = '',
    String favorite = '',
    String tagsValue = '',
  }) {
    if (password.isEmpty && title.isEmpty && url.isEmpty && username.isEmpty) {
      return null;
    }
    TotpConfig? totp;
    String? totpError;
    if (otp.trim().isNotEmpty) {
      try {
        totp = _totpService.parse(otp);
      } catch (error) {
        totpError = error is FormatException ? error.message : '动态码无法解析';
      }
    }
    final effectiveTitle = title.trim().isNotEmpty
        ? title.trim()
        : (username.trim().isNotEmpty
              ? username.trim()
              : (url.trim().isNotEmpty ? url.trim() : '（无名称）'));
    final now = DateTime.now().toUtc();
    return KdbxImportEntry(
      groupName: group.trim().isEmpty ? _defaultGroup : group.trim(),
      title: effectiveTitle,
      username: username.trim(),
      password: password,
      url: url.trim(),
      notes: notes.trim(),
      tags: _splitTags(tagsValue),
      totp: totp,
      totpError: totpError,
      favorite:
          favorite.trim() == '1' || favorite.trim().toLowerCase() == 'true',
      createdAt: now,
      updatedAt: now,
    );
  }

  static const _titleKeys = [
    'name',
    'title',
    'account',
    'accountname',
    'app',
    'application',
    '名称',
    '标题',
    '账号名称',
    '条目名称',
    '项目',
    '应用',
    '网站名称',
  ];

  static const _usernameKeys = [
    'username',
    'login',
    'loginname',
    'user',
    '用户名',
    '账号',
    '登录名',
    '用户',
    'email',
    '邮件',
    '邮箱',
    '手机号',
    '手机',
  ];

  static const _passwordKeys = ['password', 'pass', 'pwd', '密码', '口令'];

  static const _urlKeys = [
    'url',
    'website',
    'site',
    'loginuri',
    'uri',
    'link',
    '网址',
    '网站',
    '登录地址',
    '地址',
  ];

  static const _notesKeys = [
    'notes',
    'note',
    'extra',
    'comment',
    'comments',
    'memo',
    '备注',
    '说明',
    '备注信息',
    '描述',
  ];

  static const _groupKeys = [
    'group',
    'grouping',
    'groupname',
    'folder',
    'collection',
    'category',
    'path',
    '分组',
    '文件夹',
    '分类',
    '目录',
    '标签分组',
  ];

  static const _tagsKeys = ['tags', 'tag', 'label', 'labels', '标签'];

  static const _totpKeys = [
    'totp',
    'otp',
    'logintotp',
    'authenticator',
    '动态码',
    '动态密码',
    '验证码',
  ];

  String _normalizeKey(String value) {
    final buffer = StringBuffer();
    for (final rune in value.trim().toLowerCase().runes) {
      if (rune == 0x20 ||
          rune == 0x5F ||
          rune == 0x2D ||
          rune == 0x2E ||
          rune == 0x22 ||
          rune == 0x27) {
        continue;
      }
      buffer.writeCharCode(rune);
    }
    return buffer.toString();
  }

  String? _detectDelimiter(String text) {
    final sample = const LineSplitter()
        .convert(text)
        .take(6)
        .where((line) => line.trim().isNotEmpty)
        .join('\n');
    if (sample.isEmpty) return null;
    const candidates = [',', ';', '\t', '|'];
    String? best;
    var bestCount = 1;
    for (final candidate in candidates) {
      final count = candidate.allMatches(sample).length;
      if (count > bestCount) {
        bestCount = count;
        best = candidate;
      }
    }
    if (best != null) return best;
    // 退一步：连续两个以上空格也算分隔（很多 txt 是这么排的）
    if (RegExp(r'[ ]{2,}').hasMatch(sample)) return '  ';
    if (RegExp(r'[ ]').allMatches(sample).length >= 2) return ' ';
    return null;
  }

  List<List<String>> _splitRows(String text, String delimiter) {
    if (delimiter == '  ') {
      return const LineSplitter()
          .convert(text)
          .where((line) => line.trim().isNotEmpty)
          .map((line) => line.trim().split(RegExp(r'[ ]{2,}')))
          .toList();
    }
    if (delimiter == ' ') {
      return const LineSplitter()
          .convert(text)
          .where((line) => line.trim().isNotEmpty)
          .map((line) => line.trim().split(RegExp(r'\s+')))
          .toList();
    }

    final rows = <List<String>>[];
    var field = StringBuffer();
    var row = <String>[];
    var inQuotes = false;
    var index = 0;

    void endField() {
      row.add(field.toString());
      field = StringBuffer();
    }

    void endRow() {
      endField();
      rows.add(row);
      row = <String>[];
    }

    while (index < text.length) {
      final char = text[index];
      if (inQuotes) {
        if (char == '"') {
          if (index + 1 < text.length && text[index + 1] == '"') {
            field.write('"');
            index += 2;
            continue;
          }
          inQuotes = false;
          index++;
          continue;
        }
        field.write(char);
        index++;
        continue;
      }
      if (char == '"') {
        inQuotes = true;
        index++;
        continue;
      }
      if (char == delimiter) {
        endField();
        index++;
        continue;
      }
      if (char == '\r') {
        endRow();
        if (index + 1 < text.length && text[index + 1] == '\n') index++;
        index++;
        continue;
      }
      if (char == '\n') {
        endRow();
        index++;
        continue;
      }
      field.write(char);
      index++;
    }
    if (field.isNotEmpty || row.isNotEmpty) endRow();
    return rows
        .where((item) => item.any((cell) => cell.trim().isNotEmpty))
        .toList();
  }

  // ---------------------------------------------------------------- JSON

  List<KdbxImportEntry> _decodeJson(String text) {
    Object? root;
    try {
      root = jsonDecode(text);
    } catch (_) {
      return const [];
    }
    final folderNames = <String, String>{};
    final entries = <KdbxImportEntry>[];

    if (root is Map) {
      final folders = root['folders'];
      if (folders is List) {
        for (final folder in folders) {
          if (folder is Map && folder['id'] != null && folder['name'] != null) {
            folderNames['${folder['id']}'] = '${folder['name']}';
          }
        }
      }
    }

    _walkJson(root, folderNames, entries, 0);
    return entries;
  }

  void _walkJson(
    Object? node,
    Map<String, String> folderNames,
    List<KdbxImportEntry> entries,
    int depth,
  ) {
    if (depth > 8) return;
    if (node is List) {
      for (final child in node) {
        _walkJson(child, folderNames, entries, depth + 1);
      }
      return;
    }
    if (node is! Map) return;

    final entry = _entryFromJsonMap(node, folderNames);
    if (entry != null) {
      entries.add(entry);
      return;
    }
    for (final value in node.values) {
      if (value is List || value is Map) {
        _walkJson(value, folderNames, entries, depth + 1);
      }
    }
  }

  KdbxImportEntry? _entryFromJsonMap(
    Map<Object?, Object?> map,
    Map<String, String> folderNames,
  ) {
    final login = map['login'];
    final loginMap = login is Map ? login : const <Object?, Object?>{};

    String read(List<Object?> keys, [Map<Object?, Object?>? source]) {
      final from = source ?? map;
      for (final key in keys) {
        final value = from[key];
        if (value is String && value.trim().isNotEmpty) return value.trim();
      }
      return '';
    }

    var password = read(const ['password', '密码'], loginMap);
    if (password.isEmpty) {
      password = read(const ['password', '密码', 'pass', 'pwd']);
    }
    if (password.isEmpty) return null;

    var username = read(const [
      'username',
      'login',
      'user',
      '用户名',
      '账号',
    ], loginMap);
    if (username.isEmpty) {
      username = read(const [
        'username',
        'userName',
        'login',
        'loginName',
        'user',
        'email',
        '用户名',
        '账号',
      ]);
    }

    var title = read(const ['name', 'title', '名称', '标题']);
    if (title.isEmpty) title = username;

    var url = read(const ['url', 'loginUri', 'uri', 'website', '网址'], loginMap);
    if (url.isEmpty) {
      final uris = loginMap['uris'];
      if (uris is List && uris.isNotEmpty) {
        final first = uris.first;
        if (first is Map) {
          final uri = first['uri'];
          if (uri is String) url = uri.trim();
        } else if (first is String) {
          url = first.trim();
        }
      }
      if (url.isEmpty) {
        url = read(const ['url', 'uri', 'website', 'loginUri', '网址', '网站']);
      }
    }

    final notes = read(const ['notes', 'note', 'comment', '备注', '说明']);

    var group = read(const [
      'group',
      'groupName',
      'folder',
      'folderName',
      '分组',
      '文件夹',
    ]);
    if (group.isEmpty) {
      final folderId = map['folderId'];
      if (folderId != null) group = folderNames['$folderId'] ?? '';
    }

    var otp = read(const ['totp', 'otp', 'loginTotp', '动态码'], loginMap);
    if (otp.isEmpty) {
      otp = read(const ['totp', 'otp', 'loginTotp', '动态码']);
    }

    final entry = _build(
      title: title,
      username: username,
      password: password,
      url: url,
      notes: notes,
      group: group,
      otp: otp,
      favorite: map['favorite'] == true ? '1' : '',
    );
    if (entry == null) return null;

    final created = _parseTime(map['creationDate'] ?? map['createdAt']);
    final updated = _parseTime(
      map['revisionDate'] ?? map['modifiedAt'] ?? map['updatedAt'],
    );
    if (created == null && updated == null) return entry;
    return KdbxImportEntry(
      groupName: entry.groupName,
      title: entry.title,
      username: entry.username,
      password: entry.password,
      url: entry.url,
      notes: entry.notes,
      tags: entry.tags,
      totp: entry.totp,
      totpError: entry.totpError,
      favorite: entry.favorite,
      createdAt: created ?? entry.createdAt,
      updatedAt: updated ?? entry.updatedAt,
    );
  }

  List<String> _splitTags(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return const [];
    return value
        .split(RegExp(r'[,，、;；\s]+'))
        .map((tag) => tag.trim())
        .where((tag) => tag.isNotEmpty)
        .toList();
  }

  DateTime? _parseTime(Object? value) {
    if (value is! String || value.trim().isEmpty) return null;
    return DateTime.tryParse(value)?.toUtc();
  }
}
