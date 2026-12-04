import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mis_gastos/core/notificaciones.dart';
import 'package:mis_gastos/data/providers.dart';
import 'package:mis_gastos/features/ahorros/metas_screen.dart';
import 'package:mis_gastos/features/cuentas/cuentas_screen.dart';
import 'package:mis_gastos/features/movimientos/inicio_screen.dart';
import 'package:mis_gastos/features/presupuestos/presupuestos_screen.dart';
import 'package:mis_gastos/features/reportes/reportes_screen.dart';

/// Pantalla con la barra de pestañas de abajo.
class PantallaPrincipal extends ConsumerStatefulWidget {
  const PantallaPrincipal({super.key});

  @override
  ConsumerState<PantallaPrincipal> createState() => _PantallaPrincipalState();
}

class _PantallaPrincipalState extends ConsumerState<PantallaPrincipal> {
  int _indice = 0;

  @override
  void initState() {
    super.initState();
    // Al abrir la app, registra los pagos recurrentes que ya tocaban.
    WidgetsBinding.instance.addPostFrameCallback((_) => _generarRecurrentes());
  }

  Future<void> _generarRecurrentes() async {
    final db = ref.read(databaseProvider);
    final creados = await db.generarRecurrentes();
    // Reprograma los recordatorios con las fechas al día.
    try {
      await Notificaciones.programar(db);
    } catch (_) {
      // Si fallan las notificaciones, la app sigue funcionando.
    }
    if (creados == 0 || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(creados == 1
          ? 'Se registró 1 pago recurrente'
          : 'Se registraron $creados pagos recurrentes'),
    ));
  }

  static const _pantallas = <Widget>[
    InicioScreen(),
    CuentasScreen(),
    ReportesScreen(),
    PresupuestosScreen(),
    MetasScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // IndexedStack mantiene cada pestaña viva al cambiar entre ellas.
      body: IndexedStack(index: _indice, children: _pantallas),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _indice,
        labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
        onDestinationSelected: (i) => setState(() => _indice = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Movimientos',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Cuentas',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline),
            selectedIcon: Icon(Icons.pie_chart),
            label: 'Gráficas',
          ),
          NavigationDestination(
            icon: Icon(Icons.speed_outlined),
            selectedIcon: Icon(Icons.speed),
            label: 'Presupuestos',
          ),
          NavigationDestination(
            icon: Icon(Icons.savings_outlined),
            selectedIcon: Icon(Icons.savings),
            label: 'Metas',
          ),
        ],
      ),
    );
  }
}
