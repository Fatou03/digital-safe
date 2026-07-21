import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'coffre_screen_protector.dart';
import 'providers/auth_provider.dart';
import 'providers/user_provider.dart';
import 'screens/dashboard_screen.dart';
import 'screens/forgot_password_screen.dart';
import 'screens/journal_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/reset_password_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/share_access_screen.dart';
import 'services/auto_lock_service.dart';
import 'services/key_manager_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Activer la protection anti-capture sur mobile (Android/iOS)
  await coffreInitScreenProtection();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => UserProvider()),
        ChangeNotifierProvider(create: (_) => AutoLockService()),
        Provider(create: (_) => KeyManagerService()),
      ],
      child: const CoffreApp(),
    ),
  );
}

class CoffreApp extends StatelessWidget {
  const CoffreApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AutoLockService>(
      builder: (context, autoLock, _) {
        return MaterialApp(
          title: 'Coffre Fort Numerique Securise',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          initialRoute: '/',
          home: ActivityDetector(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Consumer<AuthProvider>(
                  builder: (context, auth, _) {
                    if (auth.isLoading) {
                      return const Scaffold(
                        body: Center(child: CircularProgressIndicator()),
                      );
                    }
                    return auth.isAuthenticated
                        ? const DashboardScreen()
                        : const LoginScreen();
                  },
                ),
                // Overlay de verrouillage
                const LockScreenOverlay(),
              ],
            ),
          ),
          onGenerateRoute: (settings) {
        final name = settings.name;
        if (name == null) {
          return null;
        }
        final uri = Uri.tryParse(name);
        if (uri == null) {
          return null;
        }
        final routeUri = uri.fragment.isNotEmpty
            ? Uri.tryParse(
                uri.fragment.startsWith('/') ? uri.fragment : '/${uri.fragment}',
              )
            : uri;
        if (routeUri == null) {
          return null;
        }
        if (routeUri.path == '/accept-invitation') {
          final token = routeUri.queryParameters['token'];
          if (token == null || token.trim().isEmpty) {
            return MaterialPageRoute(
              builder: (_) => const Scaffold(
                body: Center(child: Text('Token manquant')),
              ),
            );
          }
          return MaterialPageRoute(
            builder: (_) => AcceptInvitationScreen(token: token),
            settings: settings,
          );
        }
        if (routeUri.path == '/reset-password') {
          final token = routeUri.queryParameters['token'];
          if (token == null || token.trim().isEmpty) {
            return MaterialPageRoute(
              builder: (_) => const Scaffold(
                body: Center(child: Text('Token manquant')),
              ),
            );
          }
          return MaterialPageRoute(
            builder: (_) => ResetPasswordScreen(token: token),
            settings: settings,
          );
        }
        if (routeUri.path == '/share') {
          final token = routeUri.queryParameters['token'];
          if (token == null || token.trim().isEmpty) {
            return MaterialPageRoute(
              builder: (_) => const Scaffold(
                body: Center(child: Text('Token manquant')),
              ),
            );
          }
          return MaterialPageRoute(
            builder: (_) => ShareAccessScreen(
              token: token,
              linkKeyBase64: routeUri.queryParameters['key'],
            ),
            settings: settings,
          );
        }
        return null;
      },
      routes: {
        '/login': (context) => const LoginScreen(),
        '/dashboard': (context) => const DashboardScreen(),
        '/register': (context) => const RegisterScreen(),
        '/forgot-password': (context) => const ForgotPasswordScreen(),
        '/journal': (context) => const JournalScreen(),
        '/settings': (context) => const SettingsScreen(),
      },
        );
      },
    );
  }
}
