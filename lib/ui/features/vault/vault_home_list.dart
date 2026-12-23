part of 'vault_home_screen.dart';

class _VaultList extends StatefulWidget {
  const _VaultList({
    super.key,
    required this.viewModel,
    this.onItemTap,
    this.selectedItemId,
  });

  final VaultViewModel viewModel;
  final ValueChanged<VaultItem>? onItemTap;
  final String? selectedItemId;

  @override
  State<_VaultList> createState() => _VaultListState();
}

class _VaultListState extends State<_VaultList> {
  /// 搜索框是否展开（收起来时点放大镜或下拉才展开）
  bool _searchOpen = false;

  void openSearch() {
    if (_searchOpen) return;
    setState(() => _searchOpen = true);
  }

  void _closeSearch() {
    if (!_searchOpen) return;
    _searchController.clear();
    setState(() => _searchOpen = false);
  }

  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    final items = viewModel.items;
    final appearance = context.pineAppearance;
    // 搜索框：默认收起来，点右上角放大镜或往下拉才出现
    final showSearch =
        appearance.searchMode == PineSearchMode.inline || _searchOpen;
    return Column(
      children: [
        if (showSearch)
          _SearchBar(
            controller: _searchController,
            viewModel: viewModel,
            onClose: appearance.searchMode == PineSearchMode.inline
                ? null
                : _closeSearch,
          ),
        if (appearance.showGroups) _GroupChips(viewModel: viewModel),
        if (viewModel.selectionMode) _SelectionBar(viewModel: viewModel),
        Expanded(
          child: items.isEmpty
              ? _EmptyVault(
                  hasQuery: viewModel.query.isNotEmpty,
                  onCreate: viewModel.busy
                      ? null
                      : () => _openEditor(context, viewModel),
                )
              : NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    // 列表已经在最顶还继续往下拉，就把搜索栏拉出来
                    if (!showSearch &&
                        notification.metrics.pixels <= -48 &&
                        notification is ScrollUpdateNotification) {
                      openSearch();
                    }
                    return false;
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(
                      Pine.s16,
                      Pine.s6,
                      Pine.s16,
                      110,
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final row = _VaultRow(
                        item: item,
                        viewModel: viewModel,
                        selected: item.id == widget.selectedItemId,
                        onTap: viewModel.selectionMode
                            ? () => viewModel.toggleItemSelection(item.id)
                            : widget.onItemTap == null
                            ? () => _openViewer(context, viewModel, item)
                            : () => widget.onItemTap!(item),
                        onLongPress: viewModel.selectionMode
                            ? null
                            : () => _showItemActions(context, item),
                      );
                      if (viewModel.selectionMode) return row;
                      // 左滑删除
                      return Dismissible(
                        key: ValueKey(item.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          padding: const EdgeInsets.only(right: 26),
                          alignment: Alignment.centerRight,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE04C63),
                            borderRadius: BorderRadius.circular(Pine.rCard),
                          ),
                          child: const Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.delete_outline, color: Colors.white, size: 26),
                              SizedBox(height: 2),
                              Text(
                                '删除',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        confirmDismiss: (_) => _confirmDelete(context, item),
                        onDismissed: (_) => viewModel.deleteItem(item),
                        child: row,
                      );
                    },
                  ),
                ),
        ),
        if (viewModel.selectionMode && viewModel.selectedItemIds.isNotEmpty)
          _BatchActionBar(viewModel: viewModel),
      ],
    );
  }
}

/// 左滑删除前的确认
Future<bool> _confirmDelete(BuildContext context, VaultItem item) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('删除这条密码？'),
      content: Text('「${item.title}」删除后无法恢复。'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFE04C63),
          ),
          child: const Text('删除'),
        ),
      ],
    ),
  );
  return ok ?? false;
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.viewModel,
    this.onClose,
  });

  final TextEditingController controller;
  final VaultViewModel viewModel;

  /// 收起来的模式下，右侧给一个关闭按钮把搜索框收回
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Pine.s16, Pine.s6, Pine.s16, Pine.s8),
      child: Container(
        height: 58,
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? Pine.glassStrong
              : Pine.lightGlassStrong,
          borderRadius: BorderRadius.circular(29),
          border: Border.all(
            color: Theme.of(context).brightness == Brightness.dark
                ? Pine.glassLine
                : Pine.lightGlassLine,
          ),
        ),
        padding: const EdgeInsets.only(left: Pine.s16, right: Pine.s8),
        child: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) {
            return Row(
              children: [
                Icon(
                  Icons.search_rounded,
                  color: Pine.muted(context),
                  size: 22,
                ),
                const SizedBox(width: Pine.s10),
                Expanded(
                  child: TextField(
                    key: const Key('vault-search'),
                    controller: controller,
                    onChanged: viewModel.setQuery,
                    textInputAction: TextInputAction.search,
                    cursorColor: Theme.of(context).colorScheme.primary,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: Pine.ink(context),
                    ),
                    decoration: const InputDecoration(
                      hintText: '搜索名称、用户名或网站',
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
                if (value.text.isNotEmpty)
                  IconButton(
                    tooltip: '清空搜索',
                    onPressed: () {
                      controller.clear();
                      viewModel.setQuery('');
                    },
                    icon: const Icon(Icons.close_rounded, size: 20),
                    color: Pine.muted(context),
                  ),
                if (onClose != null)
                  IconButton(
                    tooltip: '收起搜索',
                    onPressed: onClose,
                    icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 24),
                    color: Pine.muted(context),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _GroupChips extends StatelessWidget {
  const _GroupChips({required this.viewModel});

  final VaultViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final chips = <Widget>[
      _chip(context, '全部', 'all', viewModel.items.length),
      _chip(
        context,
        '动态码',
        VaultViewModel.totpGroupId,
        viewModel.items.where((item) => item.totp != null).length,
      ),
      for (final group in viewModel.groups)
        _chip(
          context,
          group.name,
          group.id,
          viewModel.items.where((item) => item.groupId == group.id).length,
        ),
      ActionChip(
        avatar: Icon(Icons.add, size: 16, color: Pine.muted(context)),
        label: const Text('新建分组'),
        onPressed: viewModel.busy
            ? null
            : () => _createGroup(context, viewModel),
      ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(Pine.s16, Pine.s4, Pine.s16, Pine.s10),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: Pine.s8,
        runSpacing: Pine.s8,
        children: chips,
      ),
    );
  }

  Widget _chip(BuildContext context, String label, String groupId, int count) {
    final selected = viewModel.selectedGroupId == groupId;
    final primary = Theme.of(context).colorScheme.primary;
    return ChoiceChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
              color: selected
                  ? Theme.of(context).colorScheme.onPrimary.withValues(alpha: 0.22)
                  : primary.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: selected
                    ? Theme.of(context).colorScheme.onPrimary
                    : primary,
              ),
            ),
          ),
        ],
      ),
      selected: selected,
      onSelected: (_) => viewModel.setSelectedGroup(groupId),
    );
  }
}

class _SelectionBar extends StatelessWidget {
  const _SelectionBar({required this.viewModel});

  final VaultViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Pine.s16, 0, Pine.s8, Pine.s4),
      child: Row(
        children: [
          Text(
            '已选择 ${viewModel.selectedItemIds.length} 项',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const Spacer(),
          TextButton(
            onPressed: viewModel.items.isEmpty ? null : viewModel.selectAllItems,
            child: const Text('全选'),
          ),
          TextButton(
            onPressed: viewModel.clearItemSelection,
            child: const Text('清除'),
          ),
          IconButton(
            tooltip: '退出多选',
            onPressed: viewModel.exitSelectionMode,
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }
}

class _VaultRow extends StatelessWidget {
  const _VaultRow({
    required this.item,
    required this.viewModel,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  final VaultItem item;
  final VaultViewModel viewModel;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  Future<void> _copyPassword(BuildContext context) async {
    final password = item.password;
    if (password.isEmpty) {
      showAppMessage(context, '这条还没填密码');
      return;
    }
    await Clipboard.setData(ClipboardData(text: password));
    if (context.mounted) {
      showAppMessage(context, '密码已复制');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final title = item.title.isEmpty ? '未命名' : item.title;
    final account = item.username.isEmpty ? '未设置账号' : item.username;
    final passwordText = viewModel.showPasswords
        ? (item.password.isEmpty ? '未设置密码' : item.password)
        : '••••••••';

    return PineGlassCard(
      margin: const EdgeInsets.only(bottom: Pine.s12),
      highlighted: selected,
      onTap: onTap,
      onLongPress: onLongPress,
      padding: const EdgeInsets.fromLTRB(Pine.s14, Pine.s14, Pine.s12, Pine.s14),
      child: Row(
        children: [
          if (viewModel.selectionMode)
            Padding(
              padding: const EdgeInsets.only(right: Pine.s6),
              child: Checkbox(
                value: viewModel.selectedItemIds.contains(item.id),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onChanged: (_) => viewModel.toggleItemSelection(item.id),
              ),
            )
          else
            PineBrandIcon(
              title: item.title,
              urls: item.urls,
              username: item.username,
              size: 52,
              iconSize: 28,
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Pine.s8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Pine.ink(context),
                            shadows: pineTextShadow,
                          ),
                        ),
                      ),
                      if (item.favorite)
                        const Padding(
                          padding: EdgeInsets.only(left: 4),
                          child: Icon(
                            Icons.star_rounded,
                            size: 16,
                            color: Color(0xFFF6C453),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '账号 $account',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: Pine.muted(context),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '密码 $passwordText',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: viewModel.showPasswords ? 0.6 : 2.2,
                      color: primary,
                    ),
                  ),
                  if (viewModel.shouldShowTotp && item.totp != null) ...[
                    const SizedBox(height: Pine.s6),
                    _HomeTotpLine(config: item.totp!),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: Pine.s8),
          Material(
            color: selected
                ? primary
                : (Theme.of(context).brightness == Brightness.dark
                      ? Pine.glassStrong
                      : Pine.lightGlassStrong),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => _copyPassword(context),
              child: SizedBox(
                width: 38,
                height: 38,
                child: Icon(
                  Icons.copy_rounded,
                  size: 18,
                  color: selected ? theme.colorScheme.onPrimary : Pine.ink(context),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeTotpLine extends StatefulWidget {
  const _HomeTotpLine({required this.config});

  final TotpConfig config;

  @override
  State<_HomeTotpLine> createState() => _HomeTotpLineState();
}

class _HomeTotpLineState extends State<_HomeTotpLine> {
  static const _totpService = TotpService();
  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final code = _totpService.generate(widget.config, time: _now);
    final remaining = _totpService.remainingSeconds(widget.config, time: _now);
    final split = code.length ~/ 2;
    final displayCode = '${code.substring(0, split)} ${code.substring(split)}';
    final expiring = remaining <= 5;
    return GestureDetector(
      onTap: () async {
        await Clipboard.setData(ClipboardData(text: code));
        if (context.mounted) showAppMessage(context, '动态验证码已复制');
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            displayCode,
            style: theme.textTheme.titleSmall?.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.6,
              color: expiring ? theme.colorScheme.error : theme.colorScheme.primary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: Pine.s8),
          SizedBox(
            width: 44,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: remaining / widget.config.period,
                minHeight: 3,
                backgroundColor: Pine.hairline(context),
                color: expiring ? theme.colorScheme.error : theme.colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$remaining秒',
            style: theme.textTheme.labelSmall?.copyWith(
              color: Pine.muted(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyVault extends StatelessWidget {
  const _EmptyVault({required this.hasQuery, this.onCreate});

  final bool hasQuery;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    if (hasQuery) {
      return const PineEmpty(
        icon: Icons.search_off_rounded,
        title: '没有匹配的条目',
        hint: '换个关键词，或清空搜索查看全部',
      );
    }
    return PineEmpty(
      icon: Icons.key_rounded,
      title: '密码库还是空的',
      hint: '新建第一条密码，或从 KDBX 导入现有密码库',
      action: onCreate == null
          ? null
          : FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add),
              label: const Text('新建密码'),
            ),
    );
  }
}

class _BatchActionBar extends StatelessWidget {
  const _BatchActionBar({required this.viewModel});

  final VaultViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(Pine.s12, Pine.s8, Pine.s12, Pine.s10),
        decoration: BoxDecoration(
          color: Pine.surface(context),
          border: Border(top: BorderSide(color: Pine.hairline(context))),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            IconButton(
              tooltip: '收藏/取消收藏',
              onPressed: viewModel.busy ? null : () => _toggleFavorite(context),
              icon: const Icon(Icons.star_outline),
            ),
            IconButton(
              tooltip: '移动分组',
              onPressed: viewModel.busy ? null : () => _moveGroup(context),
              icon: const Icon(Icons.drive_file_move_outlined),
            ),
            IconButton(
              tooltip: '复制全部',
              onPressed: () => _copyAll(context),
              icon: const Icon(Icons.copy_all_outlined),
            ),
            IconButton(
              tooltip: '删除',
              onPressed: viewModel.busy ? null : () => _delete(context),
              icon: Icon(Icons.delete_outline, color: theme.colorScheme.error),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleFavorite(BuildContext context) async {
    final allFavorite = viewModel.selectedItems.every((item) => item.favorite);
    final ok = await viewModel.batchSetFavorite(!allFavorite);
    if (context.mounted && ok) {
      _showMessage(context, allFavorite ? '已取消收藏' : '已收藏');
    }
  }

  Future<void> _moveGroup(BuildContext context) async {
    final groupId = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 12),
          children: [
            const ListTile(title: Text('移动到分组')),
            for (final group in viewModel.groups)
              ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: Text(group.name),
                onTap: () => Navigator.pop(context, group.id),
              ),
          ],
        ),
      ),
    );
    if (groupId == null || !context.mounted) return;
    final ok = await viewModel.batchMoveToGroup(groupId);
    if (context.mounted && ok) _showMessage(context, '已移动到分组');
  }

  Future<void> _copyAll(BuildContext context) async {
    final selectedItems = viewModel.selectedItems;
    final selectedCount = selectedItems.length;
    final text = selectedItems
        .map(
          (item) => [
            '名称：${item.title}',
            '账号：${item.username}',
            '密码：${item.password}',
            '网站：${item.urls.isEmpty ? '' : item.urls.first}',
            '备注：${item.notes}',
            if (item.tags.isNotEmpty) '标签：${item.tags.join(', ')}',
          ].join('\n'),
        )
        .join('\n\n');
    await Clipboard.setData(ClipboardData(text: text));
    viewModel.exitSelectionMode();
    if (context.mounted) {
      _showMessage(context, '已复制 $selectedCount 条记录');
    }
  }

  Future<void> _delete(BuildContext context) async {
    final count = viewModel.selectedItemIds.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('删除 $count 条记录？'),
        content: const Text('删除后会自动同步到其他设备。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final ok = await viewModel.batchDelete();
    if (context.mounted && ok) _showMessage(context, '已删除 $count 条记录');
  }
}
