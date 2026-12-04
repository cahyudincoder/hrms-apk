import 'package:flutter/material.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    required this.loading,
    required this.error,
    required this.onLogin,
    required this.onRetry,
    super.key,
  });

  final bool loading;
  final String? error;
  final Future<void> Function(String login, String password) onLogin;
  final Future<void> Function() onRetry;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _loginController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _loginController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    await widget.onLogin(
      _loginController.text.trim(),
      _passwordController.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Semantics(
                        label: 'Logo HRMS',
                        image: true,
                        child: CustomPaint(
                          size: const Size.square(64),
                          painter: _HrmsLogoPainter(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'HRMS Mobile',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Masuk menggunakan email atau NIK dan password akun HRMS.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 28),
                    if (widget.error != null) ...[
                      Card(
                        color: colors.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            widget.error!,
                            style: TextStyle(color: colors.onErrorContainer),
                          ),
                        ),
                      ),
                      if (widget.error!.contains('terhubung')) ...[
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: widget.loading ? null : widget.onRetry,
                            child: const Text('Coba lagi'),
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                    ],
                    TextFormField(
                      controller: _loginController,
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.username],
                      decoration: const InputDecoration(
                        labelText: 'Email atau NIK',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Email atau NIK wajib diisi.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword
                              ? 'Tampilkan password'
                              : 'Sembunyikan password',
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Password wajib diisi.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 22),
                    FilledButton(
                      onPressed: widget.loading ? null : _submit,
                      child: widget.loading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Masuk'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HrmsLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 64, size.height / 64);

    final background = Paint()..color = const Color(0xFF0F766E);
    final white = Paint()..color = const Color(0xFFFFFFFF);
    final foreground = Paint()..color = const Color(0xFF0F766E);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 64, 64),
        const Radius.circular(14),
      ),
      background,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(8, 8, 48, 48),
        const Radius.circular(10),
      ),
      white,
    );

    final h = Path()
      ..moveTo(16, 20)
      ..lineTo(21, 20)
      ..lineTo(21, 29)
      ..lineTo(29, 29)
      ..lineTo(29, 20)
      ..lineTo(34, 20)
      ..lineTo(34, 44)
      ..lineTo(29, 44)
      ..lineTo(29, 34)
      ..lineTo(21, 34)
      ..lineTo(21, 44)
      ..lineTo(16, 44)
      ..close();
    final r = Path()
      ..moveTo(38, 20)
      ..lineTo(46, 20)
      ..arcToPoint(const Offset(50.5, 32.4), radius: const Radius.circular(7))
      ..lineTo(42, 44)
      ..lineTo(51, 44)
      ..lineTo(51, 39)
      ..lineTo(56, 39)
      ..lineTo(56, 49)
      ..lineTo(35, 49)
      ..lineTo(35, 45)
      ..lineTo(47.4, 31)
      ..arcToPoint(
        const Offset(46, 27),
        radius: const Radius.circular(2),
        clockwise: false,
      )
      ..lineTo(38, 27)
      ..close();

    canvas.drawPath(h, foreground);
    canvas.drawPath(r, foreground);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HrmsLogoPainter oldDelegate) => false;
}
