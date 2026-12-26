// ============================================================================
// Historique des dernières donnes jouées (30 au plus, `hist304`) : date, mode,
// enchère, réussite, jetons et points de votre équipe, et la donne complète
// (texte compact de ui/replay_link.dart) pour la revoir.
// ============================================================================
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const kHistoryMax = 30;
const _kPref = 'hist304';

@immutable
class HistoryEntry {
  final DateTime at;
  final String mode; // solo | short | tour | daily | challenge
  final Object? bid; // enchère (nombre) ou « Partner Close Caps »
  final bool success; // enchère réussie
  final bool ourBid; // le preneur était de votre équipe
  final int delta, points; // jetons gagnés (+) / perdus (−), points de l'équipe
  final String replay; // donne complète (encodeReplay)

  const HistoryEntry(
      {required this.at,
      required this.mode,
      required this.bid,
      required this.success,
      required this.ourBid,
      required this.delta,
      required this.points,
      required this.replay});

  Map<String, Object?> toJson() => {
        't': at.toIso8601String(),
        'm': mode,
        'b': bid,
        'ok': success,
        'us': ourBid,
        'd': delta,
        'p': points,
        'r': replay,
      };

  static HistoryEntry? fromJson(Object? j) {
    if (j is! Map) return null;
    final t = DateTime.tryParse('${j['t']}');
    if (t == null || j['r'] is! String) return null;
    return HistoryEntry(
      at: t,
      mode: '${j['m']}',
      bid: j['b'],
      success: j['ok'] == true,
      ourBid: j['us'] == true,
      delta: (j['d'] as num?)?.toInt() ?? 0,
      points: (j['p'] as num?)?.toInt() ?? 0,
      replay: j['r'] as String,
    );
  }
}

/// Donnes jouées, la plus récente en premier.
final ValueNotifier<List<HistoryEntry>> history = ValueNotifier(const []);

Future<void> loadHistory() async {
  try {
    final raw = (await SharedPreferences.getInstance()).getString(_kPref);
    if (raw == null) return;
    history.value = [
      for (final x in jsonDecode(raw) as List)
        if (HistoryEntry.fromJson(x) case final e?) e
    ];
  } catch (_) {}
}

Future<void> addHistory(HistoryEntry e) async {
  history.value = [e, ...history.value].take(kHistoryMax).toList();
  try {
    await (await SharedPreferences.getInstance()).setString(
        _kPref, jsonEncode([for (final h in history.value) h.toJson()]));
  } catch (_) {}
}
