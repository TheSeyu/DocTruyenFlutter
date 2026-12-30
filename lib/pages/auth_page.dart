import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/api.dart';
import '../core/icons.dart';
import '../core/platform.dart';
import '../core/theme.dart';
import '../services/services.dart';
import '../services/translation_service.dart';
import '../widgets/app_page.dart';
import '../widgets/common.dart';
import '../widgets/net_image.dart';

enum _Mode {
  login('Đăng nhập', 'Đăng nhập'),
  register('Đăng ký', 'Tạo tài khoản'),
  forgot('Quên mật khẩu', 'Gửi liên kết đặt lại'),
  reset('Đặt lại mật khẩu', 'Lưu mật khẩu mới');

  const _Mode(this.title, this.submit);
  final String title, submit;
}

/// Đăng nhập, đăng ký, quên mật khẩu và hồ sơ cá nhân.
class AuthPage extends StatefulWidget {
  const AuthPage(this.uri, {super.key});
  final Uri uri;
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _email = TextEditingController(), _password = TextEditingController();
  final _name = TextEditingController(), _avatar = TextEditingController();
  final _confirm = TextEditingController(), _current = TextEditingController();
  final _next = TextEditingController(), _birthday = TextEditingController();
  bool? _gender;
  late _Mode _mode;
  List<String> _providers = [];
  bool _recovery = false, _show = false, _loading = false, _isError = false;
  String _message = '';

  @override
  void initState() {
    super.initState();
    final path = widget.uri.path, query = widget.uri.queryParameters;
    _mode = path.contains('reset-password')
        ? _Mode.reset
        : path.contains('forgot-password')
        ? _Mode.forgot
        : path.contains('sign-up')
        ? _Mode.register
        : _Mode.login;
    if (query['oauth_error'] case final error?) {
      _isError = true;
      _message = error == 'email_exists'
          ? 'Email đã có tài khoản. Vui lòng đăng nhập bằng mật khẩu.'
          : 'Đăng nhập ngoài đã bị hủy.';
    }
    _fill();
    app.auth.addListener(_userChanged);
    _loadProviders();
  }

  @override
  void dispose() {
    app.auth.removeListener(_userChanged);
    for (final c in [
      _email,
      _password,
      _name,
      _avatar,
      _confirm,
      _current,
      _next,
      _birthday,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill() {
    final u = app.auth.user;
    _name.text = u?.fullName ?? '';
    _avatar.text = u?.avatarUrl ?? '';
    _birthday.text = u?.birthday ?? '';
    _gender = u?.gender;
  }

  void _userChanged() => setState(_fill);

  Future<void> _loadProviders() async {
    try {
      final r = await app.auth.oauthProviders();
      if (!mounted) return;
      setState(() {
        _providers = r.providers;
        _recovery = r.passwordReset;
      });
      final path = widget.uri.path;
      final ticket = widget.uri.queryParameters['ticket'];
      if ((!_recovery && path.endsWith('-password')) ||
          (_providers.isEmpty && path.endsWith('oauth'))) {
        context.go('/account');
      } else if (_providers.isNotEmpty && ticket != null) {
        await _run(() async {
          await app.auth.exchangeOAuth(ticket);
          if (mounted) context.go('/account');
          return '';
        });
      }
    } on ApiException {
      // Đăng nhập bằng mật khẩu vẫn dùng được.
    }
  }

  void _setMode(_Mode mode) => setState(() {
    _mode = mode;
    _password.clear();
    _confirm.clear();
    _message = '';
  });

  void _fail(String message) => setState(() {
    _isError = true;
    _message = message;
  });

  Future<void> _run(Future<String> Function() action) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _message = '';
    });
    try {
      final message = await action();
      if (mounted) {
        setState(() {
          _isError = false;
          _message = message;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        _fail(e.message ?? 'Không thể thực hiện. Kiểm tra kết nối và thử lại.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _submit() {
    final creating = _mode == _Mode.register || _mode == _Mode.reset;
    if (creating && _password.text != _confirm.text) {
      return _fail('Hai mật khẩu chưa trùng nhau');
    }
    _run(() async {
      String? message;
      switch (_mode) {
        case _Mode.login:
          await app.auth.login(_email.text.trim(), _password.text);
          message = 'Đăng nhập thành công';
        case _Mode.register:
          message = await app.auth.register(
            _email.text.trim(),
            _password.text,
            _name.text,
          );
        case _Mode.forgot:
          message = await app.auth.forgotPassword(_email.text.trim());
        case _Mode.reset:
          message = await app.auth.resetPassword(
            widget.uri.queryParameters['token'] ?? '',
            _password.text,
          );
      }
      if (mounted) {
        _password.clear();
        _confirm.clear();
        if (creating) _mode = _Mode.login;
      }
      return message ?? '';
    });
  }

  void _saveProfile() => _run(() async {
    await app.auth.updateProfile({
      'full_name': _name.text,
      'avatar_url': _avatar.text,
      'birthday': _birthday.text,
      'genre': _gender,
    });
    return 'Đã lưu hồ sơ';
  });

  void _changePassword() {
    if (_next.text != _confirm.text) {
      return _fail('Hai mật khẩu chưa trùng nhau');
    }
    _run(() async {
      await app.auth.changePassword(_current.text, _next.text);
      if (mounted) {
        for (final c in [_current, _next, _confirm]) {
          c.clear();
        }
      }
      return 'Đã đổi mật khẩu';
    });
  }

  Future<void> _pickBirthday() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_birthday.text) ?? DateTime(2000),
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (picked != null && mounted) {
      setState(
        () => _birthday.text = picked.toIso8601String().substring(0, 10),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = context.compact;
    final signedIn = app.auth.isLoggedIn;
    final profile = signedIn && _mode != _Mode.reset;
    final title = profile ? 'Tài khoản của tôi' : _mode.title;
    final body = AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_message.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: C.pink(.06),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Txt(
                context.tr(_message),
                size: 13,
                color: _isError ? C.danger : C.sakura,
              ),
            ),
          if (!compact)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Txt(
                context.tr(title),
                size: profile ? 23 : 20,
                align: profile ? TextAlign.center : TextAlign.start,
              ),
            ),
          ...profile ? _profile(context) : _guest(context),
        ],
      ),
    );
    return AppPage(
      account: true,
      maxWidth: compact ? 600 : (profile ? 460 : 450),
      padding: EdgeInsets.symmetric(vertical: compact ? 0 : 16),
      slivers: [
        if (compact)
          SliverToBoxAdapter(
            child: SizedBox(
              height: 50,
              child: Row(
                children: [
                  IconButton(
                    tooltip: context.tr('Quay lại'),
                    icon: const Icon(Icons.chevron_left, size: 32),
                    onPressed: () => context.go('/'),
                  ),
                  const SizedBox(width: 12),
                  Txt(context.tr(title), size: 20),
                ],
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (!compact)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: profile ? C.card : C.page,
                      borderRadius: BorderRadius.circular(profile ? 20 : 4),
                      border: profile ? Border.all(color: C.white(.06)) : null,
                      boxShadow: profile
                          ? null
                          : const [
                              BoxShadow(
                                color: Color(0x26000000),
                                blurRadius: 24,
                                spreadRadius: 12,
                              ),
                            ],
                    ),
                  ),
                ),
              if (!compact && !profile) ..._decoration(),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 32 : (profile ? 24 : 48),
                  vertical: 24,
                ),
                child: Material(type: MaterialType.transparency, child: body),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _decoration() => [
    Positioned(
      left: 0,
      right: 0,
      top: -95,
      child: IgnorePointer(
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Image.asset(
            'assets/images/girl.png',
            excludeFromSemantics: true,
          ),
        ),
      ),
    ),
    Positioned(
      right: 60,
      top: 0,
      child: IgnorePointer(
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 43, sigmaY: 43),
          child: const Opacity(
            opacity: .4,
            child: SizedBox.square(
              dimension: 104,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xff00ffd9), Color(0xff00d0ff)],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  ];

  Widget _field(
    String label,
    TextEditingController controller, {
    bool guest = false,
    bool secret = false,
    int? maxLength,
    TextInputType? type,
    List<String>? autofill,
    Widget? suffix,
    VoidCallback? onTap,
    VoidCallback? onSubmit,
  }) => Padding(
    padding: EdgeInsets.symmetric(vertical: guest ? 12 : 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Txt(context.tr(label), size: 13, color: guest ? C.g300 : null),
        ),
        const SizedBox(height: 4),
        Semantics(
          label: context.tr(label),
          child: TextField(
            controller: controller,
            obscureText: secret,
            keyboardType: type,
            autofillHints: autofill,
            maxLength: maxLength,
            readOnly: onTap != null,
            onTap: onTap,
            onSubmitted: onSubmit == null ? null : (_) => onSubmit(),
            textInputAction: onSubmit == null
                ? TextInputAction.next
                : TextInputAction.done,
            decoration: guest
                ? InputDecoration(
                    isDense: true,
                    counterText: '',
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                    suffixIcon: suffix,
                    enabledBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: C.white(.44)),
                    ),
                    focusedBorder: const UnderlineInputBorder(
                      borderSide: BorderSide(color: C.sakura),
                    ),
                  )
                : inputBox(suffix: suffix),
          ),
        ),
      ],
    ),
  );

  List<Widget> _guest(BuildContext context) => [
    if (_mode == _Mode.register)
      _field('Tên hiển thị', _name, guest: true, maxLength: 100),
    if (_mode != _Mode.reset)
      _field(
        'Email',
        _email,
        guest: true,
        type: TextInputType.emailAddress,
        autofill: const [AutofillHints.email],
        onSubmit: _mode == _Mode.forgot ? _submit : null,
      ),
    if (_mode != _Mode.forgot)
      _field(
        'Mật khẩu',
        _password,
        guest: true,
        secret: !_show,
        maxLength: 128,
        autofill: [
          _mode == _Mode.login
              ? AutofillHints.password
              : AutofillHints.newPassword,
        ],
        onSubmit: _mode == _Mode.login ? _submit : null,
        suffix: IconButton(
          tooltip: context.tr(_show ? 'Ẩn mật khẩu' : 'Hiện mật khẩu'),
          icon: LineIcon(
            _show ? I.eye : I.eyeOff,
            size: 22,
            stroke: 1.5,
            color: C.g300,
          ),
          onPressed: () => setState(() => _show = !_show),
        ),
      ),
    if (_mode == _Mode.register || _mode == _Mode.reset)
      _field(
        'Nhập lại mật khẩu',
        _confirm,
        guest: true,
        secret: true,
        autofill: const [AutofillHints.newPassword],
        onSubmit: _submit,
      ),
    const SizedBox(height: 16),
    PillButton(
      context.tr(_loading ? 'Đang xử lý…' : _mode.submit),
      expand: true,
      onPressed: _loading ? null : _submit,
    ),
    // Luồng OAuth của Flask trả về địa chỉ web nên chỉ bật trên bản web.
    if (kIsWeb && _mode == _Mode.login && _providers.isNotEmpty)
      Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            for (final p in _providers)
              OutlinedButton(
                onPressed: () => openSameTab('/api/auth/oauth/$p/start'),
                child: Text(p == 'google' ? 'Google' : 'X / Twitter'),
              ),
          ],
        ),
      ),
    Container(
      margin: const EdgeInsets.only(top: 24),
      padding: const EdgeInsets.only(top: 16),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: C.white(.1))),
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        children: [
          if (_mode != _Mode.login)
            _link('Đăng nhập', () => _setMode(_Mode.login)),
          if (_mode == _Mode.login)
            _link('Tạo tài khoản', () => _setMode(_Mode.register)),
          if (_mode == _Mode.login && _recovery)
            _link('Quên mật khẩu?', () => _setMode(_Mode.forgot)),
          _link('Cài đặt', () => context.go('/settings')),
        ],
      ),
    ),
  ];

  Widget _link(String label, VoidCallback onTap) => LinkButton(
    context.tr(label),
    size: 12,
    color: C.sakura,
    onPressed: onTap,
  );

  List<Widget> _profile(BuildContext context) {
    final user = app.auth.user!;
    Widget row(String label, String to) => InkWell(
      onTap: () => context.go(to),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: C.white(.06))),
        ),
        child: Txt(context.tr(label)),
      ),
    );
    return [
      Center(
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: C.sakura, width: 2),
          ),
          child: ClipOval(
            child: NetImage(
              user.avatarUrl.isEmpty
                  ? '/assets/avatar_login.webp'
                  : user.avatarUrl,
              width: 68,
              height: 68,
              label: context.tr('Ảnh đại diện'),
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      Txt(user.email, color: C.sakura, align: TextAlign.center),
      const SizedBox(height: 8),
      _field('Tên hiển thị', _name, maxLength: 100),
      _field(
        'Ảnh đại diện (URL)',
        _avatar,
        maxLength: 2048,
        type: TextInputType.url,
      ),
      _field(
        'Ngày sinh',
        _birthday,
        onTap: _pickBirthday,
        suffix: _birthday.text.isEmpty
            ? const Icon(Icons.calendar_today, size: 18)
            : IconButton(
                tooltip: context.tr('Xóa'),
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => setState(_birthday.clear),
              ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            Txt(context.tr('Giới tính'), size: 13),
            AppSelect<String>(
              value: '$_gender',
              label: context.tr('Giới tính'),
              color: C.page,
              border: true,
              expanded: true,
              items: {
                'null': context.tr('Chưa chọn'),
                'true': context.tr('Nam'),
                'false': context.tr('Nữ'),
              },
              onChanged: (v) =>
                  setState(() => _gender = v == 'null' ? null : v == 'true'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      PillButton(
        context.tr('Lưu hồ sơ'),
        expand: true,
        onPressed: _loading ? null : _saveProfile,
      ),
      const SizedBox(height: 16),
      ExpansionTile(
        title: Txt(context.tr('Đổi mật khẩu')),
        shape: const Border(),
        tilePadding: EdgeInsets.zero,
        iconColor: Colors.white,
        children: [
          _field(
            'Mật khẩu hiện tại',
            _current,
            secret: true,
            autofill: const [AutofillHints.password],
          ),
          _field(
            'Mật khẩu mới',
            _next,
            secret: true,
            maxLength: 128,
            autofill: const [AutofillHints.newPassword],
          ),
          _field(
            'Nhập lại mật khẩu',
            _confirm,
            secret: true,
            onSubmit: _changePassword,
          ),
          PillButton(
            context.tr('Đổi mật khẩu'),
            expand: true,
            onPressed: _loading ? null : _changePassword,
          ),
        ],
      ),
      if (user.isStaff) row('Quản trị nội dung ›', '/admin'),
      row('Thư viện ›', '/follow'),
      row('Cài đặt ›', '/settings'),
      row('Đọc offline ›', '/offline'),
      const SizedBox(height: 16),
      Align(
        alignment: Alignment.centerLeft,
        child: LinkButton(
          context.tr('Đăng xuất'),
          size: 14,
          color: C.danger,
          padding: EdgeInsets.zero,
          onPressed: () {
            app.auth.logout();
            _setMode(_Mode.login);
            setState(() {
              _isError = false;
              _message = 'Đã đăng xuất';
            });
          },
        ),
      ),
    ];
  }
}
