import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';

class DeepLinkService {
  final GlobalKey<NavigatorState> navigatorKey;
  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _subscription;

  DeepLinkService(this.navigatorKey);

  Future<void> initialize() async {
    try {
      final initialLink = await _appLinks.getInitialLink();
      if (initialLink != null) {
        _handleUri(initialLink);
      }

      _subscription = _appLinks.uriLinkStream.listen(
        _handleUri,
        onError: (_) {},
      );
    } catch (_) {
      // Deep links are a convenience path; failed initialization must not block app startup.
    }
  }

  void dispose() {
    _subscription?.cancel();
  }

  void _handleUri(Uri uri) {
    if (uri.scheme != 'smartcoiha' || uri.host != 'onboard') return;

    final patientId = uri.queryParameters['patientId'];
    final institutionId = uri.queryParameters['institutionId'];

    if (patientId == null ||
        patientId.trim().isEmpty ||
        institutionId == null ||
        institutionId.trim().isEmpty) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final navigator = navigatorKey.currentState;
      if (navigator == null) return;

      navigator.pushNamedAndRemoveUntil(
        '/email-verification',
        (_) => false,
        arguments: {
          'patientId': patientId,
          'institutionId': institutionId,
        },
      );
    });
  }
}
