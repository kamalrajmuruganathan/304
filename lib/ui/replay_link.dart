// ============================================================================
// Partager « Revoir la donne » par un lien : la donne entière (mains, atout,
// plis) tient dans un court texte placé dans l'adresse (`?replay=…`).
// Une carte = 1 caractère ; aucun serveur, rien n'est enregistré.
// ============================================================================
import 'package:flutter/foundation.dart';

import '../engine/engine.dart';
import 'invite.dart' show kInviteBase;
import 'replay.dart';

const _suits = ['S', 'C', 'D', 'H'];
const _ranks = ['7', '8', '9', '10', 'J', 'Q', 'K', 'A'];
const _alpha = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdef'; // 32 cartes

String _c(Card c) =>
    _alpha[_suits.indexOf(c.suit) * 8 + _ranks.indexOf(c.rank)];

Card _card(String ch) {
  final i = _alpha.indexOf(ch);
  if (i < 0) throw const FormatException('carte');
  return Card(_suits[i ~/ 8], _ranks[i % 8]);
}

/// Marques d'une carte jouée : - normale, f face cachée, i atout posé,
/// b atout posé joué face cachée.
String _flag(ReplayPlay p) =>
    p.faceDown ? (p.indicator ? 'b' : 'f') : (p.indicator ? 'i' : '-');

/// Texte compact d'une donne (version 1).
String encodeReplay(DealReplay r) {
  final tricks = [
    for (final t in r.tricks)
      '${t.winner}:${t.points}:${[
        for (final p in t.cards) '${p.seat}${_c(p.card)}${_flag(p)}'
      ].join()}'
  ].join(',');
  return [
    '1',
    r.hands.map((h) => h.map(_c).join()).join('.'),
    r.indicator == null ? '' : _c(r.indicator!),
    r.trumpSuit ?? '',
    r.trumpMaker?.toString() ?? '',
    r.mutedSeat?.toString() ?? '',
    r.pcc ? 'P' : (r.bid is num ? '${r.bid}' : ''),
    tricks,
  ].join('~');
}

/// Donne lue dans un texte de [encodeReplay] ; null si le texte est abîmé.
DealReplay? decodeReplay(String s) {
  try {
    final f = s.split('~');
    if (f.length != 8 || f[0] != '1') return null;
    final hands = [
      for (final h in f[1].split('.')) [for (final ch in h.split('')) _card(ch)]
    ];
    if (hands.length != 4) return null;
    int? n(String x) => x.isEmpty ? null : int.parse(x);
    final tricks = <ReplayTrick>[];
    if (f[7].isNotEmpty) {
      for (final t in f[7].split(',')) {
        final p = t.split(':');
        if (p.length != 3 || p[2].length % 3 != 0) return null;
        final plays = [
          for (var i = 0; i < p[2].length; i += 3)
            ReplayPlay(int.parse(p[2][i]), _card(p[2][i + 1]),
                'fb'.contains(p[2][i + 2]), 'ib'.contains(p[2][i + 2]))
        ];
        tricks.add(ReplayTrick(int.parse(p[0]), int.parse(p[1]), plays));
      }
    }
    // contrôles : 32 cartes au plus, toutes différentes, sièges 0-3
    final all = [for (final h in hands) ...h, if (f[2].isNotEmpty) _card(f[2])];
    if (all.length > 32 || all.map((c) => c.key).toSet().length != all.length) {
      return null;
    }
    if (tricks.length > 8 ||
        tricks.any((t) =>
            t.winner < 0 || t.winner > 3 || t.cards.any((c) => c.seat > 3))) {
      return null;
    }
    return DealReplay(
      hands: hands,
      indicator: f[2].isEmpty ? null : _card(f[2]),
      trumpSuit: f[3].isEmpty ? null : f[3],
      trumpMaker: n(f[4]),
      mutedSeat: n(f[5]),
      bid: f[6] == 'P' ? 'Partner Close Caps' : n(f[6]),
      pcc: f[6] == 'P',
      tricks: tricks,
    );
  } catch (_) {
    return null;
  }
}

/// Lien qui ouvre la donne dans l'app web.
String replayLink(DealReplay r) {
  final base = kIsWeb ? '${Uri.base.origin}${Uri.base.path}' : kInviteBase;
  return '$base?replay=${Uri.encodeQueryComponent(encodeReplay(r))}';
}

/// Donne d'un lien `?replay=…` (sans argument : adresse de la page, web).
DealReplay? replayFromUrl([Uri? uri]) {
  if (!kIsWeb && uri == null) return null;
  final v = (uri ?? Uri.base).queryParameters['replay'];
  return v == null ? null : decodeReplay(v);
}
