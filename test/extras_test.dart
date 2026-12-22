// ============================================================================
// Donne partagée par lien, fêtes (Thai Pongal, Nouvel An), rappel quotidien,
// tutoriel guidé.
// ============================================================================
import 'dart:math';

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:game304/festival.dart';
import 'package:game304/l10n/app_localizations.dart';
import 'package:game304/main.dart';
import 'package:game304/reminder.dart';
import 'package:game304/settings.dart';
import 'package:game304/ui/game_screen.dart';
import 'package:game304/ui/replay.dart';
import 'package:game304/ui/replay_link.dart';

import 'helpers.dart';
import 'replay_test.dart' show playedDeal;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    stats.value = const Stats();
    cardBack.value = 'royal';
    festivalBacks.value = const {};
    festivalClock = () => DateTime(2026, 6, 1);
    reminderHour.value = null;
  });

  test('donne partagée : encodée puis relue à l\'identique (60 donnes)', () {
    var maxLen = 0;
    for (var seed = 0; seed < 60; seed++) {
      final r = DealReplay.fromJson(playedDeal(seed * 11).replayJson())!;
      final code = encodeReplay(r);
      maxLen = max(maxLen, replayLink(r).length);
      final b = decodeReplay(code)!;
      expect(b.trumpSuit, r.trumpSuit);
      expect(b.trumpMaker, r.trumpMaker);
      expect(b.mutedSeat, r.mutedSeat);
      expect(b.pcc, r.pcc);
      expect(b.bid, r.bid);
      expect(b.indicator?.key, r.indicator?.key);
      expect(b.tricks.length, r.tricks.length);
      for (var k = 0; k <= r.tricks.length; k++) {
        for (var s = 0; s < 4; s++) {
          expect(b.handAfter(s, k).map((c) => c.key),
              r.handAfter(s, k).map((c) => c.key));
        }
        expect(b.indicatorAfter(k), r.indicatorAfter(k));
      }
      for (var t = 0; t < r.tricks.length; t++) {
        expect(b.tricks[t].winner, r.tricks[t].winner);
        expect(b.tricks[t].points, r.tricks[t].points);
        expect([
          for (final p in b.tricks[t].cards)
            '${p.seat}${p.card.key}${p.faceDown}${p.indicator}'
        ], [
          for (final p in r.tricks[t].cards)
            '${p.seat}${p.card.key}${p.faceDown}${p.indicator}'
        ]);
      }
    }
    expect(maxLen, lessThan(400)); // lien court, partageable par message
    // lien abîmé ou trafiqué : ignoré
    for (final bad in [
      '',
      'x',
      '2~a~b~c~d~e~f~g',
      '1~AAAA.B.C.D~~~~~~',
      '1~AB~~~~~~'
    ]) {
      expect(decodeReplay(bad), isNull, reason: bad);
    }
    final r = DealReplay.fromJson(playedDeal(5).replayJson())!;
    expect(replayFromUrl(Uri.parse(replayLink(r)))!.tricks.length, 8);
    expect(
        replayFromUrl(Uri.parse('https://x.io/304/app/?table=AB12')), isNull);
  });

  testWidgets('revoir la donne : bouton « Partager », lien copié', (t) async {
    final l = lookupAppLocalizations(const Locale('fr'));
    final r = DealReplay.fromJson(playedDeal(2).replayJson())!;
    await t.pumpWidget(MaterialApp(
      locale: const Locale('fr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
          body: Builder(
              builder: (c) => TextButton(
                  onPressed: () => Navigator.of(c).push(MaterialPageRoute(
                      builder: (_) => ReplayScreen(replay: r, names: [
                            l.mSud,
                            l.seatEast,
                            l.seatNorth,
                            l.seatWest
                          ]))),
                  child: const Text('ouvrir')))),
    ));
    await t.tap(find.text('ouvrir'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('replay-share')));
    // partage puis copie : appels de plugin asynchrones
    for (var i = 0;
        i < 20 && find.text(l.replayCopied).evaluate().isEmpty;
        i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text(l.replayCopied), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  test('fêtes : dates, dos de cartes offerts et gardés', () async {
    expect(festivalOn(DateTime(2027, 1, 12)), isNull);
    expect(festivalOn(DateTime(2027, 1, 14)), 'pongal');
    expect(festivalOn(DateTime(2027, 1, 17)), 'pongal');
    expect(festivalOn(DateTime(2027, 4, 14)), 'newyear');
    expect(festivalOn(DateTime(2027, 4, 17)), isNull);
    expect(festivalBackLocked('pongal'), isTrue);
    expect(festivalBackLocked('royal'), isFalse);
    await loadFestival(now: DateTime(2027, 1, 15));
    expect(festivalBackLocked('pongal'), isFalse);
    expect(festivalBackLocked('avurudu'), isTrue);
    // gardé après la fête
    festivalBacks.value = const {};
    await loadFestival(now: DateTime(2027, 3, 1));
    expect(festivalBackLocked('pongal'), isFalse);
    cardBack.value = 'pongal';
    expect(cardBackDecoration().gradient, isNotNull);
  });

  testWidgets('fête : vœux sur l\'accueil, dos « Pongal » à choisir',
      (t) async {
    festivalClock = () => DateTime(2027, 1, 14);
    await loadFestival();
    final l = lookupAppLocalizations(const Locale('ta'));
    await t.pumpWidget(const Game304App(locale: Locale('ta')));
    expect(find.byKey(const ValueKey('festival')), findsOneWidget);
    expect(find.textContaining(l.festGift(l.backPongal)), findsOneWidget);
    await openSettings(t);
    final pongal = find.byKey(const ValueKey('back-pongal'));
    final avurudu = find.byKey(const ValueKey('back-avurudu'));
    await t.ensureVisible(pongal);
    await t.pumpAndSettle();
    expect(t.widget<ChoiceChip>(pongal).onSelected, isNotNull);
    expect(t.widget<ChoiceChip>(avurudu).onSelected, isNull);
    await t.tap(pongal);
    await t.pump();
    expect(cardBack.value, 'pongal');
  });

  test('rappel : prochaine heure, refus des notifications', () async {
    expect(nextReminder(19, DateTime(2027, 1, 5, 10)),
        DateTime(2027, 1, 5, 19).toUtc());
    expect(nextReminder(9, DateTime(2027, 1, 5, 10)),
        DateTime(2027, 1, 6, 9).toUtc());
    final calls = <DateTime?>[];
    var allow = true;
    reminderScheduler = (at, title, body) async {
      calls.add(at);
      return allow;
    };
    addTearDown(() => reminderScheduler = (a, b, c) async => true);
    expect(
        await setReminder(19, 'T', 'B', now: DateTime(2027, 1, 5, 10)), isTrue);
    expect(reminderHour.value, 19);
    expect((await SharedPreferences.getInstance()).getInt('remind304'), 19);
    expect(await setReminder(null, 'T', 'B'), isTrue);
    expect(calls.last, isNull); // annulé
    allow = false;
    expect(await setReminder(9, 'T', 'B'), isFalse);
    expect(reminderHour.value, isNull); // refusé : reste coupé
    expect((await SharedPreferences.getInstance()).getInt('remind304'), isNull);
  });

  testWidgets('réglages : rappel activé à 19 h, puis refusé', (t) async {
    final l = lookupAppLocalizations(const Locale('fr'));
    var allow = true;
    final titles = <String>[];
    reminderScheduler = (at, title, body) async {
      titles.add(title);
      return allow;
    };
    addTearDown(() => reminderScheduler = (a, b, c) async => true);
    await t.pumpWidget(const Game304App(locale: Locale('fr')));
    await openSettings(t);
    final r19 = find.byKey(const ValueKey('remind-19'));
    await t.ensureVisible(r19);
    await t.pumpAndSettle();
    await t.tap(r19);
    await t.pumpAndSettle();
    expect(reminderHour.value, 19);
    expect(titles.last, l.remindTitle);
    allow = false;
    await t.tap(find.byKey(const ValueKey('remind-9')));
    await t.pumpAndSettle();
    expect(reminderHour.value, isNull);
    expect(find.text(l.remindDenied), findsOneWidget);
  });

  testWidgets('tutoriel guidé : guide à chaque étape, fin, aucune statistique',
      (t) async {
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final l = lookupAppLocalizations(const Locale('fr'));
    await t.pumpWidget(const Game304App(locale: Locale('fr')));
    // nouveau joueur : la donne guidée est proposée sur l'accueil
    await t.tap(find.byKey(const ValueKey('new-player-guided')));
    await t.pumpAndSettle();
    expect(find.byType(GameScreen), findsOneWidget);
    final seen = <String>{};
    String coach() {
      final f = find.descendant(
          of: find.byKey(const ValueKey('coach')), matching: find.byType(Text));
      return f.evaluate().isEmpty ? '' : (t.widget<Text>(f.first).data ?? '');
    }

    final rnd = Random(1);
    var done = false;
    for (var i = 0; i < 1500 && !done; i++) {
      await t.pump(const Duration(milliseconds: 350));
      expect(t.takeException(), isNull);
      final c = coach();
      if (c.isNotEmpty) seen.add(c);
      if (find.byKey(const ValueKey('guided-done')).evaluate().isNotEmpty) {
        done = true;
        break;
      }
      // enchère conseillée : le bouton doré
      // le bouton conseillé (doré) quand il est là
      Finder? b;
      if (c == l.coachBid('180')) {
        b = find.widgetWithText(FilledButton, '180');
      } else if (c == l.coachBid2) {
        b = find.widgetWithText(FilledButton, l.pass);
      } else if (c == l.coachClosed) {
        b = find.text(l.closedGame);
      }
      if (b != null && b.evaluate().isNotEmpty) {
        await t.tap(b.first);
        continue;
      }
      final playable = find.byWidgetPredicate((w) =>
          w.key is ValueKey<String> &&
          (w.key as ValueKey<String>).value.startsWith('play-'));
      if (playable.evaluate().isNotEmpty) {
        await t.tap(playable.at(rnd.nextInt(playable.evaluate().length)),
            warnIfMissed: false);
      }
    }
    expect(done, isTrue);
    // le guide a parlé à chaque étape importante
    expect(seen, containsAll([l.coachBid('180'), l.coachTrump, l.coachClosed]));
    expect(seen.intersection({l.coachLead, l.coachFollow, l.coachFacedown}),
        isNotEmpty);
    expect(stats.value.played, 0); // le tutoriel ne compte pas
    await t.tap(find.byKey(const ValueKey('guided-play')));
    await t.pumpAndSettle();
    expect(find.byType(GameScreen), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  });
}
