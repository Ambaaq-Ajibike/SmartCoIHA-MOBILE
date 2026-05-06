import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'config/app_theme.dart';
import 'models/data_request.dart';
import 'providers/auth_provider.dart';
import 'providers/data_request_provider.dart';
import 'providers/notification_provider.dart';
import 'screens/auth/fingerprint_login_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/data_requests/data_requests_screen.dart';
import 'screens/data_requests/fingerprint_approval_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/notifications/notifications_screen.dart';
import 'screens/onboarding/email_verification_screen.dart';
import 'screens/onboarding/fingerprint_enrollment_screen.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/profile/profile_screen.dart';
import 'screens/settings/settings_screen.dart';
import 'screens/splash_screen.dart';
import 'services/api_service.dart';
import 'services/auth_service.dart';
import 'services/biometric_service.dart';
import 'services/deep_link_service.dart';
import 'services/push_notification_service.dart';
import 'services/storage_service.dart';

class SmartCoIHAApp extends StatefulWidget {
  const SmartCoIHAApp({super.key});

  @override
  State<SmartCoIHAApp> createState() => _SmartCoIHAAppState();
}

class _SmartCoIHAAppState extends State<SmartCoIHAApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final StorageService _storageService;
  late final ApiService _apiService;
  late final AuthService _authService;
  late final BiometricService _biometricService;
  late final DeepLinkService _deepLinkService;
  late final PushNotificationService _pushNotificationService;

  @override
  void initState() {
    super.initState();
    _storageService = StorageService();
    _apiService = ApiService(_storageService);
    _pushNotificationService =
        PushNotificationService(_apiService, _navigatorKey);
    _authService = AuthService(
      _apiService,
      _storageService,
      pushNotificationService: _pushNotificationService,
    );
    _biometricService = BiometricService(_storageService);
    _deepLinkService = DeepLinkService(_navigatorKey);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _deepLinkService.initialize();
      _pushNotificationService.initialize();
    });
  }

  @override
  void dispose() {
    _deepLinkService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<StorageService>.value(value: _storageService),
        Provider<ApiService>.value(value: _apiService),
        Provider<AuthService>.value(value: _authService),
        Provider<BiometricService>.value(value: _biometricService),
        Provider<DeepLinkService>.value(value: _deepLinkService),
        Provider<PushNotificationService>.value(value: _pushNotificationService),
        ChangeNotifierProvider(create: (_) => AuthProvider(_authService)),
        ChangeNotifierProvider(create: (_) => DataRequestProvider(_apiService)),
        ChangeNotifierProvider(create: (_) => NotificationProvider(_apiService)),
      ],
      child: MaterialApp(
        navigatorKey: _navigatorKey,
        title: 'SmartCoIHA',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.theme,
        initialRoute: '/',
        onGenerateRoute: _onGenerateRoute,
      ),
    );
  }

  Route<dynamic>? _onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case '/':
        return MaterialPageRoute(builder: (_) => const SplashScreen());

      case '/onboarding':
        final args = settings.arguments as Map<String, String>?;
        return MaterialPageRoute(
          builder: (_) => OnboardingScreen(
            patientId: args?['patientId'],
            institutionId: args?['institutionId'],
          ),
        );

      case '/email-verification':
        final args = settings.arguments as Map<String, String>;
        return MaterialPageRoute(
          builder: (_) => EmailVerificationScreen(
            patientId: args['patientId']!,
            institutionId: args['institutionId']!,
          ),
        );

      case '/fingerprint-enrollment':
        final args = settings.arguments as Map<String, String>;
        return MaterialPageRoute(
          builder: (_) =>
              FingerprintEnrollmentScreen(patientId: args['patientId']!),
        );

      case '/login':
        return MaterialPageRoute(builder: (_) => const LoginScreen());

      case '/fingerprint-login':
        return MaterialPageRoute(builder: (_) => const FingerprintLoginScreen());

      case '/home':
        return MaterialPageRoute(builder: (_) => const HomeScreen());

      case '/data-requests':
        return MaterialPageRoute(builder: (_) => const DataRequestsScreen());

      case '/fingerprint-approval':
        final request = settings.arguments as DataRequest;
        return MaterialPageRoute(
          builder: (_) => FingerprintApprovalScreen(request: request),
        );

      case '/notifications':
        return MaterialPageRoute(builder: (_) => const NotificationsScreen());

      case '/profile':
        return MaterialPageRoute(builder: (_) => const ProfileScreen());

      case '/settings':
        return MaterialPageRoute(builder: (_) => const SettingsScreen());

      default:
        return MaterialPageRoute(builder: (_) => const SplashScreen());
    }
  }
}
