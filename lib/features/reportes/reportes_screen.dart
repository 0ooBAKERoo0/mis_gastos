import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:mis_gastos/core/formato.dart';
import 'package:mis_gastos/core/iconos.dart';
import 'package:mis_gastos/core/widgets/selector_mes.dart';
import 'package:mis_gastos/data/database.dart';
import 'package:mis_gastos/data/providers.dart';

/// Pestaña Gráficas: pastel por categoría y barras de los últimos 6 meses.
class ReportesScreen extends ConsumerWidget {
  const ReportesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mes = ref.watch(mesSeleccionadoProvider);
    final delMes = ref.watch(movimientosDelMesProvider(mes));
    final seisMeses = ref.watch(movimientosEntreProvider((
      inicio: DateTime(mes.year, mes.month - 5),
      fin: DateTime(mes.year, mes.month + 1),
    )));
    final titulo = Theme.of(context).textTheme.titleMedium;

    return Scaffold(
      appBar: AppBar(centerTitle: true, title: const SelectorMes()),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Gastos por categoría', style: titulo),
          const SizedBox(height: 8),
          delMes.when(
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => Text('Error: $e'),
            data: (lista) => _GraficaPastel(lista: lista),
          ),
          const SizedBox(height: 32),
          Text('Ingresos vs gastos (últimos 6 meses)', style: titulo),
          const SizedBox(height: 16),
          seisMeses.when(
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => Text('Error: $e'),
            data: (lista) => _GraficaBarras(movimientos: lista, mesFinal: mes),
          ),
        ],
      ),
    );
  }
}

class _GraficaPastel extends StatelessWidget {
  const _GraficaPastel({required this.lista});
  final List<MovimientoConCategoria> lista;

  @override
  Widget build(BuildContext context) {
    // Suma los gastos de cada categoría.
    final totales = <int, (Categoria, int)>{};
    for (final item in lista) {
      if (item.movimiento.esIngreso) continue;
      final anterior = totales[item.categoria.id]?.$2 ?? 0;
      totales[item.categoria.id] = (item.categoria, anterior + item.movimiento.monto);
    }
    final datos = totales.values.toList()..sort((a, b) => b.$2.compareTo(a.$2));
    final total = datos.fold<int>(0, (suma, d) => suma + d.$2);

    if (total == 0) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: Text('Sin gastos este mes')),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 220,
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 48,
              sections: [
                for (final d in datos)
                  PieChartSectionData(
                    value: d.$2.toDouble(),
                    color: Color(d.$1.color),
                    radius: 56,
                    // Solo pone el % en las rebanadas grandes para que no se encimen.
                    title: d.$2 / total >= 0.08 ? '${(d.$2 * 100 / total).round()}%' : '',
                    titleStyle: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        for (final d in datos)
          ListTile(
            dense: true,
            leading: Icon(iconoDe(d.$1.icono), color: Color(d.$1.color)),
            title: Text(d.$1.nombre),
            trailing: Text(
              '${formatoMoneda(d.$2)} · ${(d.$2 * 100 / total).toStringAsFixed(1)}%',
            ),
          ),
      ],
    );
  }
}

class _GraficaBarras extends StatelessWidget {
  const _GraficaBarras({required this.movimientos, required this.mesFinal});
  final List<Movimiento> movimientos;
  final DateTime mesFinal;

  @override
  Widget build(BuildContext context) {
    final meses = [
      for (var i = 0; i < 6; i++) DateTime(mesFinal.year, mesFinal.month - 5 + i),
    ];
    final ingresos = List<int>.filled(6, 0);
    final gastos = List<int>.filled(6, 0);

    for (final m in movimientos) {
      final i = meses.indexWhere((x) => x.year == m.fecha.year && x.month == m.fecha.month);
      if (i < 0) continue;
      if (m.esIngreso) {
        ingresos[i] += m.monto;
      } else {
        gastos[i] += m.monto;
      }
    }

    if (ingresos.every((v) => v == 0) && gastos.every((v) => v == 0)) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: Text('Sin movimientos en estos meses')),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 220,
          child: BarChart(
            BarChartData(
              gridData: FlGridData(show: false),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    getTitlesWidget: (valor, meta) => Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        DateFormat.MMM('es_MX').format(meses[valor.toInt()]),
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipItem: (grupo, indiceGrupo, barra, indiceBarra) => BarTooltipItem(
                    formatoMoneda((barra.toY * 100).round()),
                    const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < 6; i++)
                  BarChartGroupData(
                    x: i,
                    barsSpace: 4,
                    barRods: [
                      BarChartRodData(
                        toY: ingresos[i] / 100,
                        color: Colors.green,
                        width: 10,
                        borderRadius: BorderRadius.circular(2),
                      ),
                      BarChartRodData(
                        toY: gastos[i] / 100,
                        color: Colors.red,
                        width: 10,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.square, color: Colors.green, size: 14),
            SizedBox(width: 4),
            Text('Ingresos'),
            SizedBox(width: 16),
            Icon(Icons.square, color: Colors.red, size: 14),
            SizedBox(width: 4),
            Text('Gastos'),
          ],
        ),
      ],
    );
  }
}
