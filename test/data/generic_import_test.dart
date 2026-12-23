import 'dart:convert';
import 'dart:typed_data';

import 'package:fast_gbk/fast_gbk.dart';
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

    test('没有密码列时按列位置宽松识别，不直接拒绝', () {
      final data = service.decode(_bytes('名称,网址\n淘宝,taobao.com\n'));
      expect(data.entries, hasLength(1));
      expect(data.entries.single.password, 'taobao.com');
    });

    test('完全是散文、没有分隔符时给出中文提示', () {
      expect(
        () => service.decode(_bytes('这是我的密码笔记\n全部都记在这里了\n')),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('列'),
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

  group('编码与松散格式', () {
    test('GBK 编码的中文 txt 也能读', () {
      final bytes = Uint8List.fromList(gbk.encode('名称,账号,密码\n淘宝,user1,pw1\n'));
      final entry = service.decode(bytes).entries.single;
      expect(entry.title, '淘宝');
      expect(entry.username, 'user1');
      expect(entry.password, 'pw1');
    });

    test('UTF-16LE 带 BOM 的 txt 也能读', () {
      const text = '名称\t账号\t密码\n微信\tuser2\tpw2\n';
      final units = text.codeUnits;
      final bytes = <int>[0xFF, 0xFE];
      for (final unit in units) {
        bytes.add(unit & 0xFF);
        bytes.add((unit >> 8) & 0xFF);
      }
      final entry = service.decode(Uint8List.fromList(bytes)).entries.single;
      expect(entry.title, '微信');
      expect(entry.password, 'pw2');
    });

    test('空格分隔、没有表头', () {
      final data = service.decode(
        _bytes('淘宝 user3 pw3\n微信 user4 pw4\n'),
      );
      expect(data.entries, hasLength(2));
      expect(data.entries.first.title, '淘宝');
      expect(data.entries.first.password, 'pw3');
    });

    test('键值块：应用 / 账号 / 密码', () {
      final data = service.decode(
        _bytes(
          '应用：支付宝\n账号：pay@163.com\n密码：pw5\n\n'
          '应用：网易云\n账号：cloud@163.com\n密码：pw6\n',
        ),
      );
      expect(data.entries, hasLength(2));
      expect(data.entries.first.title, '支付宝');
      expect(data.entries.first.password, 'pw5');
      expect(data.entries.last.title, '网易云');
    });
  });

  group('账号本子（ACCOUNTBOX）模板', () {
    const sample = 'ACCOUNTBOX_TEXT_11\n'
        '\n'
        '----------- 模板说明 -----------\n'
        '1. 多个账号内容之间，用一行空行隔开\n'
        '2. 名称字段，是必须填写的，不能缺失\n'
        '3. 标签字段，多个标签名用中文，拼接\n'
        '4. 所有字段名称内容，用中文的：拼接\n'
        '5. 请勿改动前 11 行否则可能无法导入\n'
        '6. 请从第 12 行开始编写你的个人数据\n'
        '----------- 模板说明 -----------\n'
        '\n'
        '名称：示例甲\n'
        '账号：user_demo\n'
        '密码：\n'
        'sk-demo-0000\n'
        '\n'
        '备注：\n'
        '标签：\n'
        '\n'
        '\n'
        '名称：示例乙\n'
        '账号：123456789\n'
        '密码：pass_demo\n'
        '多出来的一行\n'
        '备注：\n'
        '标签：工作，个人\n';

    test('说明块被跳过，值写在下一行也能读到', () {
      final entries = service.decode(_bytes(sample)).entries;
      expect(entries, hasLength(2));

      final first = entries.first;
      expect(first.title, '示例甲');
      expect(first.username, 'user_demo');
      expect(first.password, 'sk-demo-0000');
      expect(first.notes, isEmpty);

      final second = entries.last;
      expect(second.title, '示例乙');
      expect(second.password, 'pass_demo');
      expect(second.notes, contains('多出来的一行'));
      expect(second.tags, ['工作', '个人']);
    });

    test('没有说明块的纯键值块也认', () {
      final entries = service.decode(
        _bytes('名称：甲\n账号：u1\n密码：p1\n\n名称：乙\n密码：p2\n'),
      ).entries;
      expect(entries, hasLength(2));
      expect(entries.last.title, '乙');
      expect(entries.last.password, 'p2');
    });
  });
}
