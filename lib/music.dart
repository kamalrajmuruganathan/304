// ============================================================================
// Musique d'ambiance (assets/music/ambiance.mp3, composée par
// tool/make_music.py : bourdon et raga Mohanam, sans droits d'auteur).
// Désactivée par défaut ; réglage `music304`. Jouée en boucle, volume doux ;
// mise en pause quand l'appli passe en arrière-plan. Sur le web, elle ne
// démarre qu'après un premier geste (règle des navigateurs).
// ============================================================================
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kPref = 'music304';

/// 'on' | 'off'.
final ValueNotifier<String> music = ValueNotifier('off');

AudioPlayer? _player;

Future<void> loadMusic() async {
  try {
    final v = (await SharedPreferences.getInstance()).getString(_kPref);
    if (v == 'on' || v == 'off') music.value = v!;
  } catch (_) {}
}

/// Lance (ou relance) la musique si elle est activée. Ne lève jamais.
Future<void> resumeMusic() async {
  if (music.value != 'on') return;
  try {
    final p = _player ??= AudioPlayer();
    if (p.state == PlayerState.playing) return;
    await p.setReleaseMode(ReleaseMode.loop);
    await p.setVolume(0.35);
    if (p.state == PlayerState.paused) {
      await p.resume();
    } else {
      await p.play(AssetSource('music/ambiance.mp3'));
    }
  } catch (_) {}
}

/// Met la musique en pause (arrière-plan, réglage coupé).
Future<void> pauseMusic() async {
  try {
    await _player?.pause();
  } catch (_) {}
}

Future<void> setMusic(String v) async {
  music.value = v;
  try {
    await (await SharedPreferences.getInstance()).setString(_kPref, v);
  } catch (_) {}
  v == 'on' ? await resumeMusic() : await pauseMusic();
}
