import 'package:flutter/material.dart';
import 'package:mis_gastos/features/ahorros/metas_screen.dart';
import 'package:mis_gastos/features/cuentas/cuentas_screen.dart';
import 'package:mis_gastos/features/movimientos/inicio_screen.dart';
import 'package:mis_gastos/features/presupuestos/presupuestos_screen.dart';
import 'package:mis_gastos/features/reportes/reportes_screen.dart';

/// Pantalla con la barra de pestañas de abajo.
class PantallaPrincipal extends StatefulWidget {
  const PantallaPrincipal({super.key});

  @override
  State<PantallaPrincipal> createState() => _PantallaPrincipalState();
}

class _PantallaPrincipalState extends State<PantallaPrincipal> {
  int _indice = 0;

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
