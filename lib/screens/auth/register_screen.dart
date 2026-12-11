import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/auth_service.dart';

// Same colors as the login screen.
const _deep = Color(0xFF3B0F7A);
const _primary = Color(0xFF5B21B6);
const _accent = Color(0xFF8B5CF6);
const _hint = Color(0xFF6B5B8C);
const _error = Color(0xFFD64545);

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _auth = AuthService();
  bool _loading = false;
  bool _obscure = true;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final error = await _auth.register(
      name: _nameCtrl.text,
      email: _emailCtrl.text,
      password: _passCtrl.text,
    );
    if (!mounted) return;
    setState(() => _loading = false);
    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    } else {
      // Close the Register screen so the Home screen (AuthGate) is shown.
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  // ---------- Pieces ----------

  /// White pill field with a left icon and a divider.
  /// The error message is shown under the pill, so the pill keeps its shape.
  Widget _pillField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    required String? Function(String?) validator,
    TextInputType? keyboardType,
    TextCapitalization capitalization = TextCapitalization.none,
    bool obscure = false,
    Widget? suffix,
  }) {
    return FormField<String>(
      validator: (_) => validator(controller.text),
      builder: (state) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(32),
              border: state.hasError
                  ? Border.all(color: _error, width: 1.4)
                  : null,
              boxShadow: [
                BoxShadow(
                  color: _primary.withValues(alpha: 0.14),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: TextField(
              controller: controller,
              keyboardType: keyboardType,
              textCapitalization: capitalization,
              obscureText: obscure,
              onChanged: (_) {
                if (state.hasError) state.validate();
              },
              style: const TextStyle(fontSize: 16, color: _deep),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: const TextStyle(fontSize: 16, color: _hint),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 20),
                prefixIconConstraints: const BoxConstraints(minWidth: 0),
                prefixIcon: Padding(
                  padding: const EdgeInsets.only(left: 20, right: 14),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, color: _primary, size: 26),
                      const SizedBox(width: 14),
                      Container(
                        width: 1,
                        height: 28,
                        color: _primary.withValues(alpha: 0.35),
                      ),
                    ],
                  ),
                ),
                suffixIcon: suffix,
              ),
            ),
          ),
          if (state.hasError)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
              child: Text(state.errorText ?? '',
                  style: const TextStyle(fontSize: 12.5, color: _error)),
            ),
        ],
      ),
    );
  }

  Widget _eyeButton() {
    return IconButton(
      padding: const EdgeInsets.only(right: 12),
      icon: Icon(
        _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        color: _primary,
      ),
      onPressed: () => setState(() => _obscure = !_obscure),
    );
  }

  Widget _registerButton() {
    return Container(
      height: 60,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: const LinearGradient(
          colors: [_primary, _deep],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: _primary.withValues(alpha: 0.40),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(32),
        child: InkWell(
          borderRadius: BorderRadius.circular(32),
          onTap: _loading ? null : _submit,
          child: Stack(
            alignment: Alignment.center,
            children: [
              _loading
                  ? const SizedBox(
                      height: 24,
                      width: 24,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: Colors.white),
                    )
                  : const Text('Register',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800)),
              Positioned(
                right: 10,
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                  child: const Icon(Icons.arrow_forward_rounded,
                      color: Colors.white, size: 24),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final keyboard = MediaQuery.of(context).viewInsets.bottom;
    final photoHeight = size.width * 330 / 850;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light
          .copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        // The keyboard padding is added by hand so the background stays put.
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            // Lavender gradient
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFFE6DAFB),
                      Color(0xFFF5F0FF),
                      Color(0xFFF1E8FF),
                      Color(0xFFE4D2FB),
                    ],
                    stops: [0, 0.35, 0.75, 1],
                  ),
                ),
              ),
            ),
            // Purple waves, top left
            const Positioned.fill(
              child: CustomPaint(painter: _WavePainter()),
            ),
            // Photo at the bottom, fading into the background
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: photoHeight,
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (rect) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black],
                  stops: [0, 0.35],
                ).createShader(rect),
                child: Image.asset(
                  'assets/login_bottom.png',
                  fit: BoxFit.cover,
                  width: double.infinity,
                  errorBuilder: (_, error, _) {
                    debugPrint('login_bottom.png failed to load: $error');
                    return const CustomPaint(painter: _BottomWavePainter());
                  },
                ),
              ),
            ),
            // Content
            SafeArea(
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 0, 0),
                      child: IconButton(
                        tooltip: 'Back',
                        icon: const Icon(Icons.arrow_back_ios_new_rounded,
                            color: Colors.white, size: 22),
                        onPressed: () => Navigator.maybePop(context),
                      ),
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) => SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(24, 0, 24, keyboard),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                              minHeight: constraints.maxHeight - keyboard),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const SizedBox(height: 28),
                                const Text('Create Account',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontSize: 38,
                                        height: 1.1,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.5,
                                        color: _deep)),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                        child: Container(
                                            height: 1,
                                            color: _primary
                                                .withValues(alpha: 0.45))),
                                    const Padding(
                                      padding:
                                          EdgeInsets.symmetric(horizontal: 12),
                                      child: Text('Join StyleNest Clothing',
                                          style: TextStyle(
                                              fontSize: 15,
                                              fontStyle: FontStyle.italic,
                                              color: _deep)),
                                    ),
                                    Expanded(
                                        child: Container(
                                            height: 1,
                                            color: _primary
                                                .withValues(alpha: 0.45))),
                                  ],
                                ),
                                const SizedBox(height: 28),
                                _pillField(
                                  controller: _nameCtrl,
                                  hint: 'Full Name',
                                  icon: Icons.person_outline_rounded,
                                  capitalization: TextCapitalization.words,
                                  validator: (v) =>
                                      (v == null || v.trim().isEmpty)
                                          ? 'Please enter your name'
                                          : null,
                                ),
                                const SizedBox(height: 16),
                                _pillField(
                                  controller: _emailCtrl,
                                  hint: 'Email Address',
                                  icon: Icons.mail_outline_rounded,
                                  keyboardType: TextInputType.emailAddress,
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return 'Please enter your email';
                                    }
                                    if (!v.contains('@') || !v.contains('.')) {
                                      return 'Please enter a valid email';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 16),
                                _pillField(
                                  controller: _passCtrl,
                                  hint: 'Password',
                                  icon: Icons.lock_outline_rounded,
                                  obscure: _obscure,
                                  suffix: _eyeButton(),
                                  validator: (v) => (v == null || v.length < 6)
                                      ? 'Password must be at least 6 characters'
                                      : null,
                                ),
                                const SizedBox(height: 16),
                                _pillField(
                                  controller: _confirmCtrl,
                                  hint: 'Confirm Password',
                                  icon: Icons.lock_outline_rounded,
                                  obscure: _obscure,
                                  validator: (v) => v != _passCtrl.text
                                      ? 'Passwords do not match'
                                      : null,
                                ),
                                const SizedBox(height: 26),
                                _registerButton(),
                                const SizedBox(height: 22),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Text('Already have an account?  ',
                                        style: TextStyle(
                                            fontSize: 15, color: _deep)),
                                    GestureDetector(
                                      onTap: () => Navigator.maybePop(context),
                                      child: const Text('Log In',
                                          style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                              color: _primary)),
                                    ),
                                  ],
                                ),
                                // Keeps the last line above the photo.
                                SizedBox(height: photoHeight * 0.6),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- Painters ----------

/// Purple waves in the top left corner.
class _WavePainter extends CustomPainter {
  const _WavePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final back = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.78, 0)
      ..cubicTo(w * 0.52, h * 0.045, w * 0.20, h * 0.07, 0, h * 0.19)
      ..close();
    canvas.drawPath(back, Paint()..color = _accent.withValues(alpha: 0.22));

    final front = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.56, 0)
      ..cubicTo(w * 0.40, h * 0.035, w * 0.16, h * 0.05, 0, h * 0.15)
      ..close();
    canvas.drawPath(
      front,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF3B0F7A), Color(0xFF7C3AED)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Rect.fromLTWH(0, 0, w * 0.6, h * 0.16)),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Soft purple waves, only used when the bottom photo cannot be loaded.
class _BottomWavePainter extends CustomPainter {
  const _BottomWavePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final a = Path()
      ..moveTo(0, h * 0.75)
      ..cubicTo(w * 0.3, h * 0.45, w * 0.6, h * 0.95, w, h * 0.35)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(a, Paint()..color = _accent.withValues(alpha: 0.30));
    final b = Path()
      ..moveTo(0, h * 0.92)
      ..cubicTo(w * 0.35, h * 0.65, w * 0.65, h * 1.05, w, h * 0.62)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(b, Paint()..color = _primary.withValues(alpha: 0.45));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}