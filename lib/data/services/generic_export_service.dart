import '../../domain/models/vault_group.dart';
import '../../domain/models/vault_item.dart';

/// 把密码库导出成通用表格：Chrome / Edge / Bitwarden / KeePass / 1Password
/// 都能直接吃掉这份 CSV。
class GenericExportService {
  const GenericExportService();

  static const header = [
    'name',
    'url',
    'username',
    'password',
    'notes',
    'group',
    'favorite',
    'totp',
  ];

  String toCsv({
    required List<VaultItem> items,
    required List<VaultGroup> groups,
  }) {
    final groupNames = {
      for (final group in groups) group.id: group.name,
    };
    final buffer = StringBuffer()..writeln(header.join(','));
    for (final item in items) {
      buffer.writeln(
        [
          _cell(item.title),
          _cell(item.urls.isEmpty ? '' : item.urls.first),
          _cell(item.username),
          _cell(item.password),
          _cell(item.notes),
          _cell(groupNames[item.groupId] ?? '未分组'),
          _cell(item.favorite ? '1' : ''),
          _cell(_totpUri(item)),
        ].join(','),
      );
    }
    return buffer.toString();
  }

  String _totpUri(VaultItem item) {
    final totp = item.totp;
    if (totp == null) return '';
    final label = Uri.encodeComponent(item.title.isEmpty ? '松匣' : item.title);
    final issuer = Uri.encodeComponent('PineVault');
    return 'otpauth://totp/$label?secret=${totp.secret}'
        '&issuer=$issuer&digits=${totp.digits}&period=${totp.period}';
  }

  String _cell(String value) {
    if (value.isEmpty) return '';
    final needsQuote =
        value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    if (!needsQuote) return value;
    return '"${value.replaceAll('"', '""')}"';
  }
}
