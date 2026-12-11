// Outils communs aux tests d'interface.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ouvre l'écran Réglages depuis l'accueil (apparence, niveau, options).
Future<void> openSettings(WidgetTester t) async {
  final b = find.byKey(const ValueKey('open-settings'));
  await t.ensureVisible(b);
  await t.pumpAndSettle();
  await t.tap(b);
  await t.pumpAndSettle();
}

/// Revient à l'accueil depuis l'écran Réglages.
Future<void> closeSettings(WidgetTester t) async {
  await t.tap(find.byType(BackButton));
  await t.pumpAndSettle();
}
