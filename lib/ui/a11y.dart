// ============================================================================
// Accessibilité : nom des cartes pour les lecteurs d'écran (TalkBack,
// VoiceOver), dans la langue de l'appli : « As de cœur », « Jack of Spades »…
// ============================================================================
import '../engine/engine.dart' show Card;
import '../l10n/app_localizations.dart';

/// Nom lu par le lecteur d'écran pour la carte [c].
String cardLabel(AppLocalizations l, Card c) {
  final rank = switch (c.rank) {
    'J' => l.rankJ,
    'Q' => l.rankQ,
    'K' => l.rankK,
    'A' => l.rankA,
    _ => c.rank,
  };
  final suit = switch (c.suit) {
    'S' => l.suitS,
    'C' => l.suitC,
    'D' => l.suitD,
    _ => l.suitH,
  };
  return l.cardName(rank, suit);
}
