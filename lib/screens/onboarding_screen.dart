import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../widgets/app_widgets.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1450),
  )..forward();
  Timer? _advanceTimer;

  @override
  void initState() {
    super.initState();
    _advanceTimer = Timer(const Duration(milliseconds: 2100), () {
      if (mounted && widget.controller.stage == AppStage.welcome) {
        widget.controller.finishWelcome();
      }
    });
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    _animation.dispose();
    super.dispose();
  }

  ImageProvider<Object>? _avatar(String? path) {
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('http://') || path.startsWith('https://')) return NetworkImage(path);
    final file = File(path);
    return file.existsSync() ? FileImage(file) : null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: AnimatedBuilder(
            animation: _animation,
            builder: (context, _) {
              final progress = Curves.easeOutCubic.transform(_animation.value);
              return Opacity(
                opacity: progress,
                child: Transform.translate(
                  offset: Offset(0, 22 * (1 - progress)),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          BrandMark(color: accent, size: 34),
                          const SizedBox(width: 10),
                          Text('PARCELWEATHER', style: TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w700, color: accent)),
                        ],
                      ),
                      const SizedBox(height: 52),
                      Text('WELCOME,', style: TextStyle(fontFamily: 'monospace', fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 10),
                      Text(
                        widget.controller.displayName,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineLarge?.copyWith(fontSize: 36),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        width: 112,
                        height: 112,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: accent.withValues(alpha: 0.75), width: 1.5),
                          boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.13), blurRadius: 28)],
                        ),
                        child: CircleAvatar(
                          backgroundColor: theme.colorScheme.surfaceContainerHighest,
                          backgroundImage: _avatar(widget.controller.avatarPath),
                          child: widget.controller.avatarPath == null
                              ? Icon(Icons.person_outline_rounded, size: 44, color: accent)
                              : null,
                        ),
                      ),
                      const SizedBox(height: 44),
                      SizedBox(
                        width: 152,
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 2,
                          backgroundColor: theme.dividerColor,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text('ESTABLISHING YOUR WEATHER DESK', style: TextStyle(fontFamily: 'monospace', fontSize: 10, color: theme.colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 24),
                      TextButton.icon(
                        onPressed: widget.controller.finishWelcome,
                        icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                        label: const Text('Continue'),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class PermissionScreen extends StatelessWidget {
  const PermissionScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final narrow = width < 680;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Sign out',
          onPressed: controller.signOut,
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('SETUP / ACCESS'),
        titleTextStyle: TextStyle(fontFamily: 'monospace', fontSize: 12, fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Make it yours.', style: theme.textTheme.headlineLarge),
                  const SizedBox(height: 10),
                  Text(
                    'Choose what ParcelWeather can use. Both permissions can be changed later in system settings.',
                    style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant, height: 1.5),
                  ),
                  const SizedBox(height: 28),
                  narrow
                      ? Column(
                          children: [
                            _PermissionTile(
                              icon: Icons.my_location_rounded,
                              label: 'LOCATION',
                              title: 'Nearby forecasts',
                              detail: 'Use your location to add the closest city. Search works without access.',
                              buttonLabel: 'Allow location',
                              status: controller.locationError,
                              onPressed: controller.requestLocationAccess,
                            ),
                            const SizedBox(height: 14),
                            _PermissionTile(
                              icon: Icons.notifications_none_rounded,
                              label: 'NOTIFICATIONS',
                              title: 'A calmer morning',
                              detail: 'Get a local forecast reminder with today’s temperature range and wind.',
                              buttonLabel: 'Allow notifications',
                              status: controller.notificationStatus,
                              onPressed: controller.requestNotificationAccess,
                            ),
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _PermissionTile(
                                icon: Icons.my_location_rounded,
                                label: 'LOCATION',
                                title: 'Nearby forecasts',
                                detail: 'Use your location to add the closest city. Search works without access.',
                                buttonLabel: 'Allow location',
                                status: controller.locationError,
                                onPressed: controller.requestLocationAccess,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: _PermissionTile(
                                icon: Icons.notifications_none_rounded,
                                label: 'NOTIFICATIONS',
                                title: 'A calmer morning',
                                detail: 'Get a local forecast reminder with today’s temperature range and wind.',
                                buttonLabel: 'Allow notifications',
                                status: controller.notificationStatus,
                                onPressed: controller.requestNotificationAccess,
                              ),
                            ),
                          ],
                        ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: narrow ? double.infinity : 210,
                    child: FilledButton.icon(
                      onPressed: controller.completeOnboarding,
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: const Text('Open weather desk'),
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PermissionTile extends StatelessWidget {
  const _PermissionTile({
    required this.icon,
    required this.label,
    required this.title,
    required this.detail,
    required this.buttonLabel,
    required this.status,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final String title;
  final String detail;
  final String buttonLabel;
  final String? status;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 265),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: theme.colorScheme.primary, size: 24),
          const SizedBox(height: 16),
          Text(label, style: TextStyle(fontFamily: 'monospace', fontSize: 10, color: theme.colorScheme.primary, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(detail, style: theme.textTheme.bodyMedium?.copyWith(height: 1.45)),
          const SizedBox(height: 18),
          if (status != null) ...[
            Text(status!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant, height: 1.35)),
            const SizedBox(height: 8),
          ],
          OutlinedButton.icon(
            onPressed: onPressed,
            icon: const Icon(Icons.check_rounded, size: 18),
            label: Text(buttonLabel),
          ),
        ],
      ),
    );
  }
}