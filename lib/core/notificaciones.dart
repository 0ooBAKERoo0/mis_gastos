import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:mis_gastos/core/formato.dart';
import 'package:mis_gastos/data/database.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Recordatorios locales: no usan internet ni servidores.
class Notificaciones {
  Notificaciones._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _listo = false;

  static const _detalles = NotificationDetails(
    android: AndroidNotificationDetails(
      'recordatorios',
      'Recordatorios',
      channelDescription: 'Pagos próximos y fechas de tus tarjetas',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  static Future<void> iniciar() async {
    if (_listo) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    _listo = true;
  }

  /// Android 13+ pide permiso para mostrar notificaciones.
  static Future<bool> pedirPermiso() async {
    await iniciar();
    final android = _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? false;
  }

  static Future<void> probar() async {
    await iniciar();
    await _plugin.show(999, 'Mis gastos', 'Así se verán tus recordatorios', _detalles);
  }

  /// Borra los recordatorios anteriores y programa los próximos.
  /// Se llama al abrir la app y al encender los recordatorios.
  static Future<void> programar(AppDatabase db) async {
    await iniciar();
    await _plugin.cancelAll();
    if (await db.leerPreferencia('recordatorios') != 'si') return;

    final ahora = DateTime.now();
    var id = 0;

    // Pagos recurrentes: aviso el día anterior a las 9:00.
    for (final r in await db.recurrentesActivos()) {
      final f = r.proximaFecha;
      final aviso = DateTime(f.year, f.month, f.day - 1, 9);
      if (aviso.isBefore(ahora)) continue;
      await _programarUno(
        id++,
        aviso,
        'Mañana: ${r.nombre}',
        '${r.esIngreso ? 'Ingreso' : 'Pago'} de ${formatoMoneda(r.monto)}',
      );
    }

    // Tarjetas de crédito con deuda: 3 días antes y el mismo día, a las 9:00.
    for (final c in await db.cuentasConSaldo()) {
      final diaPago = c.diaPago;
      if (!c.esCredito || diaPago == null || c.deuda == 0) continue;
      final pago = proximoDiaDelMes(diaPago);
      for (final diasAntes in const [3, 0]) {
        final aviso = DateTime(pago.year, pago.month, pago.day - diasAntes, 9);
        if (aviso.isBefore(ahora)) continue;
        await _programarUno(
          id++,
          aviso,
          diasAntes == 0
              ? 'Hoy vence tu tarjeta ${c.nombre}'
              : 'Tu tarjeta ${c.nombre} vence en $diasAntes días',
          'Debes ${formatoMoneda(c.deuda)}. Fecha límite: ${formatoDia(pago)}',
        );
      }
    }
  }

  static Future<void> _programarUno(int id, DateTime cuando, String titulo, String texto) {
    return _plugin.zonedSchedule(
      id,
      titulo,
      texto,
      // Convertimos la hora local a un instante exacto (UTC).
      tz.TZDateTime.from(cuando, tz.UTC),
      _detalles,
      // "Inexacto" = puede llegar unos minutos tarde, pero no necesita
      // el permiso especial de alarmas exactas.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  static Future<void> cancelarTodo() async {
    await iniciar();
    await _plugin.cancelAll();
  }
}
