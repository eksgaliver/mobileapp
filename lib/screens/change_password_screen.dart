import 'package:material_ui/material_ui.dart';

import '../core/account_service.dart';
import '../core/theme.dart';
import '../widgets/charts.dart';
import '../widgets/chrome.dart';
import 'app_shell.dart';

/// Ganti sandi, disusun mengikuti kartu "Ubah sandi" di dashboard Next.js:
/// sandi saat ini, sandi baru dengan empat aturan kekuatan, lalu konfirmasi.
///
/// [forced] dipakai akun onboarding yang masih memakai sandi sementara HRD;
/// layar tidak bisa ditutup dan langsung membuka workspace setelah berhasil.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key, this.forced = false, this.identity});

  final bool forced;
  final String? identity;

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final TextEditingController _current = TextEditingController();
  final TextEditingController _next = TextEditingController();
  final TextEditingController _confirm = TextEditingController();

  bool _obscureCurrent = true;
  bool _obscureNext = true;
  bool _obscureConfirm = true;
  bool _busy = false;
  bool _done = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  int get _score => scorePassword(_next.text);

  bool get _mismatch => _confirm.text.isNotEmpty && _confirm.text != _next.text;

  bool get _canSubmit =>
      !_busy &&
      !_done &&
      _current.text.isNotEmpty &&
      _next.text.length >= 8 &&
      _next.text == _confirm.text;

  Future<void> _submit() async {
    if (!_canSubmit) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AccountService.instance.changePassword(
        currentPassword: _current.text,
        newPassword: _next.text,
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _done = true;
        _current.clear();
        _next.clear();
        _confirm.clear();
      });

      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (!mounted) return;
      if (widget.forced) {
        // Sesi perangkat sudah bersih; guard onboarding dilepas di server.
        await Navigator.of(context).pushAndRemoveUntil<void>(
          PageRouteBuilder<void>(
            transitionDuration: const Duration(milliseconds: 480),
            pageBuilder: (_, _, _) => const AppShell(),
            transitionsBuilder:
                (_, Animation<double> animation, _, Widget child) {
                  return FadeTransition(opacity: animation, child: child);
                },
          ),
          (_) => false,
        );
      } else {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = passwordErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !widget.forced,
      child: Scaffold(
        backgroundColor: StarsPalette.voidBlack,
        body: StarsBackground(
          child: SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: <Widget>[
                if (!widget.forced)
                  Row(
                    children: <Widget>[
                      GhostIconButton(
                        icon: Icons.arrow_back_rounded,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text('KEAMANAN', style: StarsText.overline),
                            SizedBox(height: 6),
                            Text('Ganti sandi', style: StarsText.display),
                          ],
                        ),
                      ),
                    ],
                  )
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const _Chip(
                        icon: Icons.school_rounded,
                        label: 'ONBOARDING',
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Ganti sandi',
                        style: StarsText.display.copyWith(fontSize: 28),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Buat sandi pribadi sebelum membuka workspace.',
                        style: StarsText.body.copyWith(fontSize: 12.5),
                      ),
                    ],
                  ),
                const SizedBox(height: 18),
                if (widget.forced) ...<Widget>[
                  StarsCard(
                    radius: 18,
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: StarsPalette.primary.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(
                            Icons.key_rounded,
                            size: 18,
                            color: StarsPalette.primary,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Ganti sandi dulu, ya',
                                style: StarsText.title.copyWith(fontSize: 13),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Kamu masih memakai sandi sementara dari HRD. '
                                'Pilih sandi pribadi di sini; menu lain bisa '
                                'dipakai setelah itu.',
                                style: StarsText.body.copyWith(
                                  fontSize: 11.5,
                                  height: 1.55,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                _PasswordField(
                  label: 'SANDI SAAT INI',
                  hint: 'Masukkan sandi yang dipakai login',
                  icon: Icons.lock_rounded,
                  controller: _current,
                  obscure: _obscureCurrent,
                  onToggleObscure: () =>
                      setState(() => _obscureCurrent = !_obscureCurrent),
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 14),
                _PasswordField(
                  label: 'SANDI BARU',
                  hint: 'Minimal 8 karakter',
                  icon: Icons.lock_reset_rounded,
                  controller: _next,
                  obscure: _obscureNext,
                  onToggleObscure: () =>
                      setState(() => _obscureNext = !_obscureNext),
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 10),
                StarsCard(
                  radius: 14,
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              'Kekuatan sandi',
                              style: StarsText.label.copyWith(fontSize: 10.5),
                            ),
                          ),
                          Text(
                            '$_score%',
                            style: StarsText.label.copyWith(
                              fontSize: 10.5,
                              color: StarsPalette.ink,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      Meter(
                        value: _score / 100,
                        height: 6,
                        color: _score >= 100
                            ? StarsPalette.present
                            : _score >= 50
                            ? StarsPalette.late
                            : StarsPalette.absent,
                      ),
                      const SizedBox(height: 9),
                      for (final PasswordRule rule in passwordRules)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                rule.test(_next.text)
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                size: 13,
                                color: rule.test(_next.text)
                                    ? StarsPalette.present
                                    : StarsPalette.inkFaint,
                              ),
                              const SizedBox(width: 7),
                              Text(
                                rule.label,
                                style: StarsText.label.copyWith(
                                  fontSize: 10.5,
                                  color: rule.test(_next.text)
                                      ? StarsPalette.ink
                                      : StarsPalette.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _PasswordField(
                  label: 'ULANGI SANDI BARU',
                  hint: 'Ulangi sandi baru',
                  icon: Icons.lock_clock_rounded,
                  controller: _confirm,
                  obscure: _obscureConfirm,
                  onToggleObscure: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
                  textInputAction: TextInputAction.done,
                  errorText: _mismatch
                      ? 'Konfirmasi belum sama dengan sandi baru.'
                      : null,
                  onSubmitted: (_) => _submit(),
                  onChanged: (_) => setState(() {}),
                ),
                if (_error != null) ...<Widget>[
                  const SizedBox(height: 14),
                  _Notice(
                    icon: Icons.error_outline_rounded,
                    tone: StarsPalette.absent,
                    title: 'Gagal mengubah sandi',
                    message: _error!,
                  ),
                ],
                if (_done) ...<Widget>[
                  const SizedBox(height: 14),
                  _Notice(
                    icon: Icons.check_circle_rounded,
                    tone: StarsPalette.present,
                    title: 'Sandi diperbarui',
                    message: widget.forced
                        ? 'Sandi baru sudah aktif. Membuka workspace...'
                        : 'Sandi baru sudah aktif untuk login berikutnya.',
                  ),
                ],
                const SizedBox(height: 20),
                ChromeButton(
                  label: _done
                      ? 'Sandi tersimpan'
                      : _busy
                      ? 'Menyimpan...'
                      : 'Simpan sandi baru',
                  icon: _done
                      ? Icons.check_rounded
                      : _busy
                      ? null
                      : Icons.shield_rounded,
                  onPressed: _canSubmit ? _submit : null,
                  height: 50,
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    'Berlaku untuk ${widget.identity ?? 'akun ini'}',
                    textAlign: TextAlign.center,
                    style: StarsText.label.copyWith(
                      fontSize: 10.5,
                      color: StarsPalette.inkFaint,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PasswordField extends StatelessWidget {
  const _PasswordField({
    required this.label,
    required this.hint,
    required this.icon,
    required this.controller,
    required this.obscure,
    required this.onToggleObscure,
    required this.onChanged,
    this.errorText,
    this.textInputAction,
    this.onSubmitted,
  });

  final String label;
  final String hint;
  final IconData icon;
  final TextEditingController controller;
  final bool obscure;
  final VoidCallback onToggleObscure;
  final ValueChanged<String> onChanged;
  final String? errorText;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final bool hasError = errorText != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 7),
          child: Text(
            label,
            style: StarsText.overline.copyWith(
              fontSize: 8.5,
              letterSpacing: 1.5,
              color: StarsPalette.inkMuted,
            ),
          ),
        ),
        Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: StarsPalette.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: hasError ? StarsPalette.absent : StarsPalette.border,
            ),
          ),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 17, color: StarsPalette.inkFaint),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: controller,
                  obscureText: obscure,
                  textInputAction: textInputAction,
                  onSubmitted: onSubmitted,
                  onChanged: onChanged,
                  style: StarsText.body.copyWith(
                    fontSize: 13,
                    color: StarsPalette.ink,
                  ),
                  cursorColor: StarsPalette.primary,
                  decoration: InputDecoration(
                    isDense: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    hintText: hint,
                    hintStyle: StarsText.body.copyWith(
                      fontSize: 13,
                      color: StarsPalette.inkFaint,
                    ),
                  ),
                ),
              ),
              GestureDetector(
                onTap: onToggleObscure,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Icon(
                    obscure
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    size: 17,
                    color: StarsPalette.inkFaint,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.error_outline_rounded,
                  size: 11,
                  color: StarsPalette.absent,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    errorText!,
                    style: StarsText.label.copyWith(
                      fontSize: 10.5,
                      color: StarsPalette.absent,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: StarsPalette.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: StarsPalette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 12, color: StarsPalette.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: StarsText.overline.copyWith(
              fontSize: 8.5,
              letterSpacing: 1.4,
              color: StarsPalette.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.tone,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final Color tone;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tone.withValues(alpha: 0.24)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 17, color: tone),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: StarsText.title.copyWith(fontSize: 12.5, color: tone),
                ),
                const SizedBox(height: 3),
                Text(
                  message,
                  style: StarsText.body.copyWith(fontSize: 11.5, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
