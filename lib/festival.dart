// ============================================================================
// Fêtes : Thai Pongal (13-17 janvier) et Nouvel An tamoul et cingalais
// (Puthandu / Aluth Avurudu, 12-16 avril). Pendant la fête : message de
// vœux sur l'accueil et dos de cartes offert, gardé ensuite (`fest304`).
// Dates fixes (la fête tombe chaque année le 14 ou le 15 janvier, et le
// 13 ou le 14 avril) : la fenêtre couvre les deux possibilités.
// ============================================================================
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dos de cartes offert par chaque fête.
const kFestivalBacks = {'pongal': 'pongal', 'newyear': 'avurudu'};
const _kPref = 'fest304';

/// Horloge (remplaçable par les tests).
DateTime Function() festivalClock = DateTime.now;

/// Fête en cours le jour [now] (heure locale), sinon null.
String? festivalOn([DateTime? now]) {
  final d = now ?? festivalClock();
  if (d.month == 1 && d.day >= 13 && d.day <= 17) return 'pongal';
  if (d.month == 4 && d.day >= 12 && d.day <= 16) return 'newyear';
  return null;
}

/// Dos de cartes de fête déjà reçus.
final ValueNotifier<Set<String>> festivalBacks = ValueNotifier(const {});

Future<void> loadFestival({DateTime? now}) async {
  try {
    final p = await SharedPreferences.getInstance();
    festivalBacks.value = {
      for (final b in p.getStringList(_kPref) ?? const <String>[])
        if (kFestivalBacks.containsValue(b)) b
    };
    // pendant la fête, son dos de cartes est offert (et gardé)
    final f = festivalOn(now);
    if (f != null && !festivalBacks.value.contains(kFestivalBacks[f])) {
      festivalBacks.value = {...festivalBacks.value, kFestivalBacks[f]!};
      await p.setStringList(_kPref, festivalBacks.value.toList());
    }
  } catch (_) {}
}

/// Dos de cartes de fête pas encore reçu ?
bool festivalBackLocked(String back) =>
    kFestivalBacks.containsValue(back) && !festivalBacks.value.contains(back);
