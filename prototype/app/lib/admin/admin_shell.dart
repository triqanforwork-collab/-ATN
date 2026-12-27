import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/api_client.dart';
import '../features/authentication/animations/mascot_animation.dart';
import '../features/authentication/widgets/auth_scaffold.dart';
import 'admin_api.dart';
import 'admin_ai_pages.dart';
import 'admin_content_pages.dart';
import 'admin_overview_page.dart';
import 'admin_people_pages.dart';
import 'admin_widgets.dart';

/// ADM-01 Đăng nhập quản trị: dùng lại khung linh vật ló đầu của cụm xác thực
/// (bảng tham khảo WS "Welcome back!"). Máy chủ kiểm tra vai trò admin ở mọi
/// API quản trị (NFR-07), không chỉ ở màn này.
class AdminLoginScreen extends StatefulWidget {
  final AdminApi api;
  const AdminLoginScreen({super.key, required this.api});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();
  bool _obscure = true;
  bool _busy = false;
  late String? _message = widget.api.expired
      ? 'Phiên quản trị đã hết hạn, bạn đăng nhập lại nhé.'
      : null;

  @override
  void initState() {
    super.initState();
    _passwordFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await widget.api.login(_email.text.trim(), _password.text);
    } on ApiException catch (e) {
      if (mounted) setState(() => _message = e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final expression = _passwordFocus.hasFocus
        ? (_obscure ? MascotExpression.password : MascotExpression.peeking)
        : MascotExpression.greeting;
    return AuthScaffold(
      expression: expression,
      lookProgress: 0,
      typingEnergy: 0,
      onMascotTap: () {},
      card: AuthCard(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Quản trị WeeSay', style: t.headlineMedium),
              const SizedBox(height: 4),
              Text('Chỉ dành cho tài khoản quản trị viên', style: t.bodyMedium),
              const SizedBox(height: 22),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                onFieldSubmitted: (_) => _submit(),
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.mail_outline),
                ),
                validator: (v) =>
                    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v ?? '')
                    ? null
                    : 'Email chưa đúng định dạng',
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _password,
                focusNode: _passwordFocus,
                obscureText: _obscure,
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Mật khẩu',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),
                validator: (v) => (v ?? '').isEmpty ? 'Nhập mật khẩu' : null,
              ),
              if (_message != null) ...[
                const SizedBox(height: 14),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _message!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.errorRed),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(_busy ? 'Đang đăng nhập…' : 'Đăng nhập'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Destination {
  final String label;
  final IconData icon;
  final Widget Function(AdminApi) page;
  const _Destination(this.label, this.icon, this.page);
}

/// Chỉ gồm các trang đã chạy với máy chủ. Trang cấu hình mô hình (ADM-07) thêm
/// vào khi làm PB-46.
final _destinations = [
  _Destination(
    'Tổng quan',
    Icons.dashboard_outlined,
    (api) => OverviewPage(api: api),
  ),
  _Destination(
    'Tình huống',
    Icons.forum_outlined,
    (api) => ScenariosPage(api: api),
  ),
  _Destination(
    'Người dùng',
    Icons.group_outlined,
    (api) => UsersPage(api: api),
  ),
  _Destination(
    'Phiên luyện',
    Icons.record_voice_over_outlined,
    (api) => SessionsPage(api: api),
  ),
  _Destination(
    'Theo dõi AI',
    Icons.insights_outlined,
    (api) => AiMonitorPage(api: api),
  ),
  _Destination(
    'Prompt',
    Icons.description_outlined,
    (api) => PromptsPage(api: api),
  ),
];

/// Khung web quản trị: thanh menu trái (thu thành cột biểu tượng khi cửa sổ
/// hẹp hơn 1100px) và vùng nội dung nền mint nhạt.
class AdminShell extends StatefulWidget {
  final AdminApi api;
  const AdminShell({super.key, required this.api});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;

  Future<void> _openPage(int i) async {
    if (widget.api.unsaved && i != _index && !await confirmDiscard(context)) {
      return;
    }
    if (mounted) setState(() => _index = i);
  }

  Future<void> _logout() async {
    final ok = await confirmAction(
      context,
      title: 'Đăng xuất?',
      message: 'Bạn sẽ quay lại màn đăng nhập quản trị.',
      confirmLabel: 'Đăng xuất',
    );
    if (ok) await widget.api.logout();
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1100;
    return Scaffold(
      backgroundColor: adminCanvas,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Sidebar(
            wide: wide,
            index: _index,
            onSelect: _openPage,
            onLogout: _logout,
            name: widget.api.name,
            email: widget.api.email,
          ),
          Expanded(
            child: KeyedSubtree(
              key: ValueKey(_index),
              child: _destinations[_index].page(widget.api),
            ),
          ),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  final bool wide;
  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogout;
  final String name;
  final String email;

  const _Sidebar({
    required this.wide,
    required this.index,
    required this.onSelect,
    required this.onLogout,
    required this.name,
    required this.email,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      width: wide ? 256 : 84,
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 20, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: wide
                ? MainAxisAlignment.start
                : MainAxisAlignment.center,
            children: [
              Image.asset(
                'assets/logo/weesay_mark_512.png',
                width: 40,
                height: 40,
                semanticLabel: 'Logo WeeSay',
              ),
              if (wide) ...[
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('WeeSay', style: t.titleLarge),
                    Text('Quản trị', style: t.labelMedium),
                  ],
                ),
              ],
            ],
          ),
          const SizedBox(height: 28),
          for (var i = 0; i < _destinations.length; i++)
            _NavItem(
              wide: wide,
              selected: i == index,
              icon: _destinations[i].icon,
              label: _destinations[i].label,
              onTap: () => onSelect(i),
            ),
          const Spacer(),
          const Divider(color: AppColors.border),
          const SizedBox(height: 8),
          if (wide)
            Row(
              children: [
                const CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.lightMint,
                  child: Icon(
                    Icons.admin_panel_settings_outlined,
                    color: AppColors.primaryGreen,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: t.titleMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        email,
                        style: t.bodySmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Đăng xuất',
                  onPressed: onLogout,
                  icon: const Icon(Icons.logout),
                ),
              ],
            )
          else
            IconButton(
              tooltip: 'Đăng xuất',
              onPressed: onLogout,
              icon: const Icon(Icons.logout),
            ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final bool wide;
  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _NavItem({
    required this.wide,
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.primaryGreen : AppColors.textMuted;
    final item = Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected ? AppColors.lightMint : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: SizedBox(
            height: 48,
            child: Row(
              mainAxisAlignment: wide
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.center,
              children: [
                if (wide) const SizedBox(width: 14),
                Icon(icon, color: fg, size: 22),
                if (wide) ...[
                  const SizedBox(width: 12),
                  Text(
                    label,
                    style: TextStyle(
                      color: selected
                          ? AppColors.darkGreen
                          : AppColors.textMuted,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    return Semantics(
      selected: selected,
      button: true,
      label: wide ? null : label,
      child: wide ? item : Tooltip(message: label, child: item),
    );
  }
}
