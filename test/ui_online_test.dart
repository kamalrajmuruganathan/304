// ============================================================================
// Test d'interface Flutter (table en ligne) contre le VRAI serveur :
// bin/server.dart est lancé sur un port libre, le test crée une table, appuie
// sur « Démarrer » puis joue des donnes complètes en touchant les boutons et
// les cartes de OnlineGameScreen (3 bots côté serveur). Échoue sur toute
// exception, tout message d'erreur du serveur et tout blocage.
// ============================================================================
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game304/l10n/app_localizations.dart';
import 'package:game304/net/client.dart';
import 'package:game304/settings.dart';
import 'package:game304/ui/online_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

late Process server;
late int port;

Future<void> startServer() async {
  final sock = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  port = sock.port;
  await sock.close();
  server = await Process.start('dart', ['run', 'bin/server.dart'],
      environment: {'PORT': '$port'});
  final ready = Completer<void>();
  server.stdout.transform(utf8.decoder).listen((l) {
    if (l.contains('304 server') && !ready.isCompleted) ready.complete();
  });
  server.stderr.transform(utf8.decoder).listen(stderr.write);
  await ready.future.timeout(const Duration(seconds: 90));
}

/// Langue de l'interface pendant le test (non latine : repère tout oubli).
const lang = 'ta';

void main() {
  setUpAll(startServer);
  tearDownAll(() => server.kill());

  testWidgets(
      'en ligne (tamoul) : table créée, démarrée, 2 donnes jouées via l\'UI',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final rnd = Random(4);
    final l = lookupAppLocalizations(const Locale(lang));
    final leaks = <String>{};
    // flutter_test bloque le réseau par défaut (HttpOverrides) : ce test a
    // besoin d'une vraie connexion WebSocket vers le serveur local
    HttpOverrides.global = null;

    final c = GameClient('ws://127.0.0.1:$port/ws');
    final errors = <String>[];
    final joined = Completer<void>();
    var scored = 0;
    String? lastPhase;
    c.events.listen((m) {
      if (m['t'] == 'joined' && !joined.isCompleted) joined.complete();
      if (m['t'] == 'error') errors.add('${m['msg']}');
    });
    c.states.listen((v) {
      if (v.phase == 'scored' && lastPhase != 'scored') scored++;
      lastPhase = v.phase;
    });
    await tester.runAsync(() async {
      c.connect();
      c.create('Testeur');
    });
    // les écouteurs vivent dans la zone de test : ils ne tournent qu'aux pump()
    for (var i = 0; i < 100 && (!joined.isCompleted || c.last == null); i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    expect(c.seat, 0);

    await tester.pumpWidget(MaterialApp(
        locale: const Locale(lang),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OnlineGameScreen(client: c)));
    expect(find.text(l.shareCode(c.code!)), findsOneWidget);

    var idle = 0, cards = 0;
    var sawLastTrick = false, sawScore = false;
    while (scored < 2) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)));
      // l'horloge du test avance aussi : animations (distribution, ramassage)
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.takeException(), isNull);
      for (final e in find.byType(Text).evaluate()) {
        final s = (e.widget as Text).data ?? '';
        // aucun texte latin hors noms de jeu / joueurs / code de table
        final rest = s
            .replaceAll(RegExp(r'Partner Close Caps|Caps|AI|Testeur'), '')
            .replaceAll(c.code!, '');
        if (RegExp(r'[A-Za-z]{3,}').hasMatch(rest)) leaks.add(s);
      }
      expect(errors, isEmpty, reason: 'erreur renvoyée par le serveur');

      final v = c.last!;
      if (v.phase == 'scored' && v.lastScore != null) {
        // le résultat de la donne s'affiche (calculé par le moteur serveur)
        if (find.byKey(const ValueKey('score-card')).evaluate().isNotEmpty &&
            find.byKey(const ValueKey('deal-recap')).evaluate().isNotEmpty) {
          sawScore = true;
        }
      }
      if (v.phase == 'play' &&
          v.currentTrick.isEmpty &&
          (v.lastTrick?.length ?? 0) >= 3) {
        sawLastTrick = true;
      }

      final playable = find.byWidgetPredicate((w) =>
          w.key is ValueKey<String> &&
          (w.key as ValueKey<String>).value.startsWith('play-'));
      final buttons = find.descendant(
          of: find.byType(Wrap),
          matching: find.byWidgetPredicate(
              (w) => w is FilledButton || w is OutlinedButton));
      final cut = find.byKey(const ValueKey('cut-indicator'));
      if (cut.evaluate().isNotEmpty && rnd.nextBool()) {
        await tester.tap(cut); // coupe à l'atout posé (validée par le serveur)
        cards++;
      } else if (playable.evaluate().isNotEmpty) {
        await tester.tap(playable.at(rnd.nextInt(playable.evaluate().length)),
            warnIfMissed: false);
        cards++;
      } else if (buttons.evaluate().isNotEmpty) {
        final passe = find.descendant(of: buttons, matching: find.text(l.pass));
        await tester.tap(passe.evaluate().isNotEmpty && rnd.nextBool()
            ? passe.first
            : buttons.at(rnd.nextInt(buttons.evaluate().length)));
      } else {
        if (++idle > 400) fail('blocage (phase ${v.phase}, tour ${v.turn})');
        continue;
      }
      idle = 0;
      // laisse le temps au serveur de répondre avant le prochain geste
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(leaks, isEmpty, reason: 'textes non traduits en $lang');
    expect(cards, greaterThan(4), reason: 'des cartes jouées depuis l\'UI');
    expect(sawLastTrick, isTrue, reason: 'dernier pli affiché entre 2 plis');
    expect(sawScore, isTrue, reason: 'résultat de la donne affiché');

    // coupure réseau en pleine partie : bandeau, puis reconnexion automatique
    c.debugDropConnection();
    var sawOffline = false, back = false;
    for (var i = 0; i < 100 && !back; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
      final offline = find.byKey(const ValueKey('offline'));
      if (offline.evaluate().isNotEmpty) sawOffline = true;
      if (sawOffline && offline.evaluate().isEmpty) back = true;
    }
    expect(sawOffline, isTrue, reason: 'bandeau de reconnexion affiché');
    expect(back, isTrue, reason: 'reconnecté automatiquement');

    // chat : message envoyé depuis l'écran, relayé par le serveur, affiché
    await tester.tap(find.byKey(const ValueKey('chat-open')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('chat-input')), 'vanakkam');
    await tester.tap(find.byKey(const ValueKey('chat-send')));
    var shown = false;
    for (var i = 0; i < 50 && !shown; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
      shown = find
          .textContaining('vanakkam', findRichText: true)
          .evaluate()
          .isNotEmpty;
    }
    expect(shown, isTrue, reason: 'message de chat affiché');
    Navigator.of(tester.element(find.byKey(const ValueKey('chat-input'))))
        .pop();
    await tester.pumpAndSettle();

    // réaction rapide (2 touchers, sans clavier) : bulle traduite au-dessus
    // du joueur, chez tout le monde (le serveur relaie un code « :r:… »)
    await tester.tap(find.byKey(const ValueKey('react')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('react-wellPlayed')));
    var bubble = false;
    for (var i = 0; i < 50 && !bubble; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
      bubble = find
          .descendant(
              of: find.byKey(ValueKey('bubble-${c.seat}')),
              matching: find.text(l.rWellPlayed))
          .evaluate()
          .isNotEmpty;
    }
    expect(bubble, isTrue, reason: 'réaction affichée en tamoul');

    // inviter : pas de feuille de partage dans les tests -> lien copié
    await tester.tap(find.byKey(const ValueKey('share-table')));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.text(l.linkCopied), findsOneWidget);

    await tester.pumpWidget(const SizedBox()); // dispose -> ferme la socket
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)));
  }, timeout: const Timeout(Duration(minutes: 4)));

  testWidgets(
      'salon (cingalais) : créer une table à l\'écran, un ami la rejoint',
      (tester) async {
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    serverUrl = 'ws://127.0.0.1:$port/ws';
    final l = lookupAppLocalizations(const Locale('si'));
    await tester.pumpWidget(const MaterialApp(
        locale: Locale('si'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OnlineLobbyScreen()));
    await tester.enterText(find.byType(TextField).first, 'Kamal');
    await tester.tap(find.text(l.createTable));
    // connexion réelle : laisse passer le temps puis reconstruit l'écran
    for (var i = 0;
        i < 100 && find.byType(OnlineGameScreen).evaluate().isEmpty;
        i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(OnlineGameScreen), findsOneWidget,
        reason: 'table ouverte après « créer »');
    final host =
        tester.widget<OnlineGameScreen>(find.byType(OnlineGameScreen)).client;
    expect(host.seat, 0);
    final code = host.code!;
    expect(find.text(l.shareCode(code)), findsOneWidget);

    // un ami rejoint avec le code : il devient le partenaire (siège 2)
    final friend = GameClient('ws://127.0.0.1:$port/ws');
    late StreamSubscription<Map> sub;
    await tester.runAsync(() async {
      // écouteur créé hors de la zone de test (sinon il ne tourne qu'aux pump)
      final joined = Completer<void>();
      sub = friend.events.listen((m) {
        if (m['t'] == 'joined' && !joined.isCompleted) joined.complete();
      });
      friend
        ..connect()
        ..join(code, 'Ami');
      await joined.future.timeout(const Duration(seconds: 10));
    });
    expect(friend.seat, 2);
    // le nom de l'ami apparaît à la table de l'hôte
    for (var i = 0;
        i < 50 && find.textContaining('Ami').evaluate().isEmpty;
        i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('Ami'), findsWidgets);

    // l'hôte démarre la partie depuis l'écran
    await tester.tap(find.text(l.start));
    for (var i = 0; i < 50 && host.last?.started != true; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(host.last?.started, isTrue);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox()); // dispose -> ferme la socket
    await tester.pump(const Duration(seconds: 5)); // minuteur « réveil lent »
    await tester.runAsync(() async {
      await sub.cancel();
      friend.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('salon : rejoindre par le code à l\'écran, code inconnu refusé',
      (tester) async {
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    serverUrl = 'ws://127.0.0.1:$port/ws';
    final l = lookupAppLocalizations(const Locale('en'));
    // table créée par un autre joueur
    final other = GameClient('ws://127.0.0.1:$port/ws');
    late StreamSubscription<Map> sub;
    await tester.runAsync(() async {
      final created = Completer<void>();
      sub = other.events.listen((m) {
        if (m['t'] == 'joined' && !created.isCompleted) created.complete();
      });
      other
        ..connect()
        ..create('Hôte');
      await created.future.timeout(const Duration(seconds: 10));
    });
    final code = other.code!;

    await tester.pumpWidget(const MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OnlineLobbyScreen()));
    Future<void> settleNet() async {
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    // code inconnu : message d'erreur traduit, on reste au salon
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(1), 'ZZZZ');
    await tester.pump();
    await tester.ensureVisible(find.text(l.join));
    await tester.tap(find.text(l.join));
    await settleNet();
    expect(find.text(l.errTableNotFound), findsOneWidget);
    expect(find.byType(OnlineGameScreen), findsNothing);

    // bon code (en minuscules : mis en majuscules par l'app)
    await tester.enterText(fields.at(1), code.toLowerCase());
    await tester.pump();
    await tester.tap(find.text(l.join));
    for (var i = 0;
        i < 100 && find.byType(OnlineGameScreen).evaluate().isEmpty;
        i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    final me =
        tester.widget<OnlineGameScreen>(find.byType(OnlineGameScreen)).client;
    expect(me.code, code);
    expect(me.seat, 2, reason: 'le 2e joueur est le partenaire');
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox()); // dispose -> ferme la socket
    await tester.pump(const Duration(seconds: 5)); // minuteur « réveil lent »
    await tester.runAsync(() async {
      await sub.cancel();
      other.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
  }, timeout: const Timeout(Duration(minutes: 2)));

  /// Laisse passer le réseau réel (les écouteurs ne tournent qu'aux pump).
  Future<void> waitFor(WidgetTester tester, bool Function() ok,
      {int tries = 100}) async {
    for (var i = 0; i < tries && !ok(); i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('table publique (accueil) : partie lancée, avatar, sans prénom',
      (tester) async {
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    serverUrl = 'ws://127.0.0.1:$port/ws';
    tester.view.physicalSize = const Size(360, 640) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    playerName.value = 'Kamal';
    avatar.value = 5;
    await tester.pumpWidget(const MaterialApp(
        locale: Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OnlineLobbyScreen(autoQuick: true)));
    await waitFor(
        tester, () => find.byType(OnlineGameScreen).evaluate().isNotEmpty);
    final me =
        tester.widget<OnlineGameScreen>(find.byType(OnlineGameScreen)).client;
    await waitFor(tester, () => me.last?.started == true);
    expect(me.last!.public, isTrue);
    // table publique : pas de prénom envoyé aux inconnus (« Joueur N »)
    expect(me.last!.players[me.seat!]['name'], '');
    expect(find.textContaining('Joueur ${me.seat! + 1}'), findsWidgets);
    expect(me.last!.players[me.seat!]['avatar'], 5);
    // mon avatar à côté de mon nom
    expect(find.byIcon(kAvatars[5].$1), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    playerName.value = '';
    avatar.value = 0;
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets(
      'à deux contre les bots : table créée, invitation, ami en partenaire',
      (tester) async {
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    serverUrl = 'ws://127.0.0.1:$port/ws';
    tester.view.physicalSize = const Size(360, 640) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final l = lookupAppLocalizations(const Locale('fr'));
    await tester.pumpWidget(const MaterialApp(
        locale: Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OnlineLobbyScreen(autoCreate: true)));
    await waitFor(
        tester, () => find.byType(OnlineGameScreen).evaluate().isNotEmpty);
    final screen =
        tester.widget<OnlineGameScreen>(find.byType(OnlineGameScreen));
    expect(screen.openInvite, isTrue);
    final me = screen.client;
    await waitFor(tester, () => me.code != null && me.last != null);
    expect(me.seat, 0);
    expect(me.last!.started, isFalse); // salle d'attente
    // l'invitation s'ouvre seule (en test : lien copié)
    await waitFor(tester, () => find.text(l.linkCopied).evaluate().isNotEmpty);
    // l'ami rejoint avec le code : il est le partenaire (Nord)
    int? seat;
    await tester.runAsync(() async {
      final friend = GameClient('ws://127.0.0.1:$port/ws');
      final joined = Completer<int>();
      final sub = friend.events.listen((m) {
        if (m['t'] == 'joined' && !joined.isCompleted) {
          joined.complete((m['seat'] as num).toInt());
        }
      });
      friend
        ..connect()
        ..join(me.code!, 'Ami');
      seat = await joined.future.timeout(const Duration(seconds: 20));
      await sub.cancel();
      friend.dispose();
    });
    expect(seat, 2);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('spectateur (tamoul, 360×640) : table vue, aucune carte jouable',
      (tester) async {
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    serverUrl = 'ws://127.0.0.1:$port/ws';
    tester.view.physicalSize = const Size(360, 640) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final l = lookupAppLocalizations(const Locale(lang));
    final host = GameClient('ws://127.0.0.1:$port/ws');
    late StreamSubscription<Map> sub;
    await tester.runAsync(() async {
      final created = Completer<void>();
      sub = host.events.listen((m) {
        if (m['t'] == 'joined' && !created.isCompleted) created.complete();
      });
      host
        ..connect()
        ..create('Hôte');
      await created.future.timeout(const Duration(seconds: 10));
      host.start();
    });
    final code = host.code!;
    await tester.pumpWidget(const MaterialApp(
        locale: Locale(lang),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OnlineLobbyScreen()));
    await tester.enterText(find.byType(TextField).at(1), code);
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('watch')));
    await tester.tap(find.byKey(const ValueKey('watch')));
    await waitFor(tester,
        () => find.byKey(const ValueKey('spectating')).evaluate().isNotEmpty);
    expect(find.byKey(const ValueKey('spectating')), findsOneWidget);
    // quelques secondes de jeu des bots : jamais de carte jouable
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.takeException(), isNull);
      expect(
          find.byWidgetPredicate((w) =>
              w.key is ValueKey<String> &&
              (w.key as ValueKey<String>).value.startsWith('play-')),
          findsNothing);
    }
    expect(find.text(l.spectatingInfo), findsWidgets);
    // l'hôte voit qu'un spectateur regarde
    await waitFor(tester, () => host.last?.spectators == 1);
    expect(host.last!.spectators, 1);
    await tester.pumpWidget(const SizedBox()); // le spectateur s'en va
    await waitFor(tester, () => host.last?.spectators == 0, tries: 50);
    expect(host.last!.spectators, 0);
    await tester.pump(const Duration(seconds: 5));
    await tester.runAsync(() async {
      await sub.cancel();
      host.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
  }, timeout: const Timeout(Duration(minutes: 2)));
}
