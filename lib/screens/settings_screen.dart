import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../widgets/app_widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});
  final AppController controller;

  Future<void> _editName(BuildContext context) async {
    final field = TextEditingController(text: controller.displayName);
    final value = await showDialog<String>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Display name'),
            content: TextField(
              controller: field,
              autofocus: true,
              maxLength: 40,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name'),
              onSubmitted: (value) => Navigator.pop(context, value),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, field.text),
                child: const Text('Save'),
              ),
            ],
          ),
    );
    field.dispose();
    if (value != null) await controller.setDisplayName(value);
  }

  Future<void> _chooseTime(BuildContext context) async {
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: controller.notificationHour,
        minute: controller.notificationMinute,
      ),
      initialEntryMode: TimePickerEntryMode.input,
    );
    if (selected != null) {
      await controller.setNotificationTime(selected.hour, selected.minute);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) {
      final theme = Theme.of(context);
      final avatar = controller.avatarPath;
      final fileAvatar =
          avatar != null &&
          !avatar.startsWith('http') &&
          File(avatar).existsSync();
      return Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
                children: [
                  const SectionEyebrow('PROFILE'),
                  const SizedBox(height: 8),
                  Material(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(7),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      leading: ProfileAvatar(
                        path: controller.avatarPath,
                        radius: 28,
                      ),
                      title: Text(controller.displayName),
                      subtitle: Text(
                        controller.isGuest
                            ? 'Guest profile · saved on this device'
                            : 'Signed in with Supabase',
                      ),
                      trailing: IconButton(
                        tooltip: 'Change profile picture',
                        onPressed: controller.chooseAvatar,
                        icon: const Icon(Icons.photo_camera_outlined),
                      ),
                      onTap: () => _editName(context),
                    ),
                  ),
                  if (fileAvatar)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: controller.chooseAvatar,
                        icon: const Icon(Icons.image_search_outlined, size: 18),
                        label: const Text('Change picture'),
                      ),
                    ),
                  const SizedBox(height: 22),
                  const SectionEyebrow('APPEARANCE'),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                    ),
                    tileColor: theme.colorScheme.surface,
                    secondary: Icon(
                      controller.darkMode
                          ? Icons.dark_mode_outlined
                          : Icons.light_mode_outlined,
                    ),
                    title: const Text('Dark appearance'),
                    subtitle: Text(
                      controller.darkMode ? 'Night signal' : 'Daylight signal',
                    ),
                    value: controller.darkMode,
                    onChanged: controller.setDarkMode,
                  ),
                  const SizedBox(height: 22),
                  const SectionEyebrow('DAILY BRIEFING'),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                    ),
                    tileColor: theme.colorScheme.surface,
                    secondary: const Icon(Icons.notifications_active_outlined),
                    title: Text(
                      Platform.isAndroid
                          ? 'Firebase weather push'
                          : 'Weather reminder',
                    ),
                    subtitle: Text(
                      controller.notificationStatus,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    value: controller.notificationsEnabled,
                    onChanged: controller.setNotificationsEnabled,
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                    ),
                    tileColor: theme.colorScheme.surface,
                    leading: const Icon(Icons.schedule_rounded),
                    title: Text(
                      Platform.isAndroid ? 'Push time' : 'Reminder time',
                    ),
                    subtitle: Text(
                      TimeOfDay(
                        hour: controller.notificationHour,
                        minute: controller.notificationMinute,
                      ).format(context),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _chooseTime(context),
                  ),
                  if (Platform.isLinux) ...[
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        'Fedora’s desktop notification service has no scheduling API. Alerts can be shown while the app is open; timed delivery while it is closed needs a system scheduler.',
                        style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                      ),
                    ),
                  ],
                  if (Platform.isAndroid) ...[
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        'Android reminders are sent remotely through Firebase and require a signed-in Supabase account plus the server scheduler setup.',
                        style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  const SectionEyebrow('WEATHER DESK'),
                  const SizedBox(height: 8),
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                    ),
                    tileColor: theme.colorScheme.surface,
                    leading: const Icon(Icons.push_pin_outlined),
                    title: const Text('Primary location'),
                    subtitle: Text(
                      controller.primaryLocation?.label ??
                          'No location selected',
                    ),
                  ),
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    onPressed: controller.signOut,
                    icon: const Icon(Icons.logout_rounded),
                    label: Text(
                      controller.isGuest ? 'Exit guest session' : 'Sign out',
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
