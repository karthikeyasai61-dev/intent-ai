import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regain_ai/core/firebase/firebase_bootstrap.dart';
import 'package:regain_ai/main.dart';

void main() {
  testWidgets('Shows FirebaseConfigRequiredScreen when Firebase is not ready', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: RegainApp(
          bootstrap: FirebaseBootstrapResult(
            isReady: false,
            errorMessage: 'Missing google-services.json',
          ),
        ),
      ),
    );

    expect(find.text('Firebase Configuration Required'), findsOneWidget);
    expect(find.text('Missing google-services.json'), findsOneWidget);
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
