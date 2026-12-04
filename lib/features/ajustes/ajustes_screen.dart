import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mis_gastos/core/formato.dart';
import 'package:mis_gastos/core/notificaciones.dart';
import 'package:mis_gastos/core/seguridad.dart';
import 'package:mis_gastos/data/providers.dart';
import 'package:mis_gastos/features/ajustes/exportar.dart';
import 'package:mis_gastos/features/ajustes/respaldo.dart';
import 'package:mis_gastos/features/bloqueo/bloqueo.dart';
import 'package:mis_gastos/features/recurrentes/recurrentes_screen.dart';

/// Ajustes: recurrentes, recordatorios, seguridad, tema, exportar y respaldo.
class AjustesScreen extends ConsumerWidget {
  const AjustesScreen({super.key});

  void _avisar(BuildContext context, String texto) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<void> _ejecutar(
    BuildContext context,
    Future<void> Function() accion, {
    String? exito,
  }) async {
    final avisos = ScaffoldMessenger.of(context);
    try {
      await accion();
      if (exito != null) avisos.showSnackBar(SnackBar(content: Text(exito)));
    } catch (e) {
      avisos.showSnackBar(SnackBar(content: Text('Algo salió mal: $e')));
    }
  }

  // ─────────── Recordatorios ───────────

  Future<void> _cambiarRecordatorios(BuildContext context, WidgetRef ref, bool encender) async {
    final db = ref.read(databaseProvider);
    if (encender) {
      final permiso = await Notificaciones.pedirPermiso();
      if (!permiso) {
        if (context.mounted) {
          _avisar(context, 'Sin permiso de notificaciones. Actívalo en los ajustes de Android.');
        }
        return;
      }
      await db.guardarPreferencia('recordatorios', 'si');
      await Notificaciones.programar(db);
    } else {
      await db.guardarPreferencia('recordatorios', 'no');
      await Notificaciones.cancelarTodo();
    }
  }

  // ─────────── Seguridad ───────────

  Future<void> _cambiarPin(BuildContext context, WidgetRef ref, bool encender) async {
    final db = ref.read(databaseProvider);
    if (encender) {
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const CrearPinScreen()),
      );
    } else {
      await db.borrarPreferencia('pin_hash');
      await db.borrarPreferencia('huella');
    }
  }

  Future<void> _cambiarHuella(BuildContext context, WidgetRef ref, bool encender) async {
    final db = ref.read(databaseProvider);
    if (!encender) {
      await db.borrarPreferencia('huella');
      return;
    }
    if (!await huellaDisponible()) {
      if (context.mounted) {
        _avisar(context, 'Tu celular no tiene huella configurada en los ajustes de Android.');
      }
      return;
    }
    // La probamos una vez antes de activarla.
    if (await autenticarConHuella()) {
      await db.guardarPreferencia('huella', 'si');
    }
  }

  // ─────────── Respaldo ───────────

  Future<void> _restaurar(BuildContext context, WidgetRef ref) async {
    final seguro = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Restaurar un respaldo?'),
        content: const Text(
          'Se van a REEMPLAZAR todos tus datos actuales por los del archivo. '
          'Si no estás seguro, primero crea un respaldo de lo que tienes ahora.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Elegir archivo'),
          ),
        ],
      ),
    );
    if (seguro != true || !context.mounted) return;

    final db = ref.read(databaseProvider);
    final avisos = ScaffoldMessenger.of(context);
    try {
      final restaurado = await restaurarRespaldo(db);
      if (restaurado) {
        await Notificaciones.programar(db);
        avisos.showSnackBar(const SnackBar(content: Text('Respaldo restaurado')));
      }
    } on FormatException catch (e) {
      avisos.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      avisos.showSnackBar(SnackBar(content: Text('No se pudo restaurar: $e')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = ref.watch(temaProvider).value ?? ThemeMode.system;
    final recordatorios = ref.watch(recordatoriosProvider).value ?? false;
    final pinActivo = ref.watch(pinActivoProvider).value ?? false;
    final huellaActiva = ref.watch(huellaActivaProvider).value ?? false;
    final mes = ref.watch(mesSeleccionadoProvider);
    final db = ref.read(databaseProvider);
    final titulo = Theme.of(context).textTheme.titleSmall;

    Widget seccion(String texto) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(texto, style: titulo),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          ListTile(
            leading: const Icon(Icons.repeat),
            title: const Text('Pagos recurrentes'),
            subtitle: const Text('Renta, servicios, sueldo... se registran solos'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const RecurrentesScreen()),
            ),
          ),

          // ── Recordatorios
          const Divider(),
          seccion('Recordatorios'),
          SwitchListTile(
            secondary: const Icon(Icons.notifications_active),
            title: const Text('Avisarme de pagos'),
            subtitle: const Text(
              'Un día antes de cada pago recurrente y 3 días antes de pagar tus tarjetas',
            ),
            value: recordatorios,
            onChanged: (v) => _cambiarRecordatorios(context, ref, v),
          ),
          if (recordatorios)
            ListTile(
              leading: const Icon(Icons.notification_add_outlined),
              title: const Text('Probar notificación'),
              onTap: Notificaciones.probar,
            ),

          // ── Seguridad
          const Divider(),
          seccion('Seguridad'),
          SwitchListTile(
            secondary: const Icon(Icons.pin),
            title: const Text('Bloquear con PIN'),
            subtitle: const Text('Si olvidas el PIN tendrás que borrar los datos de la app. '
                'Haz respaldos.'),
            value: pinActivo,
            onChanged: (v) => _cambiarPin(context, ref, v),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.fingerprint),
            title: const Text('Desbloquear con huella'),
            subtitle: Text(pinActivo ? 'Además del PIN' : 'Primero activa el PIN'),
            value: huellaActiva,
            onChanged: pinActivo ? (v) => _cambiarHuella(context, ref, v) : null,
          ),

          // ── Tema
          const Divider(),
          seccion('Tema'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                  value: ThemeMode.system,
                  label: Text('Sistema'),
                  icon: Icon(Icons.brightness_auto),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  label: Text('Claro'),
                  icon: Icon(Icons.light_mode),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  label: Text('Oscuro'),
                  icon: Icon(Icons.dark_mode),
                ),
              ],
              selected: {tema},
              onSelectionChanged: (seleccion) => db.guardarPreferencia(
                'tema',
                switch (seleccion.first) {
                  ThemeMode.light => 'claro',
                  ThemeMode.dark => 'oscuro',
                  ThemeMode.system => 'sistema',
                },
              ),
            ),
          ),

          // ── Exportar
          const Divider(),
          seccion('Exportar'),
          ListTile(
            leading: const Icon(Icons.table_view),
            title: const Text('Excel (CSV)'),
            subtitle: const Text('Todos tus movimientos'),
            onTap: () => _ejecutar(context, () => exportarCsv(db)),
          ),
          ListTile(
            leading: const Icon(Icons.picture_as_pdf),
            title: const Text('Reporte PDF'),
            subtitle: Text('Resumen de ${formatoMes(mes).toLowerCase()}'),
            onTap: () => _ejecutar(context, () => exportarPdf(db, mes)),
          ),

          // ── Respaldo
          const Divider(),
          seccion('Respaldo'),
          ListTile(
            leading: const Icon(Icons.backup),
            title: const Text('Crear respaldo'),
            subtitle: const Text('Guárdalo en Google Drive para no perder tus datos'),
            onTap: () => _ejecutar(context, () => crearRespaldo(db)),
          ),
          ListTile(
            leading: const Icon(Icons.settings_backup_restore),
            title: const Text('Restaurar respaldo'),
            subtitle: const Text('Reemplaza tus datos por los de un archivo .json'),
            onTap: () => _restaurar(context, ref),
          ),
        ],
      ),
    );
  }
}
