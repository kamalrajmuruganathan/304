// ============================================================================
// Écran « Historique » : les dernières donnes jouées ; toucher une ligne pour
// revoir la donne.
// ============================================================================
import 'package:flutter/material.dart';

import '../history.dart';
import '../l10n/app_localizations.dart';
import 'replay.dart';
import 'replay_link.dart';
import 'skin.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final loc = MaterialLocalizations.of(context);
    String mode(String m) => switch (m) {
          'short' => l.histShort,
          'tour' => l.histTour,
          'daily' => l.dailyDeal,
          'challenge' => l.histChallenge,
          _ => l.histSolo,
        };
    return Scaffold(
      appBar: AppBar(title: Text(l.histTitle)),
      body: SafeArea(
        child: ValueListenableBuilder<List<HistoryEntry>>(
          valueListenable: history,
          builder: (context, list, _) => list.isEmpty
              ? Center(
                  child: Text(l.histEmpty,
                      key: const ValueKey('history-empty'),
                      style: TextStyle(color: sk.dim)))
              : ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) =>
                      Divider(height: 1, color: sk.line),
                  itemBuilder: (context, i) {
                    final h = list[i];
                    final d = h.delta;
                    final bid = h.bid is num ? '${h.bid}' : '${h.bid ?? '—'}';
                    final when =
                        '${loc.formatShortDate(h.at)} ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(h.at))}';
                    return ListTile(
                      key: ValueKey('history-$i'),
                      leading: Icon(
                          d > 0
                              ? Icons.trending_up
                              : d < 0
                                  ? Icons.trending_down
                                  : Icons.trending_flat,
                          color: d > 0 ? sk.accent : sk.dim),
                      title: Text('${mode(h.mode)} · $when'),
                      subtitle: Text(
                          '${l.bid} $bid${h.ourBid ? '' : ' (${l.histTheirBid})'} — '
                          '${h.success ? l.succeeded : l.failedBid} · '
                          '${l.dailyScore(d > 0 ? '+$d' : '$d', h.points)}'),
                      trailing: const Icon(Icons.history),
                      onTap: () {
                        final r = decodeReplay(h.replay);
                        if (r == null) return;
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => ReplayScreen(replay: r, names: [
                                  l.seatYou,
                                  l.seatEast,
                                  l.seatNorth,
                                  l.seatWest
                                ])));
                      },
                    );
                  },
                ),
        ),
      ),
    );
  }
}
