import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/main.dart';

void main() {
  testWidgets('PhishGuardApp smoke test and Home Screen rendering', (WidgetTester tester) async {
    // Build the app with Riverpod scope
    await tester.pumpWidget(
      const ProviderScope(
        child: PhishGuardApp(),
      ),
    );

    // Verify app title and active shield banner
    expect(find.text('PhishGuard'), findsOneWidget);
    expect(find.text('AI Defense System Active'), findsOneWidget);

    // Verify analyze button exists
    expect(find.text('Analyze Threat Risk'), findsOneWidget);

    // Verify quick test chips are rendered
    expect(find.text('🔴 Fake SBI KYC SMS'), findsOneWidget);
  });
}
