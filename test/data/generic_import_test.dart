import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pine_vault/data/services/backup_envelope.dart';
import 'package:pine_vault/data/services/generic_import_service.dart';

Uint8List _bytes(String text) => Uint8List.fromList(utf8.encode(text));

void main() {
  const service = GenericImportService();

  group('表格导入', () {
    test('Chrome 风格 CSV：名称/网址/账号/密码', () {
      final data = service.decode(
        _bytes(
          'name,url,username,password,note\n'
          '淘宝,https://taobao.com,user_a,pass_a,备注一\n'
          '微信,https://weixin.qq.com,user_b,pass_b,\n',
        ),
      );
      expect(data.entries, hasLength(2));
      expect(data.entries.first.title, '淘宝');
      expect(data.entries.first.username, 'user_a');
      expect(data.entries.first.password, 'pass_a');
      expect(data.entries.first.url, 'https://taobao.com');
      expect(data.entries.first.notes, '备注一');
      expect(data.entries.first.groupName, '导入');
    });

    test('LastPass 风格：分组列进入 groupName', () {
      final data = service.decode(
        _bytes(
          'url,username,password,extra,name,grouping,fav\n'
          'https://a.com,u1,p1,note,站点A,工作,1\n',
        ),
      );
      final entry = data.entries.single;
      expect(entry.title, '站点A');
      expect(entry.groupName, '工作');
      expect(entry.favorite, isTrue);
      expect(entry.notes, 'note');
    });

    test('带引号的逗号与换行不会把一条拆成两条', () {
      final data = service.decode(
        _bytes(
          'name,username,password,notes\n'
          '"站点, 带逗号",u1,p1,"第一行\n第二行"\n',
        ),
      );
      final entry = data.entries.single;
      expect(entry.title, '站点, 带逗号');
      expect(entry.notes, contains('\n'));
    });

    test('分号分隔与中文表头', () {
      final data = service.decode(
        _bytes('名称;账号;密码\n网易云;cloud@163.com;pw123\n'),
      );
      final entry = data.entries.single;
      expect(entry.title, '网易云');
      expect(entry.username, 'cloud@163.com');
      expect(entry.password, 'pw123');
    });

    test('制表符分隔也能认', () {
      final data = service.decode(_bytes('名称\t账号\t密码\nB站\tbili\tpw\n'));
      expect(data.entries.single.title, 'B站');
    });

    test('没有密码列时给出中文错误', () {
      expect(
        () => service.decode(_bytes('名称,网址\n淘宝,taobao.com\n')),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('密码'),
          ),
        ),
      );
    });
  });

  group('JSON 导入', () {
    test('Bitwarden 结构：login 子对象与文件夹名', () {
      final json = jsonEncode({
        'folders': [
          {'id': 'f1', 'name': '购物'},
        ],
        'items': [
          {
            'name': '淘宝',
            'notes': '备注',
            'favorite': true,
            'login': {
              'username': 'u1',
              'password': 'p1',
              'uris': [
                {'uri': 'https://taobao.com'},
              ],
            },
            'folderId': 'f1',
          },
        ],
      });
      final entry = service.decode(_bytes(json)).entries.single;
      expect(entry.title, '淘宝');
      expect(entry.username, 'u1');
      expect(entry.password, 'p1');
      expect(entry.url, 'https://taobao.com');
      expect(entry.groupName, '购物');
      expect(entry.favorite, isTrue);
    });

    test('普通扁平行也能认', () {
      final json = jsonEncode([
        {'title': 'A站', 'username': 'ua', 'password': 'pa', 'url': 'a.com'},
        {'title': 'B站', 'username': 'ub', 'password': 'pb'},
      ]);
      final entries = service.decode(_bytes(json)).entries;
      expect(entries, hasLength(2));
      expect(entries.last.title, 'B站');
    });

    test('没有密码字段时报错', () {
      expect(
        () => service.decode(_bytes('{"foo":[{"name":"x"}]}')),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('备份信封', () {
    test('新旧格式都能解开', () {
      const legacy = 'cipher-text-abc';
      final legacyPayload = BackupEnvelope.unwrap(legacy);
      expect(legacyPayload.vault, legacy);
      expect(legacyPayload.hasAppearance, isFalse);

      final wrapped = BackupEnvelope.wrap('vault-1', '{"kind":"ui"}');
      final payload = BackupEnvelope.unwrap(wrapped);
      expect(payload.vault, 'vault-1');
      expect(payload.appearance, '{"kind":"ui"}');
      expect(payload.hasAppearance, isTrue);
    });

    test('没有外观时也能解出密码库', () {
      final payload = BackupEnvelope.unwrap(BackupEnvelope.wrap('v', null));
      expect(payload.vault, 'v');
      expect(payload.hasAppearance, isFalse);
    });
  });
}
