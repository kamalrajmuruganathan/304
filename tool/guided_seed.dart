// Cherche une donne pour le tutoriel guidé : le joueur (Sud) entame, peut
// enchérir, devient preneur, et son équipe gagne s'il suit les conseils.
// Lancer : dart run tool/guided_seed.dart
// ignore_for_file: avoid_print
import 'package:game304/ai/bots.dart';
import 'package:game304/engine/daily_random.dart';
import 'package:game304/engine/engine.dart';

void main() {
  var found = 0;
  for (var seed = 1; seed < 20000 && found < 8; seed++) {
    final e = Engine(rng: DailyRandom(seed));
    e.newHand();
    if (e.eldest != 0 || e.canRedeal()) continue;
    e.startBidding1();
    while (e.phase == 'bid1') {
      e.placeBid(botBid(e, e.bidTurn));
      if (e.phase == 'allpass') break;
    }
    if (e.phase != 'chooseTrump1' || e.trumpMaker1 != 0) continue;
    e.chooseTrump1(botChooseTrump(e, 0));
    var r2 = false;
    while (e.phase == 'bid2') {
      final b = botBid2(e, e.bid2Turn);
      if (b != null) r2 = true;
      e.placeBid2(b);
    }
    if (r2 || e.phase != 'preplay') continue;
    e.startPlayClosed();
    var follows = 0, facedown = 0;
    while (e.phase == 'play') {
      final s = e.turn;
      if (e.hands[s].isEmpty && s == e.trumpMaker && e.indicatorOnTable) {
        e.playLastIndicator(s);
        continue;
      }
      if (s == 0 && e.currentTrick.isNotEmpty) {
        if (e.hands[0].any((c) => c.suit == e.ledSuit)) {
          follows++;
        } else {
          facedown++;
        }
      }
      final c = botPlay(e, s);
      if (c is PlayIndicator) {
        e.playIndicatorToCut(s);
      } else {
        e.playCard(s, c as Card);
      }
    }
    final ns = e.tokens['NS']!;
    if (ns > 11 && follows >= 2) {
      found++;
      print(
          'graine $seed : enchère ${e.bid}, NS ${e.pointsNS} pts, jetons $ns, '
          'suivre $follows, face cachée $facedown, atout ${e.trumpSuit}');
    }
  }
}
