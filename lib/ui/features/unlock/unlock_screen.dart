import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/pine_appearance.dart';
import '../../core/pine_background.dart';
import '../../core/pine_theme.dart';

typedef UnlockVaultCallback = Future<void> Function(String masterPassword);

class UnlockScreen extends StatefulWidget {
  const UnlockScreen({
    super.key,
    required this.busy,
    required this.onUnlock,
    required this.deviceUnlockEnabled,
    required this.onDeviceUnlock,
    this.automaticDeviceUnlock = true,
    this.errorMessage,
  });

  final bool busy;
  final String? errorMessage;
  final UnlockVaultCallback onUnlock;
  final bool deviceUnlockEnabled;
  final Future<void> Function() onDeviceUnlock;
  final bool automaticDeviceUnlock;

  @override
  State<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends State<UnlockScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _autoUnlockRequested = false;

  @override
  void initState() {
    super.initState();
    _requestAutomaticDeviceUnlock();
  }

  @override
  void didUpdateWidget(UnlockScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((!oldWidget.deviceUnlockEnabled && widget.deviceUnlockEnabled) ||
        (!oldWidget.automaticDeviceUnlock && widget.automaticDeviceUnlock)) {
      _requestAutomaticDeviceUnlock();
    }
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appearance = context.pineAppearance;
    final background = appearance.resolve(PinePageSlot.unlock);
    final hasError =
        widget.errorMessage != null && widget.errorMessage!.trim().isNotEmpty;
    return PinePage(
      assetPath: background.assetPath,
      file: background.filePath == null ? null : File(background.filePath!),
      veil: appearance.veil,
      imageBlur: appearance.imageBlur,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Pine.s24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [
                          BoxShadow(
                            color: theme.colorScheme.primary.withValues(
                              alpha: 0.28,
                            ),
                            blurRadius: 30,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.asset(
                        'assets/ui/icon/app_icon.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(height: Pine.s18),
                  Text(
                    '松匣',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 3,
                      color: Pine.ink(context),
                      shadows: pineTextShadow,
                    ),
                  ),
                  const SizedBox(height: Pine.s8),
                  Text(
                    '输入主密码解锁密码库',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w600,
                      color: Pine.muted(context),
                    ),
                  ),
                  const SizedBox(height: Pine.s32),
                  TextFormField(
                    key: const Key('unlock-password'),
                    controller: _passwordController,
                    autofocus: true,
                    obscureText: _obscurePassword,
                    enableSuggestions: false,
                    autocorrect: false,
                    onFieldSubmitted: (_) => _submit(),
                    style: const TextStyle(fontSize: 17, letterSpacing: 1.4),
                    decoration: InputDecoration(
                      hintText: '输入主密码',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        tooltip: _obscurePassword ? '显示密码' : '隐藏密码',
                        onPressed: () =>
                            setState(() => _obscurePassword = !_obscurePassword),
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    validator: (value) =>
                        (value ?? '').isEmpty ? '请输入主密码' : null,
                  ),
                  if (hasError) ...[
                    const SizedBox(height: Pine.s12),
                    Row(
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: 16,
                          color: theme.colorScheme.error,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            widget.errorMessage!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: Pine.s20),
                  FilledButton.icon(
                    key: const Key('unlock-vault'),
                    onPressed: widget.busy ? null : _submit,
                    icon: widget.busy
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.lock_open_rounded),
                    label: Text(widget.busy ? '正在解锁…' : '解锁'),
                  ),
                  if (widget.deviceUnlockEnabled) ...[
                    const SizedBox(height: Pine.s12),
                    FilledButton.tonalIcon(
                      key: const Key('device-unlock-vault'),
                      onPressed: widget.busy ? null : widget.onDeviceUnlock,
                      icon: const Icon(Icons.face_retouching_natural, size: 22),
                      label: const Text('指纹 / 人脸 / 锁屏密码'),
                    ),
                  ] else ...[
                    const SizedBox(height: Pine.s12),
                    Text(
                      '想不用输密码？进库后在右上角菜单开启「指纹 / 人脸解锁」',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Pine.muted(context),
                        height: 1.4,
                      ),
                    ),
                  ],
                  const SizedBox(height: Pine.s24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 14,
                        color: Pine.muted(context),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '本地加密 · 主密码不上传',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: Pine.muted(context),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (widget.busy || !(_formKey.currentState?.validate() ?? false)) return;
    await widget.onUnlock(_passwordController.text);
  }

  void _requestAutomaticDeviceUnlock() {
    if (_autoUnlockRequested ||
        !widget.deviceUnlockEnabled ||
        !widget.automaticDeviceUnlock) {
      return;
    }
    _autoUnlockRequested = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !widget.busy) widget.onDeviceUnlock();
    });
  }
}
