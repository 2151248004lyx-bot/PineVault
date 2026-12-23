import 'package:flutter/material.dart';

import 'pine_theme.dart';

/// 品牌识别：按条目名称和网址猜出对应的品牌 logo。
/// 认得出就用真实品牌图标（assets/ui/brand/*.png），
/// 认不出就退回首字 + 主色底座，绝不乱套别的品牌。
class PineBrand {
  const PineBrand(this.key, this.label, this.color);

  final String key;
  final String label;
  final Color color;

  String get asset => 'assets/ui/brand/$key.png';

  static const _table = <PineBrand, List<String>>{
    PineBrand('taobao', '淘宝', Color(0xFFFF5000)): [
      '淘宝', 'taobao', 'tmall', '天猫', '阿里',
    ],
    PineBrand('wechat', '微信', Color(0xFF07C160)): [
      '微信', 'wechat', 'weixin', '公众号',
    ],
    PineBrand('alipay', '支付宝', Color(0xFF1677FF)): [
      '支付宝', 'alipay', '蚂蚁',
    ],
    PineBrand('bilibili', '哔哩哔哩', Color(0xFF00A1D6)): [
      '哔哩', 'bilibili', 'b站', 'bili',
    ],
    PineBrand('neteasecloudmusic', '网易云音乐', Color(0xFFE4393C)): [
      '网易云', 'netease', 'music.163', '163.com',
    ],
    PineBrand('steam', 'Steam', Color(0xFF66C0F4)): ['steam', '蒸汽'],
    PineBrand('zhihu', '知乎', Color(0xFF0084FF)): ['知乎', 'zhihu'],
    PineBrand('xiaohongshu', '小红书', Color(0xFFFF2442)): [
      '小红书', 'xiaohongshu', 'redbook', 'xhs',
    ],
    PineBrand('meituan', '美团', Color(0xFFFFD100)): ['美团', 'meituan'],
    PineBrand('tencentqq', 'QQ', Color(0xFF12B7F5)): [
      'qq', '腾讯', 'tencent',
    ],
    PineBrand('chinaeasternairlines', '东方航空', Color(0xFFC8102E)): [
      '东航', '东方航空', 'ceair', 'chinaeastern',
    ],
  };

  /// 命中返回品牌，否则返回 null。
  static PineBrand? match(String title, List<String> urls, {String? username}) {
    final haystack = '$title ${urls.join(' ')} ${username ?? ''}'.toLowerCase();
    for (final entry in _table.entries) {
      for (final keyword in entry.value) {
        if (haystack.contains(keyword.toLowerCase())) {
          return entry.key;
        }
      }
    }
    return null;
  }
}

/// 条目头像：品牌图标 + 同色低透明底座；认不出时用首字。
class PineBrandIcon extends StatelessWidget {
  const PineBrandIcon({
    super.key,
    required this.title,
    this.urls = const [],
    this.username,
    this.size = 52,
    this.iconSize = 28,
  });

  final String title;
  final List<String> urls;
  final String? username;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final brand = PineBrand.match(title, urls, username: username);
    final primary = Theme.of(context).colorScheme.primary;
    final baseColor = brand?.color ?? primary;
    final radius = size * 0.33;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: baseColor.withValues(alpha: brand == null ? 0.22 : 0.16),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Pine.glassLine),
      ),
      clipBehavior: Clip.antiAlias,
      child: Center(
        child: brand == null
            ? Text(
                title.trim().isEmpty
                    ? '#'
                    : title.trim().substring(0, 1),
                style: TextStyle(
                  fontSize: size * 0.42,
                  fontWeight: FontWeight.w800,
                  color: Pine.ink(context),
                ),
              )
            : Image.asset(
                brand.asset,
                width: iconSize,
                height: iconSize,
                filterQuality: FilterQuality.medium,
              ),
      ),
    );
  }
}
