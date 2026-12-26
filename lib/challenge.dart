// ============================================================================
// Défi entre amis : une donne (graine du générateur de la donne du jour,
// identique sur téléphone et sur le web) que l'on joue puis que l'on envoie
// par lien avec son score ; l'ami reçoit exactement les mêmes cartes et
// compare. Aucun serveur : tout est dans le lien
//   …/304/app/?defi=GRAINE&d=JETONS&p=POINTS&n=PRÉNOM
// ============================================================================
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'settings.dart' show cleanName;
import 'ui/invite.dart' show kInviteBase;

@immutable
class Challenge {
  final int seed;

  /// Score de celui qui défie (null : défi lancé, pas encore joué).
  final String? from;
  final int? delta, points;
  const Challenge(this.seed, {this.from, this.delta, this.points});

  bool get hasScore => delta != null && points != null;
}

/// Graine d'un nouveau défi (jamais 0).
int newChallengeSeed([Random? r]) => 1 + (r ?? Random()).nextInt(0x7FFFFFFE);

/// Lien d'un défi joué : la donne + le score de [name].
String challengeLink(int seed,
    {required String name, required int delta, required int points}) {
  final base = kIsWeb ? '${Uri.base.origin}${Uri.base.path}' : kInviteBase;
  final n = cleanName(name);
  return Uri.parse(base).replace(queryParameters: {
    'defi': '$seed',
    'd': '$delta',
    'p': '$points',
    if (n.isNotEmpty) 'n': n,
  }).toString();
}

/// Défi d'un lien `?defi=…` (sans argument : adresse de la page, web).
/// Valeurs hors bornes : score ignoré ; graine invalide : null.
Challenge? challengeFromUrl([Uri? uri]) {
  if (!kIsWeb && uri == null) return null;
  final q = (uri ?? Uri.base).queryParameters;
  final seed = int.tryParse(q['defi'] ?? '');
  if (seed == null || seed < 1 || seed > 0x7FFFFFFF) return null;
  final d = int.tryParse(q['d'] ?? '');
  final p = int.tryParse(q['p'] ?? '');
  final ok = d != null && d >= -7 && d <= 5 && p != null && p >= 0 && p <= 304;
  final n = cleanName(q['n'] ?? '');
  return Challenge(seed,
      from: ok ? n : null, delta: ok ? d : null, points: ok ? p : null);
}

/// Résultat du défi pour le joueur : 1 gagné, 0 égalité, -1 perdu
/// (jetons d'abord, puis points).
int challengeOutcome(int myDelta, int myPoints, Challenge c) {
  if (!c.hasScore) return 0;
  if (myDelta != c.delta) return myDelta > c.delta! ? 1 : -1;
  if (myPoints != c.points) return myPoints > c.points! ? 1 : -1;
  return 0;
}
