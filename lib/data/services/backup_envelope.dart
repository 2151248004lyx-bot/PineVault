import 'dart:convert';

/// 备份内容解码结果：密码库密文 + 可选的外观包。
class BackupPayload {
  const BackupPayload({required this.vault, this.appearance});

  final String vault;
  final String? appearance;

  bool get hasAppearance => appearance != null && appearance!.isNotEmpty;
}

/// 备份信封：把「加密的密码库」和「外观/背景/主题」放进同一个 .pvlt 文件。
/// 旧版备份就是一段纯密文，这里的 [unwrap] 原样返回，保持向后兼容。
class BackupEnvelope {
  const BackupEnvelope._();

  static const kind = 'pinevault-backup';
  static const version = 2;

  static String wrap(String vault, String? appearance) {
    return jsonEncode({
      'kind': kind,
      'version': version,
      'vault': vault,
      if (appearance != null && appearance.isNotEmpty) 'appearance': appearance,
    });
  }

  static BackupPayload unwrap(String raw) {
    final trimmed = raw.trimLeft();
    if (!trimmed.startsWith('{')) {
      return BackupPayload(vault: raw);
    }
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map && decoded['kind'] == kind) {
        final vault = decoded['vault'];
        if (vault is String && vault.isNotEmpty) {
          final appearance = decoded['appearance'];
          return BackupPayload(
            vault: vault,
            appearance: appearance is String ? appearance : null,
          );
        }
      }
    } on FormatException {
      // 不是信封，按旧格式处理
    }
    return BackupPayload(vault: raw);
  }
}
