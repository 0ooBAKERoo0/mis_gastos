import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mis_gastos/core/formato.dart';
import 'package:mis_gastos/data/providers.dart';
import 'package:mis_gastos/features/ajustes/exportar.dart';
import 'package:mis_gastos/features/recurrentes/recurrentes_screen.dart';

/// Ajustes: pagos recurrentes, tema y exportar.
class AjustesScreen extends ConsumerWidget {
  const AjustesScreen({super.key});

  Future<void> _ejecutar(
    BuildContext context,
    Future<void> Function() accion,
  ) async {
    final avisos = ScaffoldMessenger.of(context);
    try {
      await accion();
    } catch (e) {
      avisos.showSnackBar(SnackBar(content: Text('No se pudo exportar: $e')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = ref.watch(temaProvider).value ?? ThemeMode.system;
    final mes = ref.watch(mesSeleccionadoProvider);
    final db = ref.read(databaseProvider);
    final titulo = Theme.of(context).textTheme.titleSmall;

    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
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
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text('Tema', style: titulo),
          ),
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
          const SizedBox(height: 8),
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text('Exportar', style: titulo),
          ),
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
        ],
      ),
    );
  }
}
