import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

import 'firebase_push_service.dart';
import 'weather_service.dart';

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseKey = String.fromEnvironment('SUPABASE_ANON_KEY');
const googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
const authRedirectUrl = 'parcelweather://auth-callback';

enum AppStage { loading, login, welcome, permissions, dashboard }

class AppController extends ChangeNotifier {
  AppController._(this._preferences);

  final SharedPreferences _preferences;
  final WeatherService weatherService = WeatherService();
  final FirebasePushService _pushService = FirebasePushService();
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  StreamSubscription<AuthState>? _authSubscription;
  Timer? _desktopReminderTimer;
  bool _supabaseAvailable = false;
  bool _guestSession = false;
  bool _oauthPending = false;
  bool _googleInitialized = false;
  bool _disposed = false;

  AppStage stage = AppStage.loading;
  bool darkMode = true;
  bool onboardingComplete = false;
  bool notificationsEnabled = false;
  int notificationHour = 7;
  int notificationMinute = 0;
  String displayName = 'Weather explorer';
  String? avatarPath;
  String? authError;
  String? locationError;
  String notificationStatus = 'Notifications are off';
  List<WeatherLocation> locations = [];
  final Map<String, WeatherReport> reports = {};
  final Map<String, bool> refreshing = {};
  final Map<String, String> weatherErrors = {};
  List<WeatherLocation> searchResults = [];
  bool searching = false;

  bool get backendConfigured => _supabaseAvailable;
  bool get isAuthenticated =>
      _supabaseAvailable && Supabase.instance.client.auth.currentUser != null;
  bool get isGuest => _guestSession;
  WeatherLocation? get primaryLocation =>
      locations.isEmpty ? null : locations.first;
  WeatherReport? get primaryReport =>
      primaryLocation == null ? null : reports[primaryLocation!.id];

  static Future<AppController> create() async {
    final preferences = await SharedPreferences.getInstance();
    final controller = AppController._(preferences);
    await controller._initialize();
    return controller;
  }

  Future<void> _initialize() async {
    if (supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty) {
      try {
        await Supabase.initialize(
          url: supabaseUrl,
          publishableKey: supabaseKey,
        );
        _supabaseAvailable = true;
        _authSubscription = Supabase.instance.client.auth.onAuthStateChange
            .listen(
              _onAuthStateChanged,
              onError:
                  (Object error) => debugPrint('Supabase auth stream: $error'),
            );
      } catch (error) {
        debugPrint('Supabase initialization failed: $error');
      }
    }

    darkMode = _preferences.getBool('darkMode') ?? true;
    onboardingComplete = _preferences.getBool('onboardingComplete') ?? false;
    _guestSession = _preferences.getBool('guestSession') ?? false;
    notificationsEnabled =
        _preferences.getBool('notificationsEnabled') ?? false;
    notificationHour = _preferences.getInt('notificationHour') ?? 7;
    notificationMinute = _preferences.getInt('notificationMinute') ?? 0;
    displayName = _preferences.getString('displayName') ?? 'Weather explorer';
    avatarPath = _preferences.getString('avatarPath');

    final savedLocations = _preferences.getString('locations');
    if (savedLocations != null) {
      try {
        final decoded = jsonDecode(savedLocations) as List<dynamic>;
        locations =
            decoded
                .whereType<Map<String, dynamic>>()
                .map(WeatherLocation.fromJson)
                .toList();
      } catch (error) {
        debugPrint('Saved locations could not be loaded: $error');
      }
    }

    if (_supabaseAvailable) {
      _loadSupabaseProfile();
    }
    final signedIn =
        _supabaseAvailable && Supabase.instance.client.auth.currentUser != null;
    if (signedIn || _guestSession) {
      stage = onboardingComplete ? AppStage.dashboard : AppStage.welcome;
    } else {
      stage = AppStage.login;
    }

    await _initializeNotifications();
    _notify();
    if (stage == AppStage.dashboard) {
      unawaited(refreshAll());
      unawaited(_scheduleNotifications());
    }
  }

  Future<void> _initializeNotifications() async {
    try {
      timezone_data.initializeTimeZones();
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        linux: LinuxInitializationSettings(
          defaultActionName: 'Open ParcelWeather',
        ),
        windows: WindowsInitializationSettings(
          appName: 'ParcelWeather',
          appUserModelId: 'com.parcelweather.app',
          guid: '85f25dd0-752e-4d12-8f5a-9df4a0f442ab',
        ),
      );
      await _notifications.initialize(settings: settings);
      if (Platform.isAndroid) {
        await _cancelNotifications();
        await _pushService.initialize(
          onMessage: _handleRemoteMessage,
          onToken: (token) {
            final previousToken = _fcmToken;
            _fcmToken = token;
            if (previousToken != null && previousToken != token) {
              unawaited(_removePushToken(previousToken));
            }
            unawaited(_syncPushPreferences());
          },
        );
        if (!_pushService.isReady) {
          notificationStatus =
              'Configure Firebase to enable Android push notifications.';
        } else if (notificationsEnabled) {
          unawaited(_syncPushPreferences());
        }
        return;
      }
      if (Platform.isLinux) {
        notificationStatus =
            'Fedora can show alerts while open; scheduled alerts need a system scheduler.';
      } else if (notificationsEnabled) {
        notificationStatus = 'Daily forecast reminders are enabled';
      }
    } catch (error) {
      notificationStatus = 'Notifications are unavailable on this device';
      debugPrint('Notification initialization failed: $error');
    }
  }

  String? _fcmToken;

  void _handleRemoteMessage(RemoteMessage message) {
    final title = message.notification?.title ?? 'ParcelWeather';
    final body = message.notification?.body;
    notificationStatus =
        body == null ? 'A weather push was received.' : '$title: $body';
    _notify();
  }

  void _onAuthStateChanged(AuthState state) {
    if (state.event == AuthChangeEvent.signedIn && _oauthPending) {
      _oauthPending = false;
      _guestSession = false;
      unawaited(_preferences.setBool('guestSession', false));
      _loadSupabaseProfile();
      stage = AppStage.welcome;
      _notify();
      unawaited(_scheduleNotifications());
    }
  }

  void _loadSupabaseProfile() {
    if (!_supabaseAvailable) return;
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    final metadata = user.userMetadata ?? const <String, dynamic>{};
    final name =
        metadata['display_name'] as String? ??
        metadata['full_name'] as String? ??
        user.email?.split('@').first;
    if (name != null && name.trim().isNotEmpty) displayName = name.trim();
    final remoteAvatar = metadata['avatar_url'] as String?;
    if ((avatarPath == null || !File(avatarPath!).existsSync()) &&
        remoteAvatar != null) {
      avatarPath = remoteAvatar;
    }
    unawaited(_preferences.setString('displayName', displayName));
  }

  Future<String?> signIn(
    String email,
    String password, {
    required bool createAccount,
  }) async {
    authError = null;
    if (!_supabaseAvailable) {
      authError =
          'Add your Supabase URL and publishable key to enable account sign-in.';
      _notify();
      return authError;
    }
    try {
      if (createAccount) {
        final response = await Supabase.instance.client.auth.signUp(
          email: email.trim(),
          password: password,
          data: {'display_name': _nameFromEmail(email)},
        );
        if (response.session == null) {
          return 'Check your email to confirm your account, then sign in.';
        }
      } else {
        await Supabase.instance.client.auth.signInWithPassword(
          email: email.trim(),
          password: password,
        );
      }
      _guestSession = false;
      await _preferences.setBool('guestSession', false);
      _loadSupabaseProfile();
      stage = AppStage.welcome;
      _notify();
      unawaited(_scheduleNotifications());
      return null;
    } on AuthException catch (error) {
      authError = error.message;
    } catch (error) {
      authError = 'Could not connect. Check your network and try again.';
      debugPrint('Email authentication failed: $error');
    }
    _notify();
    return authError;
  }

  Future<String?> signInWithGoogle() async {
    authError = null;
    if (!_supabaseAvailable) {
      authError = 'Google sign-in needs your Supabase project configuration.';
      _notify();
      return authError;
    }
    try {
      if (Platform.isAndroid) {
        if (googleWebClientId.isEmpty) {
          authError =
              'Set GOOGLE_WEB_CLIENT_ID to enable native Google sign-in on Android.';
          _notify();
          return authError;
        }
        final google = GoogleSignIn.instance;
        if (!_googleInitialized) {
          await google.initialize(serverClientId: googleWebClientId);
          _googleInitialized = true;
        }
        final account = await google.authenticate();
        final idToken = account.authentication.idToken;
        if (idToken == null) {
          throw AuthException('Google did not return an ID token.');
        }
        await Supabase.instance.client.auth.signInWithIdToken(
          provider: OAuthProvider.google,
          idToken: idToken,
        );
        _guestSession = false;
        await _preferences.setBool('guestSession', false);
        _loadSupabaseProfile();
        stage = AppStage.welcome;
        _notify();
        unawaited(_scheduleNotifications());
        return null;
      }
      _oauthPending = true;
      await Supabase.instance.client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: authRedirectUrl,
      );
      return null;
    } on AuthException catch (error) {
      _oauthPending = false;
      authError = error.message;
    } catch (error) {
      _oauthPending = false;
      authError = 'Google sign-in could not be completed.';
      debugPrint('Google authentication failed: $error');
    }
    _notify();
    return authError;
  }

  Future<void> continueAsGuest() async {
    _guestSession = true;
    displayName = 'Weather explorer';
    await _preferences.setBool('guestSession', true);
    stage = AppStage.welcome;
    _notify();
  }

  static String _nameFromEmail(String email) {
    final local = email
        .trim()
        .split('@')
        .first
        .replaceAll(RegExp(r'[._-]+'), ' ');
    if (local.isEmpty) return 'Weather explorer';
    return local
        .split(' ')
        .map(
          (word) =>
              word.isEmpty
                  ? word
                  : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
  }

  Future<void> finishWelcome() async {
    stage = AppStage.permissions;
    _notify();
  }

  Future<void> requestLocationAccess() async {
    locationError = null;
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        locationError =
            'Location access is blocked in system settings. You can still add a city by search.';
      } else if (permission == LocationPermission.denied) {
        locationError =
            'Location was not allowed. You can still add a city by search.';
      } else {
        await useCurrentLocation();
      }
    } catch (error) {
      locationError =
          'This system has no location provider. Add a city by search instead.';
      debugPrint('Location permission request failed: $error');
    }
    _notify();
  }

  Future<void> useCurrentLocation() async {
    locationError = null;
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        locationError =
            'Turn on location services or search for a city instead.';
        _notify();
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        locationError =
            'Location access is unavailable. Search for a city instead.';
        _notify();
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 12),
        ),
      );
      final city = await weatherService.reverseGeocode(
        position.latitude,
        position.longitude,
      );
      await addLocation(city);
    } catch (error) {
      locationError = 'Could not determine your city. Search for it instead.';
      debugPrint('Current location lookup failed: $error');
    }
    _notify();
  }

  Future<void> requestNotificationAccess() async {
    try {
      if (Platform.isAndroid) {
        if (!_pushService.isReady) {
          notificationsEnabled = false;
          notificationStatus =
              'Configure Firebase to enable Android push notifications.';
        } else {
          notificationsEnabled = await _pushService.requestPermission();
          if (notificationsEnabled) {
            _fcmToken = await _pushService.token();
            await _syncPushPreferences();
          } else {
            notificationStatus = 'Push notification permission was not granted';
          }
        }
      } else {
        notificationsEnabled = true;
        notificationStatus =
            Platform.isLinux
                ? 'Fedora alerts can appear while ParcelWeather is open; scheduling stops when it closes.'
                : 'Daily forecast reminders are enabled';
      }
      await _preferences.setBool('notificationsEnabled', notificationsEnabled);
    } catch (error) {
      notificationsEnabled = false;
      notificationStatus = 'Could not enable notifications on this device';
      debugPrint('Notification permission request failed: $error');
    }
    _notify();
  }

  Future<void> _syncPushPreferences() async {
    if (!Platform.isAndroid || !_pushService.isReady || !_supabaseAvailable) {
      return;
    }
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      notificationStatus =
          'Sign in to sync Android push reminders to your account.';
      _notify();
      return;
    }
    try {
      final token = _fcmToken ?? await _pushService.token();
      if (token == null || token.isEmpty) {
        notificationStatus = 'Firebase did not provide a device token.';
        _notify();
        return;
      }
      _fcmToken = token;
      final location = primaryLocation;
      final timezoneName = await _pushService.timezoneIdentifier();
      await Supabase.instance.client.from('device_push_preferences').upsert({
        'user_id': user.id,
        'fcm_token': token,
        'enabled': notificationsEnabled && location != null,
        'notification_hour': notificationHour,
        'notification_minute': notificationMinute,
        'timezone_name': timezoneName,
        'latitude': location?.latitude,
        'longitude': location?.longitude,
        'location_name': location?.name,
      }, onConflict: 'fcm_token');
      notificationStatus =
          !notificationsEnabled
              ? 'Firebase push reminders are off'
              : location == null
              ? 'Add a location to schedule a Firebase push reminder'
              : 'Firebase push reminder set for ${_formatClock(notificationHour, notificationMinute)}';
    } catch (error) {
      notificationStatus =
          'Could not sync Firebase push settings with Supabase';
      debugPrint('FCM preference sync failed: $error');
    }
    _notify();
  }

  Future<void> _removePushRegistration() async {
    final token = _fcmToken;
    if (token != null) await _removePushToken(token);
  }

  Future<void> _removePushToken(String token) async {
    final user =
        _supabaseAvailable ? Supabase.instance.client.auth.currentUser : null;
    if (!Platform.isAndroid || user == null) return;
    try {
      await Supabase.instance.client
          .from('device_push_preferences')
          .delete()
          .eq('user_id', user.id)
          .eq('fcm_token', token);
    } catch (error) {
      debugPrint('Could not remove FCM device registration: $error');
    }
  }

  Future<void> completeOnboarding() async {
    onboardingComplete = true;
    await _preferences.setBool('onboardingComplete', true);
    stage = AppStage.dashboard;
    _notify();
    unawaited(refreshAll());
    unawaited(_scheduleNotifications());
  }

  Future<void> setDarkMode(bool value) async {
    darkMode = value;
    await _preferences.setBool('darkMode', value);
    _notify();
  }

  Future<void> setDisplayName(String value) async {
    final normalized = value.trim();
    if (normalized.isEmpty) return;
    displayName = normalized;
    await _preferences.setString('displayName', normalized);
    if (_supabaseAvailable && isAuthenticated) {
      try {
        await Supabase.instance.client.auth.updateUser(
          UserAttributes(data: {'display_name': normalized}),
        );
      } catch (error) {
        debugPrint('Profile name sync failed: $error');
      }
    }
    _notify();
  }

  Future<void> chooseAvatar() async {
    try {
      final selection = await FilePicker.platform.pickFiles(
        type: FileType.image,
      );
      final sourcePath = selection?.files.single.path;
      if (sourcePath == null) return;
      final directory = await getApplicationDocumentsDirectory();
      final profileDirectory = Directory(
        '${directory.path}${Platform.pathSeparator}profile',
      );
      await profileDirectory.create(recursive: true);
      final extension =
          sourcePath.contains('.') ? sourcePath.split('.').last : 'img';
      final destination =
          '${profileDirectory.path}${Platform.pathSeparator}avatar.$extension';
      final copied = await File(sourcePath).copy(destination);
      avatarPath = copied.path;
      await _preferences.setString('avatarPath', avatarPath!);
      _notify();
    } catch (error) {
      debugPrint('Profile picture could not be changed: $error');
    }
  }

  Future<void> setNotificationTime(int hour, int minute) async {
    notificationHour = hour;
    notificationMinute = minute;
    await _preferences.setInt('notificationHour', hour);
    await _preferences.setInt('notificationMinute', minute);
    _notify();
    unawaited(_scheduleNotifications());
  }

  Future<void> setNotificationsEnabled(bool value) async {
    if (Platform.isAndroid) {
      if (!value) {
        notificationsEnabled = false;
        await _preferences.setBool('notificationsEnabled', false);
        await _cancelNotifications();
        await _syncPushPreferences();
        notificationStatus = 'Firebase push reminders are off';
        _notify();
      } else {
        await requestNotificationAccess();
      }
      return;
    }
    notificationsEnabled = value;
    await _preferences.setBool('notificationsEnabled', value);
    if (!value) {
      await _cancelNotifications();
      notificationStatus = 'Notifications are off';
    } else {
      await requestNotificationAccess();
      await _scheduleNotifications();
    }
    _notify();
  }

  Future<void> searchLocations(String query) async {
    if (query.trim().length < 2) {
      searchResults = [];
      searching = false;
      weatherErrors.remove('search');
      _notify();
      return;
    }
    searching = true;
    weatherErrors.remove('search');
    _notify();
    try {
      searchResults = await weatherService.search(query);
    } catch (error) {
      weatherErrors['search'] = error.toString();
      searchResults = [];
    } finally {
      searching = false;
      _notify();
    }
  }

  Future<void> addLocation(WeatherLocation location) async {
    if (locations.any((item) => item.id == location.id)) {
      searchResults = [];
      return;
    }
    locations = [location, ...locations];
    searchResults = [];
    await _saveLocations();
    _notify();
    unawaited(refresh(location));
    unawaited(_scheduleNotifications());
  }

  Future<void> moveLocationToFront(WeatherLocation location) async {
    locations = [
      location,
      ...locations.where((item) => item.id != location.id),
    ];
    await _saveLocations();
    _notify();
    unawaited(_scheduleNotifications());
  }

  Future<void> removeLocation(WeatherLocation location) async {
    locations = locations.where((item) => item.id != location.id).toList();
    reports.remove(location.id);
    weatherErrors.remove(location.id);
    await _saveLocations();
    _notify();
    unawaited(_scheduleNotifications());
  }

  Future<void> _saveLocations() async {
    await _preferences.setString(
      'locations',
      jsonEncode(locations.map((location) => location.toJson()).toList()),
    );
  }

  Future<void> refresh(WeatherLocation location) async {
    if (refreshing[location.id] == true) return;
    refreshing[location.id] = true;
    weatherErrors.remove(location.id);
    _notify();
    try {
      reports[location.id] = await weatherService.forecast(location);
    } catch (error) {
      weatherErrors[location.id] = error.toString();
    } finally {
      refreshing[location.id] = false;
      _notify();
    }
    if (location.id == primaryLocation?.id && notificationsEnabled) {
      unawaited(_scheduleNotifications());
    }
  }

  Future<void> refreshAll() async {
    await Future.wait(locations.map(refresh));
  }

  Future<void> _scheduleNotifications() async {
    if (Platform.isAndroid) {
      await _syncPushPreferences();
      return;
    }
    if (!notificationsEnabled || locations.isEmpty) {
      _desktopReminderTimer?.cancel();
      await _cancelNotifications();
      notificationStatus =
          notificationsEnabled
              ? 'Add a location to schedule a reminder'
              : 'Notifications are off';
      _notify();
      return;
    }
    final report = primaryReport;
    if (report == null) return;
    if (Platform.isLinux) {
      _desktopReminderTimer?.cancel();
      final now = DateTime.now();
      final today = DateTime(
        now.year,
        now.month,
        now.day,
        notificationHour,
        notificationMinute,
      );
      final scheduled =
          today.isAfter(now) ? today : today.add(const Duration(days: 1));
      _desktopReminderTimer = Timer(
        scheduled.difference(now),
        _fireLinuxReminder,
      );
      notificationStatus =
          'Reminder set for ${_formatClock(notificationHour, notificationMinute)} while the app is open';
      _notify();
      return;
    }
    try {
      await _cancelNotifications();
      final now = DateTime.now();
      for (
        var dayIndex = 0;
        dayIndex < report.daily.length && dayIndex < 7;
        dayIndex++
      ) {
        final day = report.daily[dayIndex];
        var localTime = DateTime(
          day.date.year,
          day.date.month,
          day.date.day,
          notificationHour,
          notificationMinute,
        );
        if (localTime.isBefore(now)) continue;
        final hourly = report.hourly;
        final times = hourly['time'] as List<dynamic>? ?? [];
        var hourIndex = -1;
        var nearest = const Duration(days: 1);
        for (var index = 0; index < times.length; index++) {
          final time = DateTime.tryParse(times[index] as String);
          if (time == null ||
              time.year != day.date.year ||
              time.month != day.date.month ||
              time.day != day.date.day) {
            continue;
          }
          final difference = time.difference(localTime).abs();
          if (difference < nearest) {
            nearest = difference;
            hourIndex = index;
          }
        }
        double hourlyValue(String key, double fallback) {
          final values = hourly[key] as List<dynamic>? ?? [];
          return hourIndex >= 0 && hourIndex < values.length
              ? WeatherReport.number(values[hourIndex], fallback)
              : fallback;
        }

        final temp = hourlyValue(
          'temperature_2m',
          (day.minimum + day.maximum) / 2,
        );
        final wind = hourlyValue('wind_speed_10m', day.windMaximum);
        final code =
            hourlyValue('weather_code', day.weatherCode.toDouble()).round();
        final body =
            '${weatherGlyph(code)}  ${temp.round()}°C · H ${day.maximum.round()}° · L ${day.minimum.round()}° · Wind ${wind.round()} km/h';
        await _notifications.zonedSchedule(
          id: 700 + dayIndex,
          title: 'ParcelWeather · ${report.location.name}',
          body: body,
          scheduledDate: timezone.TZDateTime.from(localTime, timezone.UTC),
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'parcel_weather_daily',
              'Daily weather',
              channelDescription: 'Your daily local weather forecast',
              importance: Importance.high,
              priority: Priority.high,
            ),
            linux: LinuxNotificationDetails(),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: report.location.id,
        );
      }
      notificationStatus =
          'Reminders set for ${primaryLocation?.name ?? 'your location'}';
    } catch (error) {
      notificationStatus = 'Could not schedule reminders on this device';
      debugPrint('Daily notification scheduling failed: $error');
    }
    _notify();
  }

  Future<void> _fireLinuxReminder() async {
    final location = primaryLocation;
    if (!notificationsEnabled || location == null) return;
    try {
      final report = await weatherService.forecast(location);
      reports[location.id] = report;
      await _notifications.show(
        id: 700,
        title: 'ParcelWeather · ${location.name}',
        body:
            '${weatherGlyph(report.weatherCode)}  ${report.temperature.round()}°C · H ${report.maximum.round()}° · L ${report.minimum.round()}° · Wind ${report.windSpeed.round()} km/h',
        notificationDetails: const NotificationDetails(
          linux: LinuxNotificationDetails(),
        ),
        payload: location.id,
      );
      _notify();
    } catch (error) {
      notificationStatus = 'The scheduled reminder could not be delivered';
      debugPrint('Linux notification failed: $error');
      _notify();
    }
    unawaited(_scheduleNotifications());
  }

  String _formatClock(int hour, int minute) {
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;
    final suffix = hour < 12 ? 'AM' : 'PM';
    return '$displayHour:${minute.toString().padLeft(2, '0')} $suffix';
  }

  Future<void> _cancelNotifications() async {
    try {
      await _notifications.cancelAll();
    } catch (error) {
      debugPrint('Could not clear scheduled notifications: $error');
    }
  }

  Future<void> signOut() async {
    _desktopReminderTimer?.cancel();
    await _removePushRegistration();
    await _cancelNotifications();
    if (_supabaseAvailable && isAuthenticated) {
      try {
        await Supabase.instance.client.auth.signOut();
      } catch (error) {
        debugPrint('Supabase sign-out failed: $error');
      }
    }
    _guestSession = false;
    onboardingComplete = false;
    await _preferences.setBool('guestSession', false);
    await _preferences.setBool('onboardingComplete', false);
    stage = AppStage.login;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _desktopReminderTimer?.cancel();
    unawaited(_pushService.dispose());
    _authSubscription?.cancel();
    super.dispose();
  }
}
