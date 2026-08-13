// This is a basic Flutter widget test for Synthia.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:synthia/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (MethodCall methodCall) async {
        if (methodCall.method == 'read') {
          return null;
        }
        return null;
      },
    );

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/local_auth'),
      (MethodCall methodCall) async {
        if (methodCall.method == 'isDeviceSupported' || methodCall.method == 'canCheckBiometrics') {
          return false;
        }
        return null;
      },
    );
  });

  testWidgets('Synthia Authentication and Navigation Flow Test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await tester.pump();

    // 1. Verify we are on the AuthScreen initially
    expect(find.text('SYNTHIA'), findsOneWidget);
    expect(find.text('CONNECT CORE'), findsOneWidget);
    expect(find.byType(AuthPulseLogo), findsOneWidget);
    expect(find.byType(SynthiaOrb), findsNothing);

    // 2. Try submitting empty form to trigger validation
    await tester.tap(find.text('CONNECT CORE'));
    await tester.pump();
    expect(find.text('Please enter your email'), findsOneWidget);
    expect(find.text('Please enter your password'), findsOneWidget);

    // 3. Enter wrong credentials first and verify error
    final textFields = find.byType(TextFormField);
    expect(textFields, findsNWidgets(2));
    
    await tester.enterText(textFields.first, 'user@synthia.ai');
    await tester.enterText(textFields.last, 'password123');
    
    await tester.tap(find.text('CONNECT CORE'));
    await tester.pump(); // Start simulation loading state
    
    // Advance time to let the simulated network timer trigger
    await tester.pump(const Duration(milliseconds: 1600));
    
    // Verify error is shown and we didn't log in
    expect(find.text('Invalid email or password'), findsOneWidget);
    expect(find.byType(SynthiaOrb), findsNothing);
    
    // 3b. Enter correct credentials and log in
    await tester.enterText(textFields.first, 'sania@gmail.com');
    await tester.enterText(textFields.last, 'alienated');
    
    await tester.tap(find.text('CONNECT CORE'));
    await tester.pump(); // Start simulation loading state
    
    // Advance time to let the simulated network timer trigger
    await tester.pump(const Duration(milliseconds: 1600));

    // 4. Verify we are on the Main Assistant Screen
    expect(find.text('Personality: Tech Guru'), findsOneWidget);
    expect(find.byType(SynthiaOrb), findsOneWidget);

    // 5. Navigate to Settings
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pump(const Duration(milliseconds: 300));

    // Verify Settings Screen is active
    expect(find.text('CONFIGURATION'), findsOneWidget);
    expect(find.text('Log Out'), findsOneWidget);

    // 6. Log out
    await tester.tap(find.text('Log Out'));
    await tester.pump(const Duration(milliseconds: 300));

    // 7. Verify we are back on the AuthScreen
    expect(find.text('CONNECT CORE'), findsOneWidget);
    expect(find.byType(SynthiaOrb), findsNothing);
  });
}
