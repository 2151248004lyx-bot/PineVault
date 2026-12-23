import 'dart:convert';
import 'dart:typed_data';

import '../../domain/models/totp_config.dart';
import '../models/kdbx_transfer_data.dart';
import 'totp_service.dart';

/// 通用备份导入：不依赖文件后缀，按内容自动识别表格（CSV/TSV）或 JSON。
/// 兼容 Chrome / Edge / 三星浏览器、Bitwarden、LastPass、1Password、
/// KeePass CSV 以及各类"名称+账号+密码"三列表格。
class GenericImportService {
  const GenericImportService({TotpService totpService = const TotpService()})
    : _totpService = totpService;

  final TotpService _totpService;

  static const _defaultGroup = '导入';

  KdbxImportData decode(Uint8List bytes) {
    final text = _decodeText(bytes);
    if (text.trim().isEmpty) {
      throw const FormatException('文件是空的，没有读到内容');
    }
    final first = text.trimLeft();
    if (first.startsWith('{') || first.startsWith('[')) {
      return KdbxImportData(entries: _decodeJson(text));
    }
    return KdbxImportData(entries: _decodeDelimited(text));
  }

  String _decodeText(Uint8List bytes) {
    var data = bytes;
    if (data.length >= 3 &&
        data[0] == 0xEF &&
        data[1] == 0xBB &&
        data[2] == 0xBF) {
      data = data.sublist(3);
    }
    try {
      return utf8.decode(data);
    } on FormatException {
      return utf8.decode(data, allowMalformed: true);
    }
  }

  // ---------------------------------------------------------------- 表格

  List<KdbxImportEntry> _decodeDelimited(String text) {
    final rows = _splitRows(text);
    if (rows.length < 2) {
      throw const FormatException('表格里只有一行，没有可导入的密码记录');
    }
    final header = rows.first.map(_normalizeKey).toList();
    final hasPasswordColumn = header.any(
      (key) => _passwordKeys.map(_normalizeKey).contains(key),
    );
    if (!hasPasswordColumn) {
      throw const FormatException('没认出密码列，请确认表格里有"密码/password"这一列');
    }
    final entries = <KdbxImportEntry>[];
    for (final row in rows.skip(1)) {
      if (row.every((cell) => cell.trim().isEmpty)) continue;
      final map = <String, String>{};
      for (var i = 0; i < header.length && i < row.length; i++) {
        if (header[i].isEmpty) continue;
        map[header[i]] = row[i].trim();
      }
      final entry = _entryFromMap(map);
      if (entry != null) entries.add(entry);
    }
    if (entries.isEmpty) {
      throw const FormatException('没认出密码列，请确认表格里有"密码/password"这一列');
    }
    return entries;
  }

  KdbxImportEntry? _entryFromMap(Map<String, String> map) {
    String? pick(List<String> keys) {
      for (final key in keys) {
        final value = map[_normalizeKey(key)];
        if (value != null && value.isNotEmpty) return value;
      }
      return null;
    }

    final password = pick(_passwordKeys);
    final username = pick(_usernameKeys) ?? '';
    final title = pick(_titleKeys) ?? username;
    final url = pick(_urlKeys) ?? '';
    final notes = pick(_notesKeys) ?? '';
    final group = pick(_groupKeys);
    final otp = pick(_totpKeys);
    final fav = pick(const ['fav', 'favorite', '收藏']);

    if ((password ?? '').isEmpty && title.isEmpty && url.isEmpty) return null;

    TotpConfig? totp;
    String? totpError;
    if (otp != null && otp.trim().isNotEmpty) {
      try {
        totp = _totpService.parse(otp);
      } catch (error) {
        totpError = error is FormatException ? error.message : '动态码无法解析';
      }
    }

    final now = DateTime.now().toUtc();
    return KdbxImportEntry(
      groupName: (group == null || group.trim().isEmpty)
          ? _defaultGroup
          : group.trim(),
      title: title.trim(),
      username: username,
      password: password ?? '',
      url: url,
      notes: notes,
      tags: const [],
      totp: totp,
      totpError: totpError,
      favorite: (fav ?? '').toLowerCase() == 'true' || fav == '1',
      createdAt: now,
      updatedAt: now,
    );
  }

  static const _titleKeys = [
    'name',
    'title',
    'account',
    'accountname',
    '名称',
    '标题',
    '账号名称',
    '条目名称',
    '项目',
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
    '标签',
    'tags',
  ];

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
      if (rune == 0x20 || rune == 0x5F || rune == 0x2D || rune == 0x2E) {
        continue;
      }
      buffer.writeCharCode(rune);
    }
    return buffer.toString();
  }

  List<List<String>> _splitRows(String text) {
    final lines = const LineSplitter().convert(text);
    final delimiter = _detectDelimiter(lines);
    if (delimiter == null) {
      throw const FormatException('没看出表格的分隔符，请导成 CSV 再试');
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
    return rows.where((item) => item.any((cell) => cell.trim().isNotEmpty)).toList();
  }

  String? _detectDelimiter(List<String> lines) {
    final sample = lines.take(3).join('\n');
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
    return best;
  }

  // ---------------------------------------------------------------- JSON

  List<KdbxImportEntry> _decodeJson(String text) {
    Object? root;
    try {
      root = jsonDecode(text);
    } catch (error) {
      throw const FormatException('看起来是 JSON，但格式有错，解析失败');
    }
    final folderNames = <String, String>{};
    final entries = <KdbxImportEntry>[];

    // Bitwarden：folders 提供 id -> 名称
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
    if (entries.isEmpty) {
      throw const FormatException('这份 JSON 里没找到带密码的条目');
    }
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

    final password =
        read(const ['password', '密码'], loginMap).isNotEmpty
        ? read(const ['password', '密码'], loginMap)
        : read(const ['password', '密码', 'pass', 'pwd']);
    if (password.isEmpty) return null;

    var username = read(const ['username', 'login', 'user', '用户名', '账号'], loginMap);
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

    var group = read(const ['group', 'groupName', 'folder', 'folderName', '分组', '文件夹']);
    if (group.isEmpty) {
      final folderId = map['folderId'];
      if (folderId != null) group = folderNames['$folderId'] ?? '';
    }

    var otp = read(const ['totp', 'otp', 'loginTotp', '动态码'], loginMap);
    if (otp.isEmpty) {
      otp = read(const ['totp', 'otp', 'loginTotp', '动态码']);
    }
    TotpConfig? totp;
    String? totpError;
    if (otp.isNotEmpty) {
      try {
        totp = _totpService.parse(otp);
      } catch (error) {
        totpError = error is FormatException ? error.message : '动态码无法解析';
      }
    }

    final favorite = map['favorite'] == true;
    final now = DateTime.now().toUtc();
    final created = _parseTime(map['creationDate'] ?? map['createdAt']) ?? now;
    final updated =
        _parseTime(map['revisionDate'] ?? map['modifiedAt'] ?? map['updatedAt']) ??
        created;

    return KdbxImportEntry(
      groupName: group.isEmpty ? _defaultGroup : group,
      title: title.isEmpty ? '（无名称）' : title,
      username: username,
      password: password,
      url: url,
      notes: notes,
      tags: const [],
      totp: totp,
      totpError: totpError,
      favorite: favorite,
      createdAt: created,
      updatedAt: updated,
    );
  }

  DateTime? _parseTime(Object? value) {
    if (value is! String || value.trim().isEmpty) return null;
    return DateTime.tryParse(value)?.toUtc();
  }
}
