import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'l10n/app_localizations.dart';
import 'achievements.dart';
import 'challenge.dart';
import 'daily.dart';
import 'festival.dart';
import 'history.dart';
import 'music.dart';
import 'pwa.dart';
import 'reminder.dart';
import 'net/backup.dart';
import 'net/ranking.dart';
import 'settings.dart';
import 'tournament.dart';
import 'ui/achievements_screen.dart';
import 'ui/feedback.dart';
import 'ui/game_screen.dart';
import 'ui/history_screen.dart';
import 'ui/replay.dart';
import 'ui/replay_link.dart';
import 'ui/online_screen.dart';
import 'ui/profile.dart';
import 'ui/ranking_screen.dart';
import 'ui/skin.dart';
import 'ui/invite.dart';
import 'ui/stats_screen.dart';
import 'ui/tutorial_screen.dart';

/// Langue choisie par le joueur (null = langue de l'appareil, repli anglais).
final ValueNotifier<Locale?> appLocale = ValueNotifier<Locale?>(null);
const _kLangPref = 'lang304'; // même nom que dans le prototype

/// Langues proposées, chacune écrite dans sa propre langue.
/// Polices embarquées pour les noms de langue (assets/fonts/Lang*.ttf).
const _kLangFont = <String, String>{'ta': 'LangTamil', 'si': 'LangSinhala'};

const kLanguages = <String, String>{
  'fr': 'Français',
  'en': 'English',
  'ta': 'தமிழ்',
  'si': 'සිංහල',
};

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final code = (await SharedPreferences.getInstance()).getString(_kLangPref);
    if (code != null && kLanguages.containsKey(code)) {
      appLocale.value = Locale(code);
    }
  } catch (_) {
    // préférences indisponibles : langue de l'appareil
  }
  await loadSettings();
  await loadSkin();
  await loadDaily();
  await Ranking.load();
  await loadTour();
  await loadAchievements();
  await loadFestival();
  await loadReminder();
  await loadHistory();
  await loadBackup();
  await loadMusic();
  // dos « Trophée » choisi mais plus mérité (données effacées) : repli
  if (cardBack.value == 'trophy' && !trophyUnlocked()) cardBack.value = 'royal';
  if (festivalBackLocked(cardBack.value)) cardBack.value = 'royal';
  // appli Android ouverte par un lien d'invitation (game304://table/ABCD)
  String? code;
  if (!kIsWeb) {
    try {
      final link = await AppLinks().getInitialLink();
      if (link != null) code = tableFromUrl(link);
    } catch (_) {}
  }
  runApp(Game304App(inviteCode: code));
}

Future<void> setAppLanguage(String code) async {
  appLocale.value = Locale(code);
  try {
    await (await SharedPreferences.getInstance()).setString(_kLangPref, code);
  } catch (_) {}
}

class Game304App extends StatelessWidget {
  /// [locale] force une langue (tests) ; sinon choix du joueur ou appareil.
  const Game304App({super.key, this.locale, this.inviteCode});
  final Locale? locale;

  /// Code de table d'un lien d'invitation (?table=ABCD) ; par défaut lu dans
  /// l'adresse de la page (web).
  final String? inviteCode;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: skinCode, // thème : toute l'appli suit
      builder: (context, skin, _) => ValueListenableBuilder<Locale?>(
        valueListenable: appLocale,
        builder: (context, chosen, _) => MaterialApp(
          onGenerateTitle: (ctx) => AppLocalizations.of(ctx)!.appTitle,
          debugShowCheckedModeBanner: false,
          locale: locale ?? chosen,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          // langue de l'appareil si elle est proposée, sinon anglais
          localeResolutionCallback: (device, supported) => supported.firstWhere(
              (s) => s.languageCode == device?.languageCode,
              orElse: () => const Locale('en')),
          theme: skinTheme(skinOf(skin)),
          home: HomeScreen(
              inviteCode: inviteCode ?? tableFromUrl(),
              openDaily: inviteCode == null && dailyFromUrl(),
              openReplay: inviteCode == null ? replayFromUrl() : null,
              openChallenge: inviteCode == null ? challengeFromUrl() : null),
        ),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen(
      {super.key,
      this.inviteCode,
      this.openDaily = false,
      this.openReplay,
      this.openChallenge});

  /// Défi reçu par lien (`?defi=…`) : la donne s'ouvre directement.
  final Challenge? openChallenge;
  final String? inviteCode;

  /// Donne partagée par lien (`?replay=…`) : affichée directement.
  final DealReplay? openReplay;

  /// Lien de partage de la donne du jour (`?daily=1`) : on y va directement.
  final bool openDaily;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  StreamSubscription<Uri>? _links;

  /// Musique d'ambiance : en pause quand l'appli passe en arrière-plan.
  late final AppLifecycleListener _life = AppLifecycleListener(
      onPause: pauseMusic, onHide: pauseMusic, onResume: resumeMusic);

  @override
  void initState() {
    super.initState();
    watchPwa(); // web : bouton « Installer l'appli » quand c'est possible
    _life; // écoute du cycle de vie (musique)
    resumeMusic();
    // rappel quotidien : reprogrammé à chaque ouverture (heure d'été, langue)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final l = AppLocalizations.of(context)!;
      refreshReminder(l.remindTitle, l.remindBody);
    });
    // lien d'invitation reçu pendant que l'appli est déjà ouverte
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        _links = AppLinks().uriLinkStream.listen((uri) {
          final c = tableFromUrl(uri);
          if (c == null || !mounted) return;
          Navigator.of(context).popUntil((r) => r.isFirst);
          Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => OnlineLobbyScreen(initialCode: c)));
        }, onError: (_) {});
      } catch (_) {}
    }
    if (widget.openDaily) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const GameScreen(daily: true)));
      });
    }
    // donne partagée : vue « Revoir la donne » (sièges Sud/Est/Nord/Ouest)
    final ch = widget.openChallenge;
    if (ch != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => GameScreen(challenge: ch)));
      });
    }
    final shared = widget.openReplay;
    if (shared != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final l = AppLocalizations.of(context)!;
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => ReplayScreen(
                replay: shared,
                names: [l.mSud, l.seatEast, l.seatNorth, l.seatWest])));
      });
    }
    // lien d'invitation : on arrive directement au salon, code pré-rempli
    final code = widget.inviteCode;
    if (code != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => OnlineLobbyScreen(initialCode: code)));
      });
    }
  }

  @override
  void dispose() {
    _links?.cancel();
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final current = Localizations.localeOf(context).languageCode;
    Theme.of(context); // reconstruit l'accueil quand le thème change
    return Scaffold(
      // fond du thème : halo, bandeau LED et sol quadrillé (Cristal, Nuit)…
      body: Ambiance(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // titre dans le style du thème (lueur, dorures…)
                  const SkinTitle(),
                  const SizedBox(height: 6),
                  Text('three-nought-four',
                      style: TextStyle(color: sk.dim, fontSize: 16)),
                  const SizedBox(height: 10),
                  // profil : avatar + prénom (touche : modifier)
                  const ProfileChip(),
                  ValueListenableBuilder(
                    valueListenable: stats,
                    builder: (context, st, _) => st.played == 0
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(top: 6),
                            // touche : statistiques détaillées
                            child: TextButton.icon(
                              key: const ValueKey('open-stats'),
                              onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                      builder: (_) => const StatsScreen())),
                              icon: Icon(Icons.bar_chart,
                                  size: 18, color: sk.dim),
                              label: Text(
                                  l.statsLine(st.played, st.won, st.lost),
                                  key: const ValueKey('stats'),
                                  style:
                                      TextStyle(color: sk.dim, fontSize: 13)),
                            ),
                          ),
                  ),
                  // fête (Thai Pongal, Nouvel An tamoul et cingalais) : vœux + cadeau
                  if (festivalOn() case final f?)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: SkinCard(
                        key: const ValueKey('festival'),
                        title: f == 'pongal' ? l.festPongal : l.festNewYear,
                        child: Row(children: [
                          Icon(Icons.celebration, color: sk.accent),
                          const SizedBox(width: 10),
                          Expanded(
                              child: Text(l.festGift(f == 'pongal'
                                  ? l.backPongal
                                  : l.backAvurudu))),
                        ]),
                      ),
                    ),
                  // nouveau joueur (aucune donne jouée) : apprendre d'abord
                  ValueListenableBuilder(
                    valueListenable: stats,
                    builder: (context, st, _) => st.played > 0
                        ? const SizedBox(height: 40)
                        : Padding(
                            padding: const EdgeInsets.only(top: 20, bottom: 16),
                            child: SkinCard(
                              key: const ValueKey('new-player'),
                              title: l.newPlayerTitle,
                              child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(l.newPlayerText),
                                    const SizedBox(height: 10),
                                    FilledButton.icon(
                                      key: const ValueKey('new-player-learn'),
                                      onPressed: () => Navigator.of(context)
                                          .push(MaterialPageRoute(
                                              builder: (_) =>
                                                  const TutorialScreen())),
                                      icon:
                                          const Icon(Icons.menu_book_outlined),
                                      label: Text(l.learn304),
                                    ),
                                    const SizedBox(height: 8),
                                    OutlinedButton.icon(
                                      key: const ValueKey('new-player-guided'),
                                      onPressed: () => Navigator.of(context)
                                          .push(MaterialPageRoute(
                                              builder: (_) => const GameScreen(
                                                  guided: true))),
                                      icon: const Icon(Icons.school_outlined),
                                      label: Text(l.guidedStart),
                                    ),
                                  ]),
                            ),
                          ),
                  ),
                  // partie solo interrompue (app fermée) : la reprendre
                  ValueListenableBuilder(
                    valueListenable: soloSave,
                    builder: (context, save, _) => save == null || save.fresh
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: SizedBox(
                                width: double.infinity,
                                child: FilledButton(
                                  key: const ValueKey('resume-solo'),
                                  onPressed: () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                          builder: (_) =>
                                              const GameScreen(resume: true))),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 24, vertical: 6),
                                    child: Text(
                                        '${l.resumeGame}\n${l.us} ${save.ns} · ${l.them} ${save.ew}',
                                        textAlign: TextAlign.center),
                                  ),
                                )),
                          ),
                  ),
                  // bouton principal : dégradé lumineux du thème (comme Thaayam)
                  SkinPrimaryButton(
                    key: const ValueKey('quick-play'),
                    label: l.quickPlay,
                    icon: Icons.play_arrow_rounded,
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const GameScreen())),
                  ),
                  const SizedBox(height: 12),
                  // donne du jour : la même pour tout le monde
                  ValueListenableBuilder(
                    valueListenable: daily,
                    builder: (context, d, _) {
                      final today = d.today();
                      return SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            key: const ValueKey('daily'),
                            onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const GameScreen(daily: true))),
                            icon: const Icon(Icons.today),
                            label: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Text(
                                  today == null
                                      ? '${l.dailyDeal}\n${l.dailyNew}'
                                      : '${l.dailyDeal}\n${l.dailyDone(l.dailyScore(today.delta > 0 ? '+${today.delta}' : '${today.delta}', today.points))}',
                                  textAlign: TextAlign.center),
                            ),
                          ));
                    },
                  ),
                  const SizedBox(height: 12),
                  // tournoi : 3 matchs, adversaires de plus en plus forts
                  ValueListenableBuilder(
                    valueListenable: tour,
                    builder: (context, t, _) {
                      final round =
                          [l.tourRound0, l.tourRound1, l.tourRound2][t.round];
                      final level = {
                        'easy': l.levelEasy,
                        'normal': l.normal,
                        'hard': l.levelHard
                      }[t.level]!;
                      return SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            key: const ValueKey('home-tournament'),
                            onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const GameScreen(tournament: true))),
                            icon: const Icon(Icons.emoji_events),
                            label: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Text(
                                  t.fresh
                                      ? '${l.tourTitle}\n${l.tourRules}${t.titles > 0 ? '\n${l.tourTitles(t.titles)}' : ''}'
                                      : '${l.tourTitle}\n$round · ${l.tourOpponents(level)} · ${l.us} ${t.ns} – ${l.them} ${t.ew}',
                                  textAlign: TextAlign.center),
                            ),
                          ));
                    },
                  ),
                  const SizedBox(height: 12),
                  // partie courte : 5 donnes, pour les joueurs pressés
                  SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        key: const ValueKey('home-short'),
                        onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const GameScreen(short: true))),
                        icon: const Icon(Icons.timer_outlined),
                        label: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text('${l.shortGame}\n${l.shortGameSub}',
                              textAlign: TextAlign.center),
                        ),
                      )),
                  const SizedBox(height: 4),
                  // avec d'autres joueurs : regroupés dans une carte
                  SkinCard(
                    title: l.playWithOthers,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // défi : même donne pour un ami, par lien
                          SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                key: const ValueKey('home-challenge'),
                                onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                        builder: (_) => GameScreen(
                                            challenge: Challenge(
                                                newChallengeSeed())))),
                                icon: const Icon(Icons.sports_kabaddi),
                                label: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 6),
                                  child: Text('${l.chTitle}\n${l.chSub}',
                                      textAlign: TextAlign.center),
                                ),
                              )),
                          const SizedBox(height: 12),
                          // à deux contre les bots : table privée + invitation
                          SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                key: const ValueKey('home-duo'),
                                onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                        builder: (_) => const OnlineLobbyScreen(
                                            autoCreate: true))),
                                icon: const Icon(Icons.people_alt_outlined),
                                label: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 6),
                                  child: Text('${l.duoTitle}\n${l.duoSub}',
                                      textAlign: TextAlign.center),
                                ),
                              )),
                          const SizedBox(height: 12),
                          // table publique : d'autres joueurs, sans code
                          SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                key: const ValueKey('home-public'),
                                onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                        builder: (_) => const OnlineLobbyScreen(
                                            autoQuick: true))),
                                icon: const Icon(Icons.public),
                                label: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 6),
                                  child: Text(l.publicTable,
                                      textAlign: TextAlign.center),
                                ),
                              )),
                          const SizedBox(height: 12),
                          SizedBox(
                              width: double.infinity,
                              child: OutlinedButton(
                                onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                        builder: (_) =>
                                            const OnlineLobbyScreen())),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 24, vertical: 6),
                                  child: Text(l.privateTableFriends,
                                      textAlign: TextAlign.center),
                                ),
                              )),
                          const SizedBox(height: 12),
                          // classement entre amis (Supabase, activé à la demande)
                          SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                key: const ValueKey('home-ranking'),
                                onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                        builder: (_) => const RankingScreen())),
                                icon: const Icon(Icons.emoji_events_outlined),
                                label: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 6),
                                  child: Text(l.rankTitle,
                                      textAlign: TextAlign.center),
                                ),
                              )),
                        ]),
                  ),
                  SkinCard(
                    title: l.language,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final e in kLanguages.entries)
                          ChoiceChip(
                            key: ValueKey('lang-${e.key}'),
                            label: Text(e.value,
                                style:
                                    TextStyle(fontFamily: _kLangFont[e.key])),
                            selected: current == e.key,
                            onSelected: (_) => setAppLanguage(e.key),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  // liens secondaires : apprendre, réglages, succès, avis, installer
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      TextButton.icon(
                        key: const ValueKey('open-learn'),
                        onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const TutorialScreen())),
                        icon: const Icon(Icons.menu_book_outlined),
                        label: Text(l.learn304),
                      ),
                      TextButton.icon(
                        key: const ValueKey('open-settings'),
                        onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const SettingsScreen())),
                        icon: const Icon(Icons.settings_outlined),
                        label: Text(l.settingsTitle),
                      ),
                      ValueListenableBuilder(
                        valueListenable: achievements,
                        builder: (context, ach, _) => TextButton.icon(
                          key: const ValueKey('open-achievements'),
                          onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => const AchievementsScreen())),
                          icon: const Icon(Icons.emoji_events_outlined),
                          label: Text(
                              '${l.achTitle} ${ach.length}/${kAchievements.length}'),
                        ),
                      ),
                      TextButton.icon(
                        key: const ValueKey('open-history'),
                        onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const HistoryScreen())),
                        icon: const Icon(Icons.history),
                        label: Text(l.histTitle),
                      ),
                      TextButton.icon(
                        key: const ValueKey('open-feedback'),
                        onPressed: () => showFeedbackDialog(context),
                        icon: const Icon(Icons.rate_review_outlined),
                        label: Text(l.fbTitle),
                      ),
                      // web : installer l'appli (jouable sans internet en solo)
                      ValueListenableBuilder<bool>(
                        valueListenable: pwaInstallable,
                        builder: (context, can, _) => can || pwaIosHint
                            ? TextButton.icon(
                                key: const ValueKey('install-app'),
                                onPressed: () => can
                                    ? installPwa()
                                    : showDialog<void>(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                              title: Text(l.installApp),
                                              content: Text(
                                                  '${l.installIos}\n\n${l.installInfo}'),
                                              actions: [
                                                TextButton(
                                                    onPressed: () =>
                                                        Navigator.of(ctx).pop(),
                                                    child: Text(l.close)),
                                              ],
                                            )),
                                icon: const Icon(Icons.install_mobile),
                                label: Text(l.installApp),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Réglages : apparence, niveau des adversaires, options (déplacés de
/// l'accueil pour l'alléger ; la langue reste sur l'accueil).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    Theme.of(context); // suit le thème choisi
    return Scaffold(
      appBar: AppBar(title: Text(l.settingsTitle)),
      body: Ambiance(
        child: SafeArea(
          child: ValueListenableBuilder<String>(
            valueListenable: skinCode, // tapis : seulement dans le thème Bois
            // colonne défilante : toutes les options construites d'emblée
            builder: (context, _, __) => SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // apparence : thème (comme Thaayam), dos des cartes, tapis
                  SkinCard(
                    title: l.appearance,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _SkinPicker(),
                          const SizedBox(height: 14),
                          _OptionRow(
                              label: l.cardBack,
                              notifier: cardBack,
                              options: {
                                'royal': l.royal,
                                'classic': l.classic,
                                'dark': l.dark,
                                'emerald': l.backEmerald,
                                'ruby': l.backRuby,
                                'peacock': l.backPeacock,
                                'trophy': l.backTrophy,
                                'pongal': l.backPongal,
                                'avurudu': l.backAvurudu,
                              },
                              onSelect: setCardBack,
                              lockKind: 'back',
                              keyPrefix: 'back'),
                          // le tapis ne compte que dans le thème Bois (les autres
                          // thèmes ont leur propre table)
                          if (skinCode.value == 'bois') ...[
                            const SizedBox(height: 14),
                            _OptionRow(
                                label: l.tableFelt,
                                notifier: felt,
                                options: {
                                  'green': l.green,
                                  'blue': l.blue,
                                  'violet': l.violet,
                                  'crimson': l.feltCrimson,
                                  'midnight': l.feltMidnight,
                                  'sand': l.feltSand,
                                },
                                onSelect: setFelt,
                                lockKind: 'felt',
                                keyPrefix: 'felt'),
                          ],
                        ]),
                  ),
                  SkinCard(
                    title: l.botLevel,
                    child: _OptionRow(
                        label: null,
                        notifier: botLevel,
                        options: {
                          'easy': l.levelEasy,
                          'normal': l.normal,
                          'hard': l.levelHard
                        },
                        onSelect: setBotLevel,
                        keyPrefix: 'level'),
                  ),
                  SkinCard(
                    title: l.options,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _OptionRow(
                              label: l.cardSize,
                              notifier: cardSize,
                              options: {'normal': l.normal, 'large': l.large},
                              onSelect: setCardSize,
                              keyPrefix: 'size'),
                          const SizedBox(height: 14),
                          _OptionRow(
                              label: l.deckColors,
                              notifier: deckColors,
                              options: {
                                'two': l.twoColors,
                                'four': l.fourColors
                              },
                              onSelect: setDeckColors,
                              keyPrefix: 'deck'),
                          const SizedBox(height: 14),
                          _OptionRow(
                              label: l.vibration,
                              notifier: vibrate,
                              options: {'on': l.on, 'off': l.off},
                              onSelect: setVibrate,
                              keyPrefix: 'vibe'),
                          const SizedBox(height: 14),
                          _OptionRow(
                              label: l.sound,
                              notifier: sound,
                              options: {'on': l.on, 'off': l.off},
                              onSelect: setSound,
                              keyPrefix: 'sound'),
                          const SizedBox(height: 14),
                          _OptionRow(
                              label: l.musicLabel,
                              notifier: music,
                              options: {'on': l.on, 'off': l.off},
                              onSelect: setMusic,
                              keyPrefix: 'music'),
                          // rappel quotidien (Android, iPhone ; pas sur le web)
                          if (reminderSupported) ...[
                            const SizedBox(height: 14),
                            const _ReminderRow(),
                          ],
                          const SizedBox(height: 14),
                          Text(l.speed,
                              style: TextStyle(color: sk.dim, fontSize: 13)),
                          const SizedBox(height: 8),
                          ValueListenableBuilder<double>(
                            valueListenable: botSpeed,
                            builder: (context, speed, _) => Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final (v, label) in [
                                  (1.6, l.slow),
                                  (1.0, l.normal),
                                  (0.5, l.fast),
                                ])
                                  ChoiceChip(
                                    key: ValueKey('speed-$v'),
                                    label: Text(label),
                                    selected: speed == v,
                                    onSelected: (_) => setBotSpeed(v),
                                  ),
                              ],
                            ),
                          ),
                        ]),
                  ),
                  // sauvegarde de la progression (récupérable sur un autre téléphone)
                  const _BackupCard(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Carte « Sauvegarde de la progression » des réglages.
class _BackupCard extends StatefulWidget {
  const _BackupCard();
  @override
  State<_BackupCard> createState() => _BackupCardState();
}

class _BackupCardState extends State<_BackupCard> {
  bool _busy = false;

  String _err(AppLocalizations l, Object e) => switch (e) {
        RankError(code: 'key') => l.bkErrKey,
        RankError(code: 'tries') => l.bkErrTries,
        RankError(code: 'empty') => l.bkErrEmpty,
        RankError(code: 'network') => l.rankErrNetwork,
        _ => l.rankErrOther,
      };

  Future<void> _save() async {
    final l = AppLocalizations.of(context)!;
    final m = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await backupNow();
      m.showSnackBar(SnackBar(content: Text(l.bkSaved)));
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text(_err(l, e))));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _restore() async {
    final l = AppLocalizations.of(context)!;
    final code = TextEditingController(), key = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.bkRestore),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(l.bkRestoreWarn, style: TextStyle(color: sk.dim)),
          TextField(
              key: const ValueKey('bk-code'),
              controller: code,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(labelText: l.bkCodeHint)),
          TextField(
              key: const ValueKey('bk-key'),
              controller: key,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(labelText: l.bkKeyHint)),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l.cancel)),
          FilledButton(
              key: const ValueKey('bk-restore-ok'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l.bkRestoreOk)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final m = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await restoreBackup(code.text.trim(), key.text.trim());
      m.showSnackBar(SnackBar(content: Text(l.bkRestored)));
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text(_err(l, e))));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final loc = MaterialLocalizations.of(context);
    return SkinCard(
      key: const ValueKey('backup-card'),
      title: l.bkTitle,
      child: ValueListenableBuilder<BackupInfo?>(
        valueListenable: backupInfo,
        builder: (context, b, _) =>
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (b == null)
            Text(l.bkIntro)
          else ...[
            SelectableText(l.bkCodes(b.code, b.keyShown),
                key: const ValueKey('bk-codes'),
                style:
                    TextStyle(color: sk.accent, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(l.bkNote, style: TextStyle(color: sk.dim, fontSize: 13)),
            const SizedBox(height: 4),
            Text(
                l.bkLast(
                    '${loc.formatShortDate(b.at)} ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(b.at))}'),
                style: TextStyle(color: sk.dim, fontSize: 12)),
          ],
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton(
                key: const ValueKey('bk-save'),
                onPressed: _busy ? null : _save,
                child: Text(b == null ? l.bkSave : l.bkSaveNow)),
            OutlinedButton(
                key: const ValueKey('bk-restore'),
                onPressed: _busy ? null : _restore,
                child: Text(l.bkRestore)),
          ]),
        ]),
      ),
    );
  }
}

/// Réglage du rappel de la donne du jour : Non / 9 h / 13 h / 19 h.
class _ReminderRow extends StatelessWidget {
  const _ReminderRow();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    Future<void> pick(int? h) async {
      final messenger = ScaffoldMessenger.of(context);
      final ok = await setReminder(h, l.remindTitle, l.remindBody);
      if (!ok) messenger.showSnackBar(SnackBar(content: Text(l.remindDenied)));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(l.remindLabel, style: TextStyle(color: sk.dim, fontSize: 13)),
      const SizedBox(height: 8),
      ValueListenableBuilder<int?>(
        valueListenable: reminderHour,
        builder: (context, h, _) => Wrap(spacing: 8, runSpacing: 8, children: [
          ChoiceChip(
              key: const ValueKey('remind-off'),
              label: Text(l.off),
              selected: h == null,
              onSelected: (_) => pick(null)),
          for (final x in kReminderHours)
            ChoiceChip(
                key: ValueKey('remind-$x'),
                label: Text(l.remindAt(x)),
                selected: h == x,
                onSelected: (_) => pick(x)),
        ]),
      ),
    ]);
  }
}

/// Choix du thème (comme Thaayam) : 4 boutons avec icône.
class _SkinPicker extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    Theme.of(context); // suit le thème choisi
    final names = {
      'cristal': l.themeCristal,
      'temple': l.themeTemple,
      'nuit': l.themeNuit,
      'bois': l.themeBois,
    };
    final s = sk;
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 3.4,
      children: [
        for (final code in kSkins)
          Builder(builder: (context) {
            final on = skinCode.value == code;
            return Material(
              color: Colors.transparent,
              child: InkWell(
                key: ValueKey('skin-$code'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => setSkin(code),
                child: Ink(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: on ? s.accent : s.line),
                    color: on ? null : s.surface.withValues(alpha: 0.6),
                    gradient: on
                        ? LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [s.accent, s.accent2])
                        : null,
                    boxShadow: on ? s.shadow(blur: 14, opacity: 0.4) : null,
                  ),
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(skinIcon(code),
                            size: 18, color: on ? s.onAccent : s.accent),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(names[code]!,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: on ? s.onAccent : s.text)),
                        ),
                      ]),
                ),
              ),
            );
          }),
      ],
    );
  }
}

/// Ligne de réglage à choix unique (dos de cartes, tapis).
class _OptionRow extends StatelessWidget {
  const _OptionRow(
      {required this.label,
      required this.notifier,
      required this.options,
      required this.onSelect,
      required this.keyPrefix,
      this.lockKind});
  final String? label;

  /// 'back' / 'felt' : certains choix se débloquent en gagnant des parties.
  final String? lockKind;
  final ValueNotifier<String> notifier;
  final Map<String, String> options;
  final Future<void> Function(String) onSelect;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (label != null) ...[
            Text(label!, style: TextStyle(color: sk.dim, fontSize: 13)),
            const SizedBox(height: 8),
          ],
          ValueListenableBuilder<String>(
            valueListenable: notifier,
            builder: (context, v, _) => ValueListenableBuilder(
              valueListenable: stats, // parties gagnées : déverrouillages
              builder: (context, st, _) => ValueListenableBuilder(
                valueListenable: achievements, // dos « Trophée »
                builder: (context, ach, _) => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final e in options.entries)
                      if (lockKind == 'back' && festivalBackLocked(e.key))
                        // dos de fête : offert pendant la fête
                        Tooltip(
                          message: e.key == 'pongal'
                              ? AppLocalizations.of(context)!.festHintPongal
                              : AppLocalizations.of(context)!.festHintNewYear,
                          triggerMode: TooltipTriggerMode.tap,
                          child: ChoiceChip(
                            key: ValueKey('$keyPrefix-${e.key}'),
                            avatar: const Icon(Icons.lock, size: 16),
                            label: Text(e.value),
                            selected: false,
                            onSelected: null,
                          ),
                        )
                      else if (lockKind == 'back' &&
                          e.key == 'trophy' &&
                          !trophyUnlocked(ach.length))
                        Tooltip(
                          message: AppLocalizations.of(context)!
                              .trophyHint(kTrophyAt),
                          triggerMode: TooltipTriggerMode.tap,
                          child: ChoiceChip(
                            key: ValueKey('$keyPrefix-${e.key}'),
                            avatar: const Icon(Icons.lock, size: 16),
                            label: Text(e.value),
                            selected: false,
                            onSelected: null,
                          ),
                        )
                      else if (lockKind != null &&
                          winsToUnlock(lockKind!, e.key, st.gamesWon) > 0)
                        // verrouillé : cadenas + nombre de parties à gagner
                        Tooltip(
                          message: AppLocalizations.of(context)!
                              .unlockHint(kUnlockWins['$lockKind:${e.key}']!),
                          triggerMode: TooltipTriggerMode.tap,
                          child: ChoiceChip(
                            key: ValueKey('$keyPrefix-${e.key}'),
                            avatar: const Icon(Icons.lock, size: 16),
                            label: Text(e.value),
                            selected: false,
                            onSelected: null,
                          ),
                        )
                      else
                        ChoiceChip(
                          key: ValueKey('$keyPrefix-${e.key}'),
                          label: Text(e.value),
                          selected: v == e.key,
                          onSelected: (_) => onSelect(e.key),
                        ),
                  ],
                ),
              ),
            ),
          ),
        ]);
  }
}
