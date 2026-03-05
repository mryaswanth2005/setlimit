// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:reel_tracker/main.dart';

void main() {
  testWidgets('App launches without errors', (WidgetTester tester) async {
    // Build the app and ensure it renders the basic scaffold or title.
    await tester.pumpWidget(const MyApp());

    // The home screen should contain the app name or a known widget.
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
