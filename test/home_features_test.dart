// ============================================================================
// Accueil allégé, succès, dos « Trophée », avis des joueurs, partie courte,
// statistiques du tournoi.
// ============================================================================
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:game304/achievements.dart';
import 'package:game304/l10n/app_localizations.dart';
import 'package:game304/main.dart';
import 'package:game304/net/feedback.dart';
import 'package:game304/settings.dart';
import 'package:game304/tournament.dart';
import 'package:game304/ui/game_screen.dart';

import 'helpers.dart';

Future<void> resetAll() async {
  SharedPreferences.setMockInitialValues({});
  stats.value = const Stats();
  achievements.value = const {};
  cardBack.value = 'royal';
  soloSave.value = null;
  tour.value = const TourState();
}

/// Joue jusqu'à la fenêtre de résultat d'une donne (partie courte).
Future<void> playToShortResult(WidgetTester t, Random rnd) async {
  final l = lookupAppLocalizations(const Locale('fr'));
  for (var i = 0; i < 1500; i++) {
    await t.pump(const Duration(milliseconds: 350));
    expect(t.takeException(), isNull);
    if (find.byKey(const ValueKey('short-continue')).evaluate().isNotEmpty) {
      return;
    }
    final playable = find.byWidgetPredicate((w) =>
        w.key is ValueKey<String> &&
        (w.key as ValueKey<String>).value.startsWith('play-'));
    if (playable.evaluate().isNotEmpty) {
      await t.tap(playable.at(rnd.nextInt(playable.evaluate().length)),
          warnIfMissed: false);
      continue;
    }
    final passe = find.text(l.pass);
    if (passe.evaluate().isNotEmpty) {
      await t.tap(passe.first);
      continue;
    }
    final buttons = find.descendant(
        of: find.byType(Wrap),
        matching: find.byWidgetPredicate(
            (w) => w is FilledButton || w is OutlinedButton));
    if (buttons.evaluate().isNotEmpty) await t.tap(buttons.first);
  }
  fail('la donne ne se termine pas');
}

void main() {
  setUp(resetAll);

  test('succès lus dans le résultat d\'une donne', () {
    Set<String> f(Map<String, dynamic> s,
            {bool me = true,
            String? w,
            String level = 'normal',
            String mode = 'solo',
            int? daily,
            int streak = 0,
            int deals = 0,
            bool champion = false}) =>
        achievementsForDeal(
            score: s,
            takerIsMe: me,
            gameWinner: w,
            level: level,
            mode: mode,
            dailyDelta: daily,
            dailyStreak: streak,
            dealsPlayed: deals,
            champion: champion);
    final ok = {'success': true, 'tmTeam': 'NS', 'bid': 250};
    expect(f(ok), {'bid200', 'bid250'});
    expect(f(ok, me: false), isEmpty); // le partenaire était le preneur
    expect(f({'success': false, 'tmTeam': 'NS', 'bid': 250}), isEmpty);
    expect(f({'success': true, 'tmTeam': 'NS', 'bid': 190}), isEmpty);
    expect(
        f({
          'success': true,
          'pcc': true,
          'tmTeam': 'NS',
          'bid': 'Partner Close Caps'
        }),
        {'pcc'});
    expect(f({'success': true, 'bid': 160, 'capsTeam': 'NS'}), {'caps'});
    expect(f({'success': true, 'bid': 160, 'capsTeam': 'EW'}), isEmpty);
    expect(f({}, w: 'NS'), {'first_win'});
    expect(f({}, w: 'NS', level: 'hard'), {'first_win', 'hard_win'});
    expect(f({}, w: 'EW', level: 'hard'), isEmpty);
    // la donne du jour et le tournoi ne comptent pas comme « partie gagnée »
    expect(f({}, w: 'NS', mode: 'tournament'), isEmpty);
    expect(f({}, mode: 'daily', daily: 2, streak: 7), {'daily_win', 'streak7'});
    expect(f({}, mode: 'daily', daily: -1), isEmpty);
    expect(f({}, deals: 100), {'deals100'});
    expect(f({}, mode: 'tournament', champion: true), {'tour_win'});
  });

  test('succès mémorisés, une seule fois ; dos « Trophée » à 6', () async {
    expect(await unlockAchievements(['caps', 'pcc']), ['caps', 'pcc']);
    expect(await unlockAchievements(['pcc', 'online']), ['online']);
    expect(trophyUnlocked(), isFalse);
    final prefs = await SharedPreferences.getInstance();
    achievements.value = const {};
    await loadAchievements();
    expect(achievements.value.keys, containsAll(['caps', 'pcc', 'online']));
    expect(prefs.getString('ach304'), isNotNull);
    await unlockAchievements(['friend', 'deals100', 'bid200']);
    expect(trophyUnlocked(), isTrue);
    expect(kAchievements.length, 12);
  });

  test('tournoi : statistiques gardées d\'un tournoi à l\'autre', () {
    var s = const TourState();
    for (var i = 0; i < 6; i++) {
      s = s.afterDeal(14, 8, 0);
    }
    s = s.next(); // quart gagné
    expect((s.won, s.best, s.round), (1, 1, 1));
    for (var i = 0; i < 6; i++) {
      s = s.afterDeal(8, 14, 0);
    }
    s = s.restart(); // demi perdue
    expect((s.won, s.lost, s.best, s.round), (1, 1, 1, 0));
    final r = TourState.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map);
    expect((r.won, r.lost, r.best), (1, 1, 1));
    expect(matchFinished(5, 11, 11, 5), isFalse);
    expect(matchFinished(5, 12, 10, 5), isTrue);
    expect(matchFinished(2, 0, 22, 5), isTrue);
  });

  testWidgets('accueil : nouveau joueur, réglages, succès, dos « Trophée »',
      (t) async {
    t.view.physicalSize = const Size(360, 640) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final l = lookupAppLocalizations(const Locale('fr'));
    await t.pumpWidget(const Game304App(locale: Locale('fr')));
    // aucune donne jouée : « Nouveau au 304 ? » en haut
    expect(find.byKey(const ValueKey('new-player')), findsOneWidget);
    // les réglages ne sont plus sur l'accueil
    expect(find.byKey(const ValueKey('skin-nuit')), findsNothing);
    expect(find.byKey(const ValueKey('lang-ta')), findsOneWidget);
    stats.value = const Stats(played: 3);
    await t.pump();
    expect(find.byKey(const ValueKey('new-player')), findsNothing);

    // succès : écran 0/12
    final ach = find.byKey(const ValueKey('open-achievements'));
    await t.ensureVisible(ach);
    await t.pumpAndSettle();
    expect(find.text('${l.achTitle} 0/12'), findsOneWidget);
    await t.tap(ach);
    await t.pumpAndSettle();
    expect(find.text(l.achCount(0, 12)), findsOneWidget);
    expect(find.byKey(const ValueKey('ach-pcc')), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();

    // dos « Trophée » verrouillé, puis débloqué par 6 succès
    await openSettings(t);
    final trophy = find.byKey(const ValueKey('back-trophy'));
    await t.ensureVisible(trophy);
    await t.pumpAndSettle();
    expect(t.widget<ChoiceChip>(trophy).onSelected, isNull);
    await unlockAchievements(kAchievements.take(6));
    await t.pump();
    expect(t.widget<ChoiceChip>(trophy).onSelected, isNotNull);
    await t.tap(trophy);
    await t.pump();
    expect(cardBack.value, 'trophy');
    expect(cardBackDecoration().gradient, isNotNull);
    await closeSettings(t);
    expect(find.text('${l.achTitle} 6/12'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('avis : vide refusé, envoyé avec note et texte, erreur réseau',
      (t) async {
    final l = lookupAppLocalizations(const Locale('fr'));
    final sent = <Map<String, dynamic>>[];
    var fail = false;
    feedbackClient = MockClient((r) async {
      expect(r.url.path, endsWith('/rpc/g304_envoyer_avis'));
      if (fail) return http.Response('{"message":"g304:trop"}', 400);
      sent.add(jsonDecode(r.body) as Map<String, dynamic>);
      return http.Response('', 204);
    });
    addTearDown(() => feedbackClient = http.Client());
    await t.pumpWidget(const Game304App(locale: Locale('fr')));
    final open = find.byKey(const ValueKey('open-feedback'));
    await t.ensureVisible(open);
    await t.pumpAndSettle();
    await t.tap(open);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('fb-send')));
    await t.pumpAndSettle();
    expect(find.text(l.fbEmpty), findsOneWidget);
    expect(sent, isEmpty);
    // erreur du serveur : message, fenêtre gardée
    fail = true;
    await t.tap(find.byKey(const ValueKey('fb-star-4')));
    await t.tap(find.byKey(const ValueKey('fb-send')));
    await t.pumpAndSettle();
    expect(find.text(l.fbError), findsOneWidget);
    fail = false;
    await t.enterText(find.byKey(const ValueKey('fb-text')), '  Très bien  ');
    await t.tap(find.byKey(const ValueKey('fb-send')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('feedback-dialog')), findsNothing);
    expect(find.text(l.fbThanks), findsOneWidget);
    expect(sent.single['p_note'], 4);
    expect(sent.single['p_texte'], 'Très bien');
    expect(sent.single['p_langue'], 'fr');
    expect(sent.single['p_version'], kAppVersion);
  });

  testWidgets('partie courte : 5 donnes au plus, partie solo non touchée',
      (t) async {
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final l = lookupAppLocalizations(const Locale('fr'));
    await t.pumpWidget(const Game304App(locale: Locale('fr')));
    final btn = find.byKey(const ValueKey('home-short'));
    await t.ensureVisible(btn);
    await t.pumpAndSettle();
    await t.tap(btn);
    await t.pumpAndSettle();
    expect(find.byType(GameScreen), findsOneWidget);
    final rnd = Random(5);
    var finished = false;
    for (var d = 1; d <= 8 && !finished; d++) {
      await playToShortResult(t, rnd);
      final status = t.widget<Text>(find.byKey(const ValueKey('short-status')));
      finished = status.data == l.shortWon || status.data == l.shortLost;
      if (!finished) {
        expect(status.data, d < 5 ? l.shortDeal(d, 5) : l.tourExtra);
      }
      // une partie courte finie compte dans les statistiques de parties
      if (finished) {
        expect(stats.value.gamesWon + stats.value.gamesLost, 1);
        expect(find.text(l.playAgain), findsOneWidget);
      }
      await t.tap(find.byKey(const ValueKey('short-continue')));
      await t.pumpAndSettle();
    }
    expect(finished, isTrue);
    expect(soloSave.value, isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  });
}
