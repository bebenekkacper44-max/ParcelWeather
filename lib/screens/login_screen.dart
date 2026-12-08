import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../widgets/app_widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _isCreatingAccount = false;
  bool _obscurePassword = true;
  bool _working = false;
  String? _message;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _working = true;
      _message = null;
    });
    final message = await widget.controller.signIn(
      _email.text,
      _password.text,
      createAccount: _isCreatingAccount,
    );
    if (!mounted) return;
    setState(() {
      _working = false;
      _message = message;
    });
  }

  Future<void> _googleSignIn() async {
    setState(() {
      _working = true;
      _message = null;
    });
    final message = await widget.controller.signInWithGoogle();
    if (!mounted) return;
    setState(() {
      _working = false;
      _message = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 820;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.64);
    return Scaffold(
      body: CustomPaint(
        painter: _GridPainter(theme.brightness == Brightness.dark),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: compact ? 22 : 42, vertical: 30),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: compact
                    ? _buildCompact(theme, muted)
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(child: _buildSignalPanel(theme, muted)),
                          const SizedBox(width: 56),
                          SizedBox(width: 390, child: _buildForm(theme, muted)),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompact(ThemeData theme, Color muted) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _brandLockup(theme),
          const SizedBox(height: 32),
          _buildForm(theme, muted),
        ],
      );

  Widget _buildSignalPanel(ThemeData theme, Color muted) => Padding(
        padding: const EdgeInsets.only(right: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _brandLockup(theme),
            const SizedBox(height: 62),
            Text('LOCAL CONDITIONS', style: _eyebrow(theme.colorScheme.primary)),
            const SizedBox(height: 16),
            Text('Weather,\nwithin reach.', style: theme.textTheme.headlineLarge?.copyWith(fontSize: 48)),
            const SizedBox(height: 16),
            Text(
              'A clear signal for wherever the day takes you.',
              style: theme.textTheme.bodyLarge?.copyWith(color: muted, height: 1.5),
            ),
            const SizedBox(height: 54),
            const _WeatherSignal(),
          ],
        ),
      );

  Widget _brandLockup(ThemeData theme) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BrandMark(color: theme.colorScheme.primary, size: 42),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('PARCEL', style: _eyebrow(theme.colorScheme.onSurface)),
              Text('WEATHER', style: _eyebrow(theme.colorScheme.primary)),
            ],
          ),
        ],
      );

  Widget _buildForm(ThemeData theme, Color muted) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_isCreatingAccount ? 'Create account' : 'Welcome back', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text(
            _isCreatingAccount ? 'Set up your ParcelWeather profile.' : 'Sign in to your weather desk.',
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
          const SizedBox(height: 28),
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('EMAIL ADDRESS', style: _eyebrow(muted)),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                    hintText: 'you@example.com',
                    prefixIcon: Icon(Icons.alternate_email_rounded),
                  ),
                  validator: (value) {
                    final email = value?.trim() ?? '';
                    return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)
                        ? null
                        : 'Enter a valid email address';
                  },
                ),
                const SizedBox(height: 18),
                Text('PASSWORD', style: _eyebrow(muted)),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _password,
                  obscureText: _obscurePassword,
                  autofillHints: _isCreatingAccount
                      ? const [AutofillHints.newPassword]
                      : const [AutofillHints.password],
                  decoration: InputDecoration(
                    hintText: 'At least 8 characters',
                    prefixIcon: const Icon(Icons.key_rounded),
                    suffixIcon: IconButton(
                      tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                      icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    ),
                  ),
                  validator: (value) {
                    final password = value ?? '';
                    if (!_isCreatingAccount && password.isEmpty) return 'Enter your password';
                    if (_isCreatingAccount && password.length < 8) return 'Use at least 8 characters';
                    return null;
                  },
                  onFieldSubmitted: (_) => _submit(),
                ),
                if (_message != null) ...[
                  const SizedBox(height: 12),
                  Text(_message!, style: TextStyle(color: theme.colorScheme.error, height: 1.35)),
                ],
                const SizedBox(height: 22),
                FilledButton.icon(
                  onPressed: _working ? null : _submit,
                  icon: _working
                      ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(_isCreatingAccount ? Icons.person_add_alt_1_rounded : Icons.arrow_forward_rounded),
                  label: Text(_isCreatingAccount ? 'Create account' : 'Sign in'),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(children: [Expanded(child: Divider(color: theme.dividerColor)), Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text('OR CONTINUE WITH', style: _eyebrow(muted)),
          ), Expanded(child: Divider(color: theme.dividerColor))]),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _working ? null : _googleSignIn,
            icon: const _GoogleGlyph(),
            label: const Text('Google'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              side: BorderSide(color: theme.dividerColor),
              foregroundColor: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _working ? null : () => setState(() {
              _isCreatingAccount = !_isCreatingAccount;
              _message = null;
            }),
            child: Text(_isCreatingAccount ? 'Already have an account? Sign in' : 'New here? Create an account'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _working ? null : widget.controller.continueAsGuest,
            icon: const Icon(Icons.explore_outlined),
            label: const Text('Explore without an account'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          ),
          if (!widget.controller.backendConfigured) ...[
            const SizedBox(height: 14),
            Text(
              'Account sign-in becomes available after connecting Supabase.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ],
        ],
      );

  TextStyle _eyebrow(Color color) => TextStyle(
        color: color,
        fontFamily: 'monospace',
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
      );
}

class _WeatherSignal extends StatelessWidget {
  const _WeatherSignal();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 176,
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(7),
        color: theme.colorScheme.surface.withValues(alpha: 0.72),
      ),
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _RadarPainter(theme.colorScheme.primary))),
          Positioned(
            left: 18,
            top: 16,
            child: Text('SIGNAL / 01', style: TextStyle(fontFamily: 'monospace', fontSize: 10, color: theme.colorScheme.onSurfaceVariant)),
          ),
          Positioned(
            left: 20,
            bottom: 17,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('18°', style: theme.textTheme.headlineLarge?.copyWith(fontSize: 43)),
                const SizedBox(width: 12),
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Text('PARTLY CLOUDY  /  08:42', style: TextStyle(fontFamily: 'monospace', fontSize: 10, color: theme.colorScheme.onSurfaceVariant)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GoogleGlyph extends StatelessWidget {
  const _GoogleGlyph();
  @override
  Widget build(BuildContext context) => const SizedBox(
        width: 22,
        child: Text('G', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF4285F4))),
      );
}

class _GridPainter extends CustomPainter {
  const _GridPainter(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = (dark ? Colors.white : const Color(0xFF1A2C22)).withValues(alpha: 0.035)
      ..strokeWidth = 1;
    const gap = 48.0;
    for (double x = 0; x < size.width; x += gap) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += gap) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter oldDelegate) => oldDelegate.dark != dark;
}

class _RadarPainter extends CustomPainter {
  const _RadarPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.76, size.height * 0.53);
    final radius = size.height * 0.8;
    final circle = Paint()
      ..color = color.withValues(alpha: 0.11)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var index = 1; index <= 4; index++) {
      canvas.drawCircle(center, radius * index / 4, circle);
    }
    final line = Paint()
      ..color = color.withValues(alpha: 0.4)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(center.dx - radius, center.dy), Offset(center.dx + radius, center.dy), line);
    canvas.drawLine(Offset(center.dx, center.dy - radius), Offset(center.dx, center.dy + radius), line);
    canvas.drawCircle(center, 4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) => oldDelegate.color != color;
}