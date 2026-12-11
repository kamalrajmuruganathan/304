// ============================================================================
// Écran « Succès » : 12 badges, obtenus ou non, et la récompense.
// ============================================================================
import 'package:flutter/material.dart';

import '../achievements.dart';
import '../l10n/app_localizations.dart';
import 'skin.dart';

/// Nom et description d'un succès dans la langue de l'appli.
(String, String) achievementText(AppLocalizations l, String id) => switch (id) {
      'first_win' => (l.ach_first_win, l.ach_first_win_d),
      'bid200' => (l.ach_bid200, l.ach_bid200_d),
      'bid250' => (l.ach_bid250, l.ach_bid250_d),
      'caps' => (l.ach_caps, l.ach_caps_d),
      'pcc' => (l.ach_pcc, l.ach_pcc_d),
      'hard_win' => (l.ach_hard_win, l.ach_hard_win_d),
      'tour_win' => (l.ach_tour_win, l.ach_tour_win_d),
      'daily_win' => (l.ach_daily_win, l.ach_daily_win_d),
      'streak7' => (l.ach_streak7, l.ach_streak7_d),
      'deals100' => (l.ach_deals100, l.ach_deals100_d),
      'friend' => (l.ach_friend, l.ach_friend_d),
      _ => (l.ach_online, l.ach_online_d),
    };

/// « 2026-12-10 » → « 10/12/2026 ».
String _date(String iso) {
  final p = iso.split('-');
  return p.length == 3 ? '${p[2]}/${p[1]}/${p[0]}' : iso;
}

class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l.achTitle)),
      body: SafeArea(
        child: ValueListenableBuilder<Map<String, String>>(
          valueListenable: achievements,
          builder: (context, have, _) => ListView(
            padding: const EdgeInsets.symmetric(vertical: 12),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(l.achCount(have.length, kAchievements.length),
                    key: const ValueKey('ach-count'),
                    style: TextStyle(
                        color: sk.accent,
                        fontSize: 17,
                        fontWeight: FontWeight.bold)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(l.achReward(kTrophyAt),
                    style: TextStyle(color: sk.dim)),
              ),
              for (final id in kAchievements)
                Builder(builder: (_) {
                  final (name, desc) = achievementText(l, id);
                  final got = have.containsKey(id);
                  return ListTile(
                    key: ValueKey('ach-$id'),
                    leading: Icon(got ? Icons.emoji_events : Icons.lock_outline,
                        color: got ? sk.accent : sk.dim),
                    title: Text(name,
                        style: TextStyle(
                            fontWeight:
                                got ? FontWeight.bold : FontWeight.normal)),
                    subtitle: Text(got ? '$desc · ${_date(have[id]!)}' : desc),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}
