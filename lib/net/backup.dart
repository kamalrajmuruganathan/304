// ============================================================================
// Sauvegarde de la progression (Supabase, deploy/supabase/g304_sauvegarde.sql)
// : statistiques, succès, tournoi, donne du jour, historique, dos de cartes et
// préférences d'apparence. Liée au joueur du classement (code ami) ; une clé
// de récupération de 8 caractères permet de tout retrouver sur un autre
// téléphone. Une fois activée, elle est refaite après chaque donne.
// ============================================================================
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../achievements.dart';
import '../daily.dart';
import '../festival.dart';
import '../history.dart';
import '../music.dart';
import '../settings.dart';
import '../tournament.dart';
import '../ui/skin.dart';
import 'ranking.dart';

/// Préférences sauvegardées (pas l'identité, la table en cours ni le rappel,
/// propres à l'appareil).
const kBackupKeys = [
  'stats304', 'ach304', 'tour304', 'daily304', 'fest304', 'hist304', //
  'solo304', 'name304', 'avatar304', 'back304', 'felt304', 'theme304',
  'level304', 'size304', 'deck304', 'speed304', 'sound304', 'vibe304',
  'music304',
];
const _kPref = 'bk304';

@immutable
class BackupInfo {
  final String code, key;
  final DateTime at;
  const BackupInfo(this.code, this.key, this.at);

  /// Clé affichée en deux groupes : « K7P2-QX9M ».
  String get keyShown =>
      key.length == 8 ? '${key.substring(0, 4)}-${key.substring(4)}' : key;
}

/// Dernière sauvegarde (null : jamais sauvegardé sur ce téléphone).
final ValueNotifier<BackupInfo?> backupInfo = ValueNotifier(null);

Future<void> loadBackup() async {
  try {
    final raw = (await SharedPreferences.getInstance()).getString(_kPref);
    if (raw == null) return;
    final m = jsonDecode(raw) as Map;
    backupInfo.value = BackupInfo(m['code'] as String, m['key'] as String,
        DateTime.parse(m['at'] as String));
  } catch (_) {}
}

Future<void> _remember(String code, String key) async {
  backupInfo.value = BackupInfo(code, key, DateTime.now());
  try {
    await (await SharedPreferences.getInstance()).setString(
        _kPref,
        jsonEncode({
          'code': code,
          'key': key,
          'at': backupInfo.value!.at.toIso8601String()
        }));
  } catch (_) {}
}

/// Préférences à sauvegarder, telles quelles.
Future<Map<String, Object?>> collectBackup() async {
  final p = await SharedPreferences.getInstance();
  return {
    for (final k in kBackupKeys)
      if (p.get(k) != null) k: p.get(k)
  };
}

/// Sauvegarde maintenant (inscrit le joueur au classement si besoin).
Future<BackupInfo> backupNow() async {
  final r = await Ranking.instance.saveBackup(await collectBackup());
  await _remember(r.code, r.key);
  return backupInfo.value!;
}

/// Après une donne : sauvegarde discrète si elle est activée (erreurs ignorées).
Future<void> backupQuietly() async {
  if (backupInfo.value == null) return;
  try {
    await backupNow();
  } catch (_) {}
}

/// Restaure une sauvegarde sur ce téléphone (remplace la progression locale).
Future<void> restoreBackup(String code, String key) async {
  final data = await Ranking.instance.restoreBackup(code, key);
  final p = await SharedPreferences.getInstance();
  for (final k in kBackupKeys) {
    final v = data[k];
    if (v == null) {
      await p.remove(k);
    } else if (v is String) {
      await p.setString(k, v);
    } else if (v is bool) {
      await p.setBool(k, v);
    } else if (v is int) {
      await p.setInt(k, v);
    } else if (v is double) {
      await p.setDouble(k, v);
    }
  }
  final me = Ranking.me.value;
  await _remember(me?.code ?? code.toUpperCase(),
      key.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), ''));
  // tout relire : l'appli reflète aussitôt la progression récupérée
  await loadSettings();
  await loadSkin();
  await loadDaily();
  await loadTour();
  await loadAchievements();
  await loadFestival();
  await loadHistory();
  await loadMusic();
}
