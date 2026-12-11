// ============================================================================
// Avis des joueurs → Supabase (fonction g304_envoyer_avis, table g304_avis :
// deploy/supabase/g304_avis.sql). Envoyé sans nom ni identifiant.
// ============================================================================
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'ranking.dart' show kRankUrl, kRankKey;

/// Version affichée (à garder en accord avec `version:` de pubspec.yaml).
const kAppVersion = '0.3.0';

/// Client HTTP (remplaçable par les tests).
http.Client feedbackClient = http.Client();

String get _platform => kIsWeb ? 'web' : defaultTargetPlatform.name;

/// Envoie un avis ; renvoie true si le serveur l'a enregistré.
Future<bool> sendFeedback(
    {int? note, required String text, required String lang}) async {
  try {
    final r = await feedbackClient
        .post(Uri.parse('$kRankUrl/g304_envoyer_avis'),
            headers: {
              'apikey': kRankKey,
              'Authorization': 'Bearer $kRankKey',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'p_note': note,
              'p_texte': text.trim(),
              'p_langue': lang,
              'p_version': kAppVersion,
              'p_plateforme': _platform,
            }))
        .timeout(const Duration(seconds: 15));
    return r.statusCode >= 200 && r.statusCode < 300;
  } catch (_) {
    return false;
  }
}
