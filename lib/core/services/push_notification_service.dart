import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../features/whiteboard/presentation/services/whiteboard_widget_service.dart';
import '../../supabase/supabase_access.dart';
import '../../supabase/supabase_tables.dart';
import '../constants/app_constants.dart';

@pragma('vm:entry-point')
Future<void> coupleProductFirebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // Firebase may be intentionally unconfigured in local/dev builds.
  }
  await WhiteboardWidgetService.syncFromRemotePayload(message.data);
}

enum PartnerNotificationKind {
  photoUploaded,
  whiteboardChanged,
  noteSaved,
  songSaved,
  countdownChanged,
  planCreated,
  planChanged,
  planDeleted;

  String get wireName {
    return switch (this) {
      PartnerNotificationKind.photoUploaded => 'photo_uploaded',
      PartnerNotificationKind.whiteboardChanged => 'whiteboard_changed',
      PartnerNotificationKind.noteSaved => 'note_saved',
      PartnerNotificationKind.songSaved => 'song_saved',
      PartnerNotificationKind.countdownChanged => 'countdown_changed',
      PartnerNotificationKind.planCreated => 'plan_created',
      PartnerNotificationKind.planChanged => 'plan_changed',
      PartnerNotificationKind.planDeleted => 'plan_deleted',
    };
  }
}

class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();

  static const _functionName = 'send-push-notification';
  static const _androidChannel = AndroidNotificationChannel(
    'soft_notifications',
    'Notificaciones suaves',
    description: 'Avisos privados de cambios compartidos.',
    importance: Importance.defaultImportance,
  );

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  final Map<PartnerNotificationKind, DateTime> _lastSentByKind =
      <PartnerNotificationKind, DateTime>{};

  bool _initialized = false;
  bool _firebaseReady = false;

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    _initialized = true;

    try {
      await Firebase.initializeApp();
      _firebaseReady = true;
    } catch (error) {
      debugPrint('Push desactivado: falta configurar Firebase ($error).');
      return;
    }

    await _configureLocalNotifications();
    await _requestPermission();
    await _messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
    _messaging.onTokenRefresh.listen(_registerToken);
    await registerCurrentDevice();
  }

  Future<void> registerCurrentDevice() async {
    if (!_firebaseReady || !AppEnv.hasSupabaseConfig) {
      return;
    }

    try {
      final token = await _messaging.getToken();
      if (token == null || token.trim().isEmpty) {
        return;
      }
      await _registerToken(token);
    } catch (error) {
      debugPrint('No se pudo registrar el token push: $error');
    }
  }

  Future<void> notifyPartner({
    required PartnerNotificationKind kind,
    required String title,
    required String body,
    String? route,
    Duration? cooldown,
    Map<String, String>? data,
    bool silent = false,
  }) async {
    if (!AppEnv.hasSupabaseConfig) {
      return;
    }

    var shouldSendSilently = silent;
    if (cooldown != null) {
      final previous = _lastSentByKind[kind];
      final now = DateTime.now();
      if (previous != null && now.difference(previous) < cooldown) {
        if (data == null || data.isEmpty) {
          return;
        }
        shouldSendSilently = true;
      } else {
        _lastSentByKind[kind] = now;
      }
    }

    try {
      final client = SupabaseAccess.clientOrNull;
      if (client == null) {
        return;
      }
      await SupabaseAccess.ensureUser(client);
      await client.functions.invoke(
        _functionName,
        body: <String, dynamic>{
          'type': kind.wireName,
          'title': title,
          'body': body,
          if (route != null) 'route': route,
          if (data != null) 'data': data,
          if (shouldSendSilently) 'silent': true,
        },
      );
    } catch (error) {
      debugPrint('No se pudo enviar la notificacion push: $error');
    }
  }

  Future<void> _configureLocalNotifications() async {
    const androidSettings =
        AndroidInitializationSettings('@drawable/ic_launcher');
    const darwinSettings = DarwinInitializationSettings();
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
    );

    await _localNotifications.initialize(initSettings);
    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_androidChannel);
  }

  Future<void> _requestPermission() async {
    await _messaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );
  }

  Future<void> _registerToken(String token) async {
    if (!AppEnv.hasSupabaseConfig) {
      return;
    }

    final client = SupabaseAccess.clientOrNull;
    if (client == null) {
      return;
    }

    final user = await SupabaseAccess.ensureUser(client);
    final now = DateTime.now().toUtc().toIso8601String();
    await client.from(SupabaseTables.pushDeviceTokens).upsert(
      <String, dynamic>{
        'token': token,
        'user_id': user.id,
        'platform': _platformName,
        'last_seen_at': now,
        'updated_at': now,
      },
      onConflict: 'token',
    );
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    unawaited(WhiteboardWidgetService.syncFromRemotePayload(message.data));
    await _showForegroundNotification(message);
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    if (message.data['silent'] == 'true') {
      return;
    }

    final notification = message.notification;
    final title = notification?.title ?? message.data['title'];
    final body = notification?.body ?? message.data['body'];
    if ((title == null || title.isEmpty) && (body == null || body.isEmpty)) {
      return;
    }

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'soft_notifications',
          'Notificaciones suaves',
          channelDescription: 'Avisos privados de cambios compartidos.',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
        macOS: DarwinNotificationDetails(),
      ),
      payload: message.data['route'],
    );
  }

  String get _platformName {
    if (kIsWeb) {
      return 'web';
    }
    if (Platform.isAndroid) {
      return 'android';
    }
    if (Platform.isIOS) {
      return 'ios';
    }
    if (Platform.isMacOS) {
      return 'macos';
    }
    if (Platform.isWindows) {
      return 'windows';
    }
    if (Platform.isLinux) {
      return 'linux';
    }
    return 'unknown';
  }
}
