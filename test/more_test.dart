// ============================================================================
// Défi entre amis, historique, sauvegarde de la progression, accessibilité
// des cartes, musique d'ambiance.
// ============================================================================
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:game304/achievements.dart';
import 'package:game304/challenge.dart';
import 'package:game304/engine/daily_random.dart';
import 'package:game304/engine/engine.dart';
import 'package:game304/history.dart';
import 'package:game304/l10n/app_localizations.dart';
import 'package:game304/main.dart';
import 'package:game304/music.dart';
import 'package:game304/net/backup.dart';
import 'package:game304/net/ranking.dart';
import 'package:game304/settings.dart';
import 'package:game304/ui/game_screen.dart';
import 'package:game304/ui/history_screen.dart';
import 'package:game304/ui/replay.dart';
import 'package:game304/ui/replay_link.dart';

import 'helpers.dart';
import 'replay_test.dart' show playedDeal;

/// Faux serveur : inscription, profil, score du jour, sauvegarde,
/// restauration (mêmes règles que deploy/supabase/g304_sauvegarde.sql).
class FakeBackupServer {
  final players = <String, Map<String, dynamic>>{};
  final saves = <String, Map<String, dynamic>>{};
  final tries = <String, int>{};
  var _n = 0;

  Future<http.Response> handle(http.Request r) async {
    final fn = r.url.pathSegments.last;
    final a = jsonDecode(r.body) as Map<String, dynamic>;
    http.Response ok(Object? v) =>
        http.Response.bytes(utf8.encode(v == null ? '' : jsonEncode(v)), 200,
            headers: {'content-type': 'application/json; charset=utf-8'});
    switch (fn) {
      case 'g304_inscrire':
        final id = 'id${_n++}';
        players[id] = {'secret': 's$id', 'code': 'CODE${_n}X'.substring(0, 6)};
        return ok({'id': id, 'secret': 's$id', 'code': players[id]!['code']});
      case 'g304_profil':
      case 'g304_score_jour':
        return ok(null);
      case 'g304_sauver':
        final p = players[a['p_joueur']]!;
        p['cle'] ??= 'K7P2QX9M';
        saves[a['p_joueur'] as String] =
            Map<String, dynamic>.from(a['p_donnees'] as Map);
        return ok({'code': p['code'], 'cle': p['cle']});
      case 'g304_restaurer':
        final c = (a['p_code'] as String).toUpperCase();
        tries[c] = (tries[c] ?? 0) + 1;
        if (tries[c]! > 10) return ok({'erreur': 'trop'});
        final k = (a['p_cle'] as String).toUpperCase().replaceAll('-', '');
        final e = players.entries
            .where((e) => e.value['code'] == c && e.value['cle'] == k);
        if (e.isEmpty) return ok({'erreur': 'cle'});
        return ok({
          'id': e.first.key,
          'secret': e.first.value['secret'],
          'code': c,
          'cle': k,
          'donnees': saves[e.first.key],
        });
    }
    return http.Response('?', 400);
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    stats.value = const Stats();
    achievements.value = const {};
    history.value = const [];
    backupInfo.value = null;
    soloSave.value = null;
    await Ranking.forget();
  });

  test('défi : lien aller-retour, valeurs piégées, verdict, même donne', () {
    final link = challengeLink(123456, name: 'Kamal', delta: 2, points: 181);
    final c = challengeFromUrl(Uri.parse(link))!;
    expect((c.seed, c.from, c.delta, c.points), (123456, 'Kamal', 2, 181));
    // score hors bornes : ignoré ; graine invalide : pas de défi
    final bad = challengeFromUrl(
        Uri.parse('https://x.io/304/app/?defi=99&d=40&p=999&n=X'))!;
    expect((bad.seed, bad.hasScore), (99, false));
    expect(challengeFromUrl(Uri.parse('https://x.io/?defi=0')), isNull);
    expect(challengeFromUrl(Uri.parse('https://x.io/?defi=abc')), isNull);
    expect(challengeOutcome(3, 100, c), 1);
    expect(challengeOutcome(2, 200, c), 1);
    expect(challengeOutcome(2, 181, c), 0);
    expect(challengeOutcome(-1, 300, c), -1);
    // la même graine donne exactement les mêmes cartes
    final a = Engine(rng: DailyRandom(777))..newHand();
    final b = Engine(rng: DailyRandom(777))..newHand();
    for (var s = 0; s < 4; s++) {
      expect(a.hands[s].map((x) => x.key), b.hands[s].map((x) => x.key));
    }
    expect(a.dealer, b.dealer);
    final seeds = {for (var i = 0; i < 50; i++) newChallengeSeed(Random(i))};
    expect(seeds.every((x) => x >= 1), isTrue);
  });

  testWidgets('défi reçu : bannière, donne jouée, verdict, réponse, historique',
      (t) async {
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final l = lookupAppLocalizations(const Locale('fr'));
    const c = Challenge(4242, from: 'Priya', delta: 1, points: 170);
    await t.pumpWidget(MaterialApp(
      locale: const Locale('fr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const GameScreen(challenge: c),
    ));
    await t.pump();
    expect(find.byKey(const ValueKey('challenge-from')), findsOneWidget);
    final rnd = Random(2);
    for (var i = 0; i < 1500; i++) {
      await t.pump(const Duration(milliseconds: 350));
      expect(t.takeException(), isNull);
      if (find
          .byKey(const ValueKey('challenge-result'))
          .evaluate()
          .isNotEmpty) {
        break;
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
    expect(find.byKey(const ValueKey('challenge-result')), findsOneWidget);
    final verdict =
        t.widget<Text>(find.byKey(const ValueKey('challenge-verdict'))).data;
    expect([l.chWin, l.chLose('Priya'), l.chTie], contains(verdict));
    expect(find.text(l.chReply), findsOneWidget);
    // historique : une donne « défi » enregistrée, revoyable
    expect(history.value.single.mode, 'challenge');
    expect(decodeReplay(history.value.single.replay)!.tricks.length, 8);
    expect(soloSave.value, isNull); // la partie solo n'est pas touchée
    await t.tap(find.byKey(const ValueKey('challenge-share')));
    for (var i = 0; i < 20 && find.text(l.chCopied).evaluate().isEmpty; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text(l.chCopied), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('historique : 30 donnes au plus, écran, revoir une donne',
      (t) async {
    final r = DealReplay.fromJson(playedDeal(3).replayJson())!;
    for (var i = 0; i < 33; i++) {
      await addHistory(HistoryEntry(
          at: DateTime(2026, 12, 1, 10, i),
          mode: i.isEven ? 'solo' : 'tour',
          bid: 160 + 10 * (i % 3),
          success: i.isEven,
          ourBid: true,
          delta: i.isEven ? 1 : -2,
          points: 150 + i,
          replay: encodeReplay(r)));
    }
    expect(history.value.length, kHistoryMax);
    expect(history.value.first.points, 150 + 32); // la plus récente d'abord
    history.value = const [];
    await loadHistory();
    expect(history.value.length, kHistoryMax);
    final l = lookupAppLocalizations(const Locale('fr'));
    await t.pumpWidget(MaterialApp(
      locale: const Locale('fr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const HistoryScreen(),
    ));
    expect(find.textContaining(l.histSolo), findsWidgets);
    await t.tap(find.byKey(const ValueKey('history-0')));
    await t.pumpAndSettle();
    expect(find.byType(ReplayScreen), findsOneWidget);
  });

  test('sauvegarde : envoyée, restaurée ailleurs, mauvaise clé, trop d\'essais',
      () async {
    final srv = FakeBackupServer();
    Ranking.instance = Ranking(client: MockClient(srv.handle));
    final p = await SharedPreferences.getInstance();
    await p.setString(
        'stats304', jsonEncode(const Stats(played: 42, gamesWon: 3).toJson()));
    await p.setString('ach304', jsonEncode({'caps': '2026-12-20'}));
    await p.setString('back304', 'emerald');
    await p.setString('rank304', 'ne doit pas partir');
    final info = await backupNow();
    expect((info.code, info.keyShown), ('CODE1X', 'K7P2-QX9M'));
    final sent = srv.saves.values.single;
    expect(sent.keys, containsAll(['stats304', 'ach304', 'back304']));
    expect(sent.containsKey('rank304'), isFalse); // l'identité ne part pas
    // « nouveau téléphone » : tout effacé
    SharedPreferences.setMockInitialValues({});
    await Ranking.forget();
    stats.value = const Stats();
    achievements.value = const {};
    await expectLater(() => restoreBackup('code1x', 'XXXX-XXXX'),
        throwsA(isA<RankError>().having((e) => e.code, 'code', 'key')));
    await restoreBackup('code1x', 'k7p2-qx9m');
    expect(stats.value.played, 42);
    expect(achievements.value.containsKey('caps'), isTrue);
    expect(cardBack.value, 'emerald');
    expect(Ranking.me.value!.code, 'CODE1X'); // l'identité suit
    expect(backupInfo.value!.key, 'K7P2QX9M');
    for (var i = 0; i < 10; i++) {
      try {
        await restoreBackup('CODE1X', 'MAUVAISE');
      } catch (_) {}
    }
    await expectLater(() => restoreBackup('CODE1X', 'K7P2QX9M'),
        throwsA(isA<RankError>().having((e) => e.code, 'code', 'tries')));
    cardBack.value = 'royal';
    Ranking.instance = Ranking();
  });

  testWidgets('réglages : sauvegarde affichée, musique activée sans erreur',
      (t) async {
    final srv = FakeBackupServer();
    Ranking.instance = Ranking(client: MockClient(srv.handle));
    addTearDown(() => Ranking.instance = Ranking());
    final l = lookupAppLocalizations(const Locale('fr'));
    await t.pumpWidget(const Game304App(locale: Locale('fr')));
    await openSettings(t);
    final save = find.byKey(const ValueKey('bk-save'));
    await t.ensureVisible(save);
    await t.pumpAndSettle();
    expect(find.text(l.bkIntro), findsOneWidget);
    await t.tap(save);
    await t.pumpAndSettle();
    expect(find.text(l.bkCodes('CODE1X', 'K7P2-QX9M')), findsOneWidget);
    // musique : pas de lecteur audio dans les tests, aucune erreur
    final on = find.byKey(const ValueKey('music-on'));
    await t.ensureVisible(on);
    await t.pumpAndSettle();
    await t.tap(on);
    await t.pumpAndSettle();
    expect(music.value, 'on');
    expect((await SharedPreferences.getInstance()).getString('music304'), 'on');
    await t.tap(find.byKey(const ValueKey('music-off')));
    await t.pumpAndSettle();
    expect(music.value, 'off');
    expect(t.takeException(), isNull);
  });

  testWidgets('accessibilité : les cartes ont un nom pour le lecteur d\'écran',
      (t) async {
    final h = t.ensureSemantics();
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      locale: const Locale('fr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const GameScreen(guided: true),
    ));
    // animation de distribution terminée (cartes transparentes avant)
    for (var i = 0; i < 15; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    final names = find.bySemanticsLabel(RegExp(
        r'^(7|8|9|10|Valet|Dame|Roi|As) de (Pique|Trèfle|Carreau|Cœur)'));
    expect(names.evaluate().length, greaterThanOrEqualTo(4));
    h.dispose();
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  });
}
