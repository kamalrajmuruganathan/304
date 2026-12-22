// ============================================================================
// Rappel quotidien de la donne du jour : notification locale programmée sur
// le téléphone (Android, iPhone), sans serveur. Désactivé par défaut ;
// réglage `remind304` = heure (9, 13, 19…) ou absent. Rien sur le web (une
// page fermée ne peut pas notifier).
// L'heure est convertie en instant UTC à chaque ouverture de l'appli : le
// rappel suit ainsi le passage à l'heure d'été sans paquet de fuseaux.
// ============================================================================
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

const _kPref = 'remind304';
const _kId = 304;

/// Heures proposées dans les réglages.
const kReminderHours = [9, 13, 19];

/// Heure du rappel (null : pas de rappel).
final ValueNotifier<int?> reminderHour = ValueNotifier(null);

/// Le rappel existe-t-il sur cette plateforme ?
bool get reminderSupported =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// Prochain instant (UTC) où il sera [hour] h, heure locale, après [now].
DateTime nextReminder(int hour, DateTime now) {
  var t = DateTime(now.year, now.month, now.day, hour);
  if (!t.isAfter(now)) t = DateTime(now.year, now.month, now.day + 1, hour);
  return t.toUtc();
}

/// Programmation réelle (remplaçable par les tests) : [at] null = annuler.
/// Renvoie false si les notifications sont refusées.
typedef ReminderScheduler = Future<bool> Function(
    DateTime? at, String title, String body);
ReminderScheduler reminderScheduler = _schedule;

final _plugin = FlutterLocalNotificationsPlugin();
bool _ready = false;

Future<bool> _schedule(DateTime? at, String title, String body) async {
  if (!reminderSupported) return false;
  if (!_ready) {
    tzdata.initializeTimeZones();
    await _plugin.initialize(
        settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false),
    ));
    _ready = true;
  }
  await _plugin.cancel(id: _kId);
  if (at == null) return true;
  // autorisation (Android 13+, iPhone) : demandée au moment d'activer
  final android = _plugin.resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin>();
  final ios = _plugin.resolvePlatformSpecificImplementation<
      IOSFlutterLocalNotificationsPlugin>();
  final ok = await android?.requestNotificationsPermission() ??
      await ios?.requestPermissions(alert: true, sound: true) ??
      true;
  if (!ok) return false;
  await _plugin.zonedSchedule(
    id: _kId,
    title: title,
    body: body,
    scheduledDate: tz.TZDateTime.from(at, tz.UTC),
    notificationDetails: const NotificationDetails(
      android: AndroidNotificationDetails('daily304', 'Donne du jour',
          channelDescription: 'Rappel quotidien de la donne du jour',
          importance: Importance.defaultImportance),
      iOS: DarwinNotificationDetails(),
    ),
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    matchDateTimeComponents: DateTimeComponents.time, // chaque jour
  );
  return true;
}

Future<void> loadReminder() async {
  try {
    final h = (await SharedPreferences.getInstance()).getInt(_kPref);
    reminderHour.value = h != null && h >= 0 && h < 24 ? h : null;
  } catch (_) {}
}

/// Active (heure [hour]) ou coupe (null) le rappel ; renvoie false si les
/// notifications sont refusées (le réglage reste alors coupé).
Future<bool> setReminder(int? hour, String title, String body,
    {DateTime? now}) async {
  var ok = true;
  try {
    ok = await reminderScheduler(
        hour == null ? null : nextReminder(hour, now ?? DateTime.now()),
        title,
        body);
  } catch (_) {
    ok = false;
  }
  final keep = ok ? hour : null;
  reminderHour.value = keep;
  try {
    final p = await SharedPreferences.getInstance();
    keep == null ? await p.remove(_kPref) : await p.setInt(_kPref, keep);
  } catch (_) {}
  return ok;
}

/// À l'ouverture de l'appli : reprogramme le rappel (heure d'été, langue).
Future<void> refreshReminder(String title, String body) async {
  final h = reminderHour.value;
  if (h == null || !reminderSupported) return;
  try {
    await reminderScheduler(nextReminder(h, DateTime.now()), title, body);
  } catch (_) {}
}
