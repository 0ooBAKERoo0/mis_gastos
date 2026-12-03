import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mis_gastos/core/formato.dart';
import 'package:mis_gastos/core/iconos.dart';
import 'package:mis_gastos/core/widgets/pedir_monto.dart';
import 'package:mis_gastos/data/database.dart';
import 'package:mis_gastos/data/providers.dart';

/// Pestaña Metas: Ahorros, Imprevistos y las que agregues.
/// Es dinero "apartado": sigue en tus cuentas, pero ya no lo cuentas como disponible.
class MetasScreen extends ConsumerWidget {
  const MetasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metas = ref.watch(metasProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Ahorros y metas')),
      body: metas.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (lista) => lista.isEmpty
            ? const Center(child: Text('Sin metas. Toca "Meta" para crear una.'))
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                children: [for (final m in lista) _TarjetaMeta(meta: m)],
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => showDialog<void>(
          context: context,
          builder: (_) => const _DialogoNuevaMeta(),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Meta'),
      ),
    );
  }
}

class _TarjetaMeta extends ConsumerWidget {
  const _TarjetaMeta({required this.meta});
  final Meta meta;

  Future<void> _mover(BuildContext context, WidgetRef ref, {required bool agregar}) async {
    final db = ref.read(databaseProvider);
    final monto = await pedirMonto(
      context,
      titulo: agregar ? 'Agregar a ${meta.nombre}' : 'Retirar de ${meta.nombre}',
    );
    if (monto == null || monto == 0) return;
    await db.moverEnMeta(meta, agregar ? monto : -monto);
  }

  Future<void> _menu(BuildContext context, WidgetRef ref, String opcion) async {
    final db = ref.read(databaseProvider);
    if (opcion == 'objetivo') {
      final nuevo = await pedirMonto(
        context,
        titulo: 'Objetivo de ${meta.nombre}',
        inicial: meta.objetivo,
      );
      if (nuevo == null || nuevo == 0) return;
      await db.cambiarObjetivo(meta, nuevo);
    } else if (opcion == 'borrar') {
      final seguro = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('¿Borrar "${meta.nombre}"?'),
          content: const Text('Se borra la meta y lo que llevas apartado en ella.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Borrar'),
            ),
          ],
        ),
      );
      if (seguro == true) await db.borrarMeta(meta.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = Color(meta.color);
    final proporcion = meta.objetivo == 0 ? 0.0 : meta.ahorrado / meta.objetivo;
    final porcentaje = (proporcion * 100).round();
    final tema = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(iconoDe(meta.icono), color: color),
                const SizedBox(width: 8),
                Expanded(child: Text(meta.nombre, style: tema.textTheme.titleMedium)),
                PopupMenuButton<String>(
                  onSelected: (opcion) => _menu(context, ref, opcion),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'objetivo', child: Text('Cambiar objetivo')),
                    PopupMenuItem(value: 'borrar', child: Text('Borrar')),
                  ],
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: LinearProgressIndicator(
                value: proporcion > 1 ? 1.0 : proporcion,
                color: color,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${formatoMoneda(meta.ahorrado)} de ${formatoMoneda(meta.objetivo)} · $porcentaje%',
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () => _mover(context, ref, agregar: false),
                  icon: const Icon(Icons.remove),
                  label: const Text('Retirar'),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: () => _mover(context, ref, agregar: true),
                  icon: const Icon(Icons.add),
                  label: const Text('Agregar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DialogoNuevaMeta extends ConsumerStatefulWidget {
  const _DialogoNuevaMeta();

  @override
  ConsumerState<_DialogoNuevaMeta> createState() => _DialogoNuevaMetaState();
}

class _DialogoNuevaMetaState extends ConsumerState<_DialogoNuevaMeta> {
  final _nombreCtrl = TextEditingController();
  final _objetivoCtrl = TextEditingController();

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _objetivoCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final nombre = _nombreCtrl.text.trim();
    final objetivo = textoACentavos(_objetivoCtrl.text);
    if (nombre.isEmpty || objetivo == null) return;
    await ref.read(databaseProvider).crearMeta(nombre, objetivo);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nueva meta'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nombreCtrl,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Nombre (ej. PC gamer)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _objetivoCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Objetivo', prefixText: r'$ '),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _guardar, child: const Text('Crear')),
      ],
    );
  }
}
