// ============================================================================
// Succès (badges) : 12 objectifs, mémorisés sur l'appareil (`ach304`).
// Récompense : le dos de cartes « Trophée » à partir de [kTrophyAt] succès.
// Les conditions sont lues dans le résultat d'une donne (score du moteur) :
// aucune règle du jeu n'est recalculée ici.
// ============================================================================
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ordre d'affichage.
const kAchievements = [
  'first_win', // gagner une partie solo
  'bid200', // réussir une enchère d'au moins 200 comme preneur
  'bid250', // réussir une enchère d'au moins 250 comme preneur
  'caps', // Caps réussi par votre équipe
  'pcc', // réussir un Partner Close Caps comme preneur
  'hard_win', // gagner une partie solo contre le niveau Difficile
  'tour_win', // remporter le tournoi
  'daily_win', // gagner la donne du jour (essai officiel)
  'streak7', // donne du jour 7 jours de suite
  'deals100', // jouer 100 donnes
  'friend', // ajouter un ami au classement
  'online', // finir une donne en ligne
];

/// Succès nécessaires pour le dos « Trophée ».
const kTrophyAt = 6;
const _kPref = 'ach304';

/// Succès obtenus : identifiant → jour (AAAA-MM-JJ).
final ValueNotifier<Map<String, String>> achievements = ValueNotifier(const {});

Future<void> loadAchievements() async {
  try {
    final raw = (await SharedPreferences.getInstance()).getString(_kPref);
    if (raw == null) return;
    final m = jsonDecode(raw) as Map;
    achievements.value = {
      for (final e in m.entries)
        if (kAchievements.contains(e.key)) e.key as String: '${e.value}'
    };
  } catch (_) {}
}

/// Débloque [ids] ; renvoie ceux qui sont nouveaux (dans l'ordre d'affichage).
Future<List<String>> unlockAchievements(Iterable<String> ids,
    {DateTime? now}) async {
  final have = achievements.value;
  final fresh = [
    for (final id in kAchievements)
      if (ids.contains(id) && !have.containsKey(id)) id
  ];
  if (fresh.isEmpty) return fresh;
  final day = (now ?? DateTime.now()).toIso8601String().substring(0, 10);
  achievements.value = {...have, for (final id in fresh) id: day};
  try {
    await (await SharedPreferences.getInstance())
        .setString(_kPref, jsonEncode(achievements.value));
  } catch (_) {}
  return fresh;
}

/// Le dos « Trophée » est-il débloqué ? (nombre de succès [count])
bool trophyUnlocked([int? count]) =>
    (count ?? achievements.value.length) >= kTrophyAt;

/// Succès gagnés par une donne solo terminée.
/// [score] : `score` du moteur ; [takerIsMe] : le joueur était le preneur ;
/// [gameWinner] : 'NS'/'EW' si la partie se termine ; [level] : niveau des
/// adversaires ; [mode] : 'solo' | 'daily' | 'tournament' ;
/// [champion] : tournoi remporté ; [dailyDelta] / [dailyStreak] : donne du
/// jour officielle ; [dealsPlayed] : donnes jouées au total.
Set<String> achievementsForDeal({
  required Map<String, dynamic> score,
  required bool takerIsMe,
  String? gameWinner,
  String level = 'normal',
  String mode = 'solo',
  bool champion = false,
  int? dailyDelta,
  int dailyStreak = 0,
  int dealsPlayed = 0,
}) {
  final ok = score['success'] == true;
  final pcc = score['pcc'] == true;
  // en PCC, `bid` vaut le texte « Partner Close Caps »
  final b = score['bid'];
  final bid = b is num ? b.toInt() : 0;
  return {
    if (mode == 'solo' && gameWinner == 'NS') 'first_win',
    if (mode == 'solo' && gameWinner == 'NS' && level == 'hard') 'hard_win',
    if (takerIsMe && ok && !pcc && bid >= 200) 'bid200',
    if (takerIsMe && ok && !pcc && bid >= 250) 'bid250',
    if (takerIsMe && ok && pcc) 'pcc',
    if (score['capsTeam'] == 'NS') 'caps',
    if (champion) 'tour_win',
    if (dailyDelta != null && dailyDelta > 0) 'daily_win',
    if (dailyStreak >= 7) 'streak7',
    if (dealsPlayed >= 100) 'deals100',
  };
}
