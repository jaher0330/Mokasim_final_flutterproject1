import 'dart:math' as math;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/google_auth_service.dart';
import 'register_screen.dart';

// Colors used only by the login design.
const _deep = Color(0xFF3B0F7A);
const _primary = Color(0xFF5B21B6);
const _accent = Color(0xFF8B5CF6);
const _hint = Color(0xFF6B5B8C);

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _hidePass = true;
  bool _loading = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text,
      );
      // No manual navigation: the auth-state listener in main.dart opens the
      // right screen. Navigating here would leave a stale screen after logout.
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Login failed')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Login failed: $e')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _googleLogin() async {
    setState(() => _loading = true);
    try {
      final result = await GoogleAuthService.signIn();
      if (result == null) return; // user cancelled the account picker
      // Navigation is handled by the auth-state listener in main.dart.
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Google sign-in failed: $e')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ---------- Pieces ----------

  /// White pill field with a left icon, a divider and the input.
  /// The error message is shown under the pill, so the pill keeps its shape.
  Widget _pillField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    required String? Function(String?) validator,
    TextInputType? keyboardType,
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
                  ? Border.all(color: const Color(0xFFD64545), width: 1.4)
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
                  style: const TextStyle(
                      fontSize: 12.5, color: Color(0xFFD64545))),
            ),
        ],
      ),
    );
  }

  Widget _loginButton() {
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
          onTap: _loading ? null : _login,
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
                  : const Text('Log In',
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

  Widget _orDivider() {
    final line = Expanded(
      child: Container(height: 1, color: _primary.withValues(alpha: 0.45)),
    );
    return Row(
      children: [
        line,
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 18),
          child: Text('OR',
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w500, color: _primary)),
        ),
        line,
      ],
    );
  }

  Widget _googleButton() {
    return Container(
      height: 58,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: _primary.withValues(alpha: 0.55), width: 1.2),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(32),
        child: InkWell(
          borderRadius: BorderRadius.circular(32),
          onTap: _loading ? null : _googleLogin,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(
                width: 28,
                height: 28,
                child: CustomPaint(painter: _GoogleGPainter()),
              ),
              const SizedBox(width: 16),
              Container(
                width: 1,
                height: 28,
                color: _primary.withValues(alpha: 0.4),
              ),
              const SizedBox(width: 16),
              const Text('Sign in with Google',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: _deep)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _logo() {
    return Column(
      children: [
        const SizedBox(
          width: 130,
          height: 92,
          child: CustomPaint(
            painter: _HangerPainter(color: _deep, stroke: 7, swoosh: _accent),
          ),
        ),
        const SizedBox(height: 6),
        const Text('StyleNest',
            style: TextStyle(
                fontSize: 48,
                height: 1.05,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: _deep)),
        const Text('Clothing',
            style: TextStyle(
                fontSize: 32,
                height: 1.1,
                fontWeight: FontWeight.w400,
                letterSpacing: 7,
                color: _primary)),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
                child: Container(
                    height: 1, color: _primary.withValues(alpha: 0.45))),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text('Find Your Style. Feel at Home.',
                  style: TextStyle(
                      fontSize: 15,
                      fontStyle: FontStyle.italic,
                      color: _deep)),
            ),
            Expanded(
                child: Container(
                    height: 1, color: _primary.withValues(alpha: 0.45))),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final keyboard = MediaQuery.of(context).viewInsets.bottom;
    // The bottom photo (rack, plant and bag) keeps its 850 x 330 shape.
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
            // Big faint hanger on the right
            Positioned(
              top: size.height * 0.05,
              right: -size.width * 0.22,
              width: size.width * 0.58,
              height: size.width * 0.42,
              child: const Opacity(
                opacity: 0.10,
                child: CustomPaint(
                  painter: _HangerPainter(color: _accent, stroke: 22),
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
                    // Shows in the Debug Console when the photo is missing.
                    debugPrint('login_bottom.png failed to load: $error');
                    return const CustomPaint(painter: _BottomWavePainter());
                  },
                ),
              ),
            ),
            // Content
            SafeArea(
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
                          const SizedBox(height: 24),
                          _logo(),
                          const SizedBox(height: 32),
                          _pillField(
                            controller: _emailCtrl,
                            hint: 'Email Address',
                            icon: Icons.mail_outline_rounded,
                            keyboardType: TextInputType.emailAddress,
                            validator: (v) => (v == null || !v.contains('@'))
                                ? 'Enter a valid email'
                                : null,
                          ),
                          const SizedBox(height: 16),
                          _pillField(
                            controller: _passCtrl,
                            hint: 'Password',
                            icon: Icons.lock_outline_rounded,
                            obscure: _hidePass,
                            validator: (v) => (v == null || v.length < 6)
                                ? 'Password must be at least 6 characters'
                                : null,
                            suffix: IconButton(
                              padding: const EdgeInsets.only(right: 12),
                              icon: Icon(
                                _hidePass
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: _primary,
                              ),
                              onPressed: () =>
                                  setState(() => _hidePass = !_hidePass),
                            ),
                          ),
                          const SizedBox(height: 24),
                          _loginButton(),
                          const SizedBox(height: 20),
                          _orDivider(),
                          const SizedBox(height: 20),
                          _googleButton(),
                          const SizedBox(height: 22),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text("Don't have an account?  ",
                                  style: TextStyle(
                                      fontSize: 15, color: _deep)),
                              GestureDetector(
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => const RegisterScreen()),
                                ),
                                child: const Text('Sign Up',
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
    canvas.drawPath(
      back,
      Paint()..color = _accent.withValues(alpha: 0.22),
    );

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

/// Hanger drawn with lines: hook, triangle body and a curved bottom bar.
class _HangerPainter extends CustomPainter {
  final Color color;
  final double stroke;
  final Color? swoosh;
  const _HangerPainter({required this.color, required this.stroke, this.swoosh});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final r = h * 0.15;
    final neckTop = h * 0.27;
    final neckBottom = h * 0.47;

    // Hook
    final hook = Path()
      ..moveTo(cx, neckBottom)
      ..lineTo(cx, neckTop)
      ..arcTo(
        Rect.fromCircle(center: Offset(cx - r, neckTop), radius: r),
        0,
        -math.pi * 1.35,
        false,
      );
    canvas.drawPath(hook, paint);

    // Body
    final body = Path()
      ..moveTo(cx, neckBottom)
      ..lineTo(w * 0.05, h * 0.80)
      ..quadraticBezierTo(cx, h * 0.90, w * 0.95, h * 0.80)
      ..close();
    canvas.drawPath(body, paint);

    // Colored swoosh along the bottom bar
    if (swoosh != null) {
      final s = Path()
        ..moveTo(w * 0.06, h * 0.87)
        ..quadraticBezierTo(cx, h * 0.99, w * 1.0, h * 0.84);
      canvas.drawPath(
        s,
        Paint()
          ..color = swoosh!
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke * 0.55
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HangerPainter old) =>
      old.color != color || old.stroke != stroke || old.swoosh != swoosh;
}

/// The multicolor Google "G".
class _GoogleGPainter extends CustomPainter {
  const _GoogleGPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = s * 0.20;
    final r = (s - stroke) / 2;
    final c = Offset(s / 2, s / 2);
    final rect = Rect.fromCircle(center: c, radius: r);

    Paint p(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    double rad(double deg) => deg * math.pi / 180;

    // Red (top), yellow (left), green (bottom), blue (right)
    canvas.drawArc(rect, rad(-146), rad(110), false, p(const Color(0xFFEA4335)));
    canvas.drawArc(rect, rad(144), rad(70), false, p(const Color(0xFFFBBC05)));
    canvas.drawArc(rect, rad(40), rad(104), false, p(const Color(0xFF34A853)));
    canvas.drawArc(rect, rad(0), rad(42), false, p(const Color(0xFF4285F4)));

    // Blue bar of the G
    canvas.drawLine(
      Offset(s / 2, s / 2),
      Offset(s - stroke * 0.05, s / 2),
      p(const Color(0xFF4285F4))..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}