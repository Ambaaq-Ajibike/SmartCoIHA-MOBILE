import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../config/api_constants.dart';
import 'api_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {
    return;
  }
}

class PushNotificationService {
  final ApiService _apiService;
  final GlobalKey<NavigatorState> navigatorKey;
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;
  bool _isTokenRefreshListenerAttached = false;

  PushNotificationService(this._apiService, this.navigatorKey);

  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      await _initializeLocalNotifications();
      await _requestPermission();

      FirebaseMessaging.onMessage.listen(_showForegroundNotification);
      FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);

      _isInitialized = true;
      debugPrint('[Push] Firebase messaging initialized.');

      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        _handleNotificationTap(initialMessage);
      }
    } catch (e) {
      debugPrint('[Push] Firebase messaging unavailable: $e');
    }
  }

  Future<void> registerDeviceToken() async {
    await initialize();
    if (!_isInitialized) return;

    try {
      final token = await _messaging.getToken();
      if (token == null || token.isEmpty) {
        debugPrint('[Push] FCM token unavailable.');
        return;
      }

      await _apiService.post(ApiConstants.deviceToken, {
        'patientId': '00000000-0000-0000-0000-000000000000',
        'deviceToken': token,
        'platform': _platform,
      });

      debugPrint('[Push] Device token registered.');

      if (!_isTokenRefreshListenerAttached) {
        _isTokenRefreshListenerAttached = true;
        _messaging.onTokenRefresh.listen((newToken) async {
          try {
            await _apiService.post(ApiConstants.deviceToken, {
              'patientId': '00000000-0000-0000-0000-000000000000',
              'deviceToken': newToken,
              'platform': _platform,
            });
            debugPrint('[Push] Refreshed device token registered.');
          } catch (e) {
            debugPrint('[Push] Failed to register refreshed token: $e');
          }
        });
      }
    } catch (e) {
      debugPrint('[Push] Failed to register device token: $e');
    }
  }

  Future<void> _initializeLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings();
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (response) {
        _navigateFromNotification(response.payload);
      },
    );

    const channel = AndroidNotificationChannel(
      'smartcoiha_notifications',
      'SmartCoIHA Notifications',
      description: 'Patient data request and consent notifications.',
      importance: Importance.high,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
  }

  Future<void> _requestPermission() async {
    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (Platform.isAndroid) {
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    }
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    final notification = message.notification;
    final title = notification?.title ?? message.data['title'] ?? 'SmartCoIHA';
    final body = notification?.body ?? message.data['body'] ?? '';

    await _localNotifications.show(
      message.hashCode,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'smartcoiha_notifications',
          'SmartCoIHA Notifications',
          channelDescription: 'Patient data request and consent notifications.',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      payload: message.data['dataRequestId'],
    );
  }

  void _handleNotificationTap(RemoteMessage message) {
    debugPrint('[Push] Notification opened: ${message.data}');
    _navigateFromNotification(message.data['dataRequestId']);
  }

  void _navigateFromNotification(String? dataRequestId) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final navigator = navigatorKey.currentState;
      if (navigator == null) return;

      navigator.pushNamed(dataRequestId == null || dataRequestId.isEmpty
          ? '/notifications'
          : '/data-requests');
    });
  }

  String get _platform {
    if (Platform.isAndroid) return 'android';
    if (Platform.isIOS) return 'ios';
    return defaultTargetPlatform.name.toLowerCase();
  }
}
