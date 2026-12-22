// ============================================================================
// Traductions : cohérence des 4 fichiers ARB, aucun texte français resté en
// dur quand l'app est en anglais / tamoul / cingalais (donnes jouées via
// l'interface), mise en page sans débordement dans chaque langue, et
// sélecteur de langue de l'accueil.
// ============================================================================
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'package:game304/l10n/app_localizations.dart';
import 'package:game304/main.dart';
import 'package:game304/settings.dart';
import 'package:game304/ui/tutorial_screen.dart';
import 'package:game304/ui/invite.dart';
import 'package:game304/ui/skin.dart';

import 'ui_solo_test.dart' show playSolo;

/// Mots/expressions qui ne doivent apparaître qu'en français.
final french = RegExp(
    r"\b(Vous|Nous|Eux|Passe|Enchère|Atout|atout|Plis|Donne|preneur|partenaire|"
    r"écarté|réfléchit|Redistribuer|Garder|Jeu fermé|Jeu ouvert|Objectif|"
    r"Jetons|Rejouer|joue…|Partie)\b|À vous");

/// Textes latins autorisés dans les langues non latines.
final latinOk = RegExp(r'Partner Close Caps|Caps|PCC|AI|three-nought-four');

Map<String, dynamic> arb(String l) =>
    jsonDecode(File('lib/l10n/app_$l.arb').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  const langs = ['en', 'fr', 'ta', 'si'];

  test('les 4 ARB ont les mêmes clés et les mêmes repères', () {
    Set<String> keys(Map<String, dynamic> m) =>
        m.keys.where((k) => !k.startsWith('@')).toSet();
    final ref = arb('en');
    for (final l in langs) {
      final m = arb(l);
      expect(keys(m), keys(ref), reason: 'clés de app_$l.arb');
      for (final k in keys(ref)) {
        Set<String> ph(String s) =>
            RegExp(r'\{(\w+)\}').allMatches(s).map((x) => x[1]!).toSet();
        expect(ph(m[k] as String), ph(ref[k] as String),
            reason: 'repères de $k en $l');
        expect((m[k] as String).trim(), isNotEmpty, reason: '$k vide en $l');
      }
    }
  });

  for (final lang in ['en', 'ta', 'si']) {
    testWidgets('solo en $lang : 6 donnes, aucun texte français', (t) async {
      final leaks = <String>{};
      await playSolo(t,
          size: const Size(360, 640),
          deals: 6,
          seed: 11,
          lang: lang, onTexts: (texts) {
        for (final s in texts) {
          if (french.hasMatch(s)) leaks.add(s);
          if (lang != 'en' &&
              RegExp(r'[A-Za-z]{3,}').hasMatch(s.replaceAll(latinOk, ''))) {
            leaks.add(s);
          }
        }
      });
      expect(leaks, isEmpty, reason: 'textes non traduits en $lang');
    });
  }

  for (final lang in langs) {
    testWidgets('tutoriel en $lang : complet, traduit, se referme', (t) async {
      final l = lookupAppLocalizations(Locale(lang));
      await t.pumpWidget(Game304App(locale: Locale(lang)));
      // accueil qui défile : lien « Apprendre le 304 » du bas
      final learn = find.byKey(const ValueKey('open-learn'));
      await t.ensureVisible(learn);
      await t.pumpAndSettle();
      await t.tap(learn);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final sections = kTutorial[lang]!;
      expect(sections.length, kTutorial['fr']!.length);
      for (final (title, body) in sections) {
        // Flutter 3.50 classe parfois « hors écran » un texte pourtant affiché
        // dans la liste du tutoriel : on cherche sans ce filtre
        final f = find.text(title, skipOffstage: false);
        await t.scrollUntilVisible(f, 200);
        expect(f, findsOneWidget);
        if (lang != 'fr') {
          expect(french.hasMatch(body), isFalse, reason: body);
        }
        // valeurs exactes des cartes et du barème dans toutes les langues
        if (body.contains('304')) {
          expect(body, contains('J > 9 > A > 10 > K > Q > 8 > 7'));
        }
      }
      expect(sections.map((s) => s.$2).join(), contains('−2, −3'));
      await t.scrollUntilVisible(find.text(l.gotIt), 300);
      await t.tap(find.text(l.gotIt));
      await t.pumpAndSettle();
      expect(find.text(l.quickPlay), findsOneWidget);
    });
  }

  testWidgets('accueil : dos de cartes et tapis', (t) async {
    addTearDown(() {
      cardBack.value = 'royal';
      felt.value = 'green';
      skinCode.value = kDefaultSkin;
    });
    await t.pumpWidget(const Game304App(locale: Locale('fr')));
    await openSettings(t);
    await t.ensureVisible(find.byKey(const ValueKey('back-dark')));
    await t.tap(find.byKey(const ValueKey('back-dark')));
    // le tapis se choisit dans le thème Bois (les autres ont leur table)
    expect(find.byKey(const ValueKey('felt-violet')), findsNothing);
    await t.ensureVisible(find.byKey(const ValueKey('skin-bois')));
    await t.tap(find.byKey(const ValueKey('skin-bois')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const ValueKey('felt-violet')));
    await t.tap(find.byKey(const ValueKey('felt-violet')));
    await t.pumpAndSettle();
    expect(cardBack.value, 'dark');
    expect(feltColors, kFeltColors['violet']);
    expect(cardBackDecoration().gradient, isNotNull);
  });

  testWidgets('accueil : réglage du son', (t) async {
    addTearDown(() => sound.value = 'off');
    await t.pumpWidget(const Game304App(locale: Locale('fr')));
    await openSettings(t);
    await t.ensureVisible(find.byKey(const ValueKey('sound-on')));
    await t.tap(find.byKey(const ValueKey('sound-on')));
    await t.pumpAndSettle();
    expect(soundEnabled, isTrue);
    await t.tap(find.byKey(const ValueKey('sound-off')));
    await t.pumpAndSettle();
    expect(soundEnabled, isFalse);
  });

  testWidgets('accueil : grandes cartes, 4 couleurs, vibrations', (t) async {
    addTearDown(() {
      cardSize.value = 'normal';
      deckColors.value = 'two';
      vibrate.value = 'on';
    });
    await t.pumpWidget(const Game304App(locale: Locale('fr')));
    await openSettings(t);
    for (final k in ['size-large', 'deck-four', 'vibe-off']) {
      await t.ensureVisible(find.byKey(ValueKey(k)));
      await t.tap(find.byKey(ValueKey(k)));
      await t.pumpAndSettle();
    }
    expect(cardScale, 1.25);
    expect(
        suitColor('D', ink: Colors.black, red: Colors.red), isNot(Colors.red));
    expect(suitColor('H', ink: Colors.black, red: Colors.red), Colors.red);
    expect(vibrate.value, 'off');
  });

  test('réactions du chat traduites ; lien d\'invitation', () {
    final ta = lookupAppLocalizations(const Locale('ta'));
    expect(chatText(ta, reactionCode('thanks')), ta.rThanks);
    expect(chatText(ta, 'bonjour'), 'bonjour'); // texte libre inchangé
    expect(chatText(ta, ':r:inconnue'), ':r:inconnue');
    for (final k in kReactions) {
      expect(chatText(ta, reactionCode(k)), isNot(reactionCode(k)));
    }
    expect(inviteLink('AB12'), endsWith('/304/app/?table=AB12'));
    expect(
        tableFromUrl(Uri.parse('https://x.io/304/app/?table=ab12#/')), 'AB12');
    expect(
        tableFromUrl(Uri.parse('https://x.io/304/app/?table=toolong')), isNull);
    // appli Android ouverte par la page web (bouton « Ouvrir dans l'appli »)
    expect(tableFromUrl(Uri.parse('game304://table/ab12')), 'AB12');
    expect(tableFromUrl(Uri.parse('game304://table/')), isNull);
    expect(tableFromUrl(Uri.parse('game304://autre/AB12')), isNull);
    final intent = appIntentLink('AB12');
    expect(intent, startsWith('intent://table/AB12#Intent;'));
    expect(intent, contains('scheme=game304;'));
    expect(intent, contains('package=com.kjtech.game304;'));
    expect(intent, contains('S.browser_fallback_url=https%3A%2F%2Fgithub.com'));
    expect(intent, endsWith(';end'));
    // l'adresse que lit l'appli donne bien la table de départ
    expect(
        tableFromUrl(Uri.parse(
            intent.replaceFirst('intent:', 'game304:').split('#').first)),
        'AB12');
  });

  testWidgets('lien d\'invitation : salon ouvert, code pré-rempli', (t) async {
    await t
        .pumpWidget(const Game304App(locale: Locale('fr'), inviteCode: 'AB12'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('invited')), findsOneWidget);
    expect(find.widgetWithText(TextField, 'AB12'), findsOneWidget);
  });

  testWidgets('accueil : vitesse des bots', (t) async {
    addTearDown(() => botSpeed.value = 1);
    await t.pumpWidget(const Game304App(locale: Locale('fr')));
    await openSettings(t);
    await t.ensureVisible(find.byKey(const ValueKey('speed-0.5')));
    await t.tap(find.byKey(const ValueKey('speed-0.5')));
    await t.pumpAndSettle();
    expect(botSpeed.value, 0.5);
    expect(botDelay(600), const Duration(milliseconds: 300));
    await t.ensureVisible(find.byKey(const ValueKey('speed-1.6')));
    await t.tap(find.byKey(const ValueKey('speed-1.6')));
    await t.pumpAndSettle();
    expect(botDelay(600), const Duration(milliseconds: 960));
  });

  testWidgets('accueil : le sélecteur change la langue', (t) async {
    addTearDown(() => appLocale.value = null);
    await t.pumpWidget(const Game304App());
    for (final lang in ['ta', 'si', 'fr', 'en']) {
      // l'accueil défile : le sélecteur est sous les boutons de jeu
      await t.ensureVisible(find.byKey(ValueKey('lang-$lang')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(ValueKey('lang-$lang')));
      await t.pumpAndSettle();
      expect(find.text(lookupAppLocalizations(Locale(lang)).quickPlay),
          findsOneWidget,
          reason: 'accueil en $lang');
    }
  });
}
