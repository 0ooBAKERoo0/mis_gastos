import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mis_gastos/core/formato.dart';
import 'package:mis_gastos/core/iconos.dart';
import 'package:mis_gastos/core/widgets/pedir_monto.dart';
import 'package:mis_gastos/core/widgets/selector_mes.dart';
import 'package:mis_gastos/data/database.dart';
import 'package:mis_gastos/data/providers.dart';

/// Pestaña Presupuestos: límite mensual por categoría y cuánto llevas.
class PresupuestosScreen extends ConsumerWidget {
  const PresupuestosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mes = ref.watch(mesSeleccionadoProvider);
    final categorias = ref.watch(categoriasProvider(false));
    final presupuestos = ref.watch(presupuestosProvider);
    final movimientos = ref.watch(movimientosDelMesProvider(mes));

    return Scaffold(
      appBar: AppBar(centerTitle: true, title: const SelectorMes()),
      body: categorias.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (cats) {
          final limites = {
            for (final p in presupuestos.value ?? const <Presupuesto>[])
              p.categoriaId: p.montoLimite,
          };
          final gastado = <int, int>{};
          for (final item in movimientos.value ?? const <MovimientoConCategoria>[]) {
            if (item.movimiento.esIngreso) continue;
            gastado.update(
              item.categoria.id,
              (v) => v + item.movimiento.monto,
              ifAbsent: () => item.movimiento.monto,
            );
          }

          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text('Toca una categoría para ponerle un límite mensual.'),
              ),
              for (final c in cats)
                _FilaPresupuesto(
                  categoria: c,
                  limite: limites[c.id],
                  gastado: gastado[c.id] ?? 0,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _FilaPresupuesto extends ConsumerWidget {
  const _FilaPresupuesto({
    required this.categoria,
    required this.limite,
    required this.gastado,
  });
  final Categoria categoria;
  final int? limite;
  final int gastado;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = Color(categoria.color);
    final lim = limite;

    Widget detalle;
    if (lim == null) {
      detalle = Text('Gastado: ${formatoMoneda(gastado)} · sin límite');
    } else {
      final proporcion = gastado / lim;
      final colorBarra = proporcion >= 1
          ? Colors.red
          : proporcion >= 0.8
              ? Colors.orange
              : Colors.green;
      final resto = gastado > lim
          ? 'te pasaste ${formatoMoneda(gastado - lim)}'
          : 'quedan ${formatoMoneda(lim - gastado)}';
      detalle = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: proporcion > 1 ? 1.0 : proporcion,
            color: colorBarra,
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
          ),
          const SizedBox(height: 4),
          Text('${formatoMoneda(gastado)} de ${formatoMoneda(lim)} · $resto'),
        ],
      );
    }

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.15),
        child: Icon(iconoDe(categoria.icono), color: color),
      ),
      title: Text(categoria.nombre),
      subtitle: detalle,
      onTap: () async {
        final db = ref.read(databaseProvider);
        final nuevo = await pedirMonto(
          context,
          titulo: 'Límite mensual: ${categoria.nombre}',
          inicial: lim,
          permitirQuitar: lim != null,
        );
        if (nuevo == null) return;
        if (nuevo == 0) {
          await db.quitarPresupuesto(categoria.id);
        } else {
          await db.guardarPresupuesto(categoria.id, nuevo);
        }
      },
    );
  }
}
