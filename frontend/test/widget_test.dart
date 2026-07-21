// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:coffre_ui/providers/auth_provider.dart';
import 'package:coffre_ui/providers/user_provider.dart';
import 'package:coffre_ui/main.dart';
import 'package:coffre_ui/services/key_manager_service.dart';
import 'package:coffre_ui/services/auto_lock_service.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider(autoCheck: false)),
          ChangeNotifierProvider(create: (_) => UserProvider()),
          ChangeNotifierProvider(create: (_) => AutoLockService()),
          Provider(create: (_) => KeyManagerService()),
        ],
        child: const CoffreApp(),
      ),
    );

    expect(find.text('Connexion'), findsOneWidget);
  });
}
