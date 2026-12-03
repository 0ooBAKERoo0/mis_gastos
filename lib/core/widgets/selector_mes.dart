import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mis_gastos/core/formato.dart';
import 'package:mis_gastos/data/providers.dart';

/// "‹ Diciembre de 2026 ›" para la barra de arriba.
/// Al cambiar el mes aquí, cambia en todas las pestañas.
class SelectorMes extends ConsumerWidget {
  const SelectorMes({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mes = ref.watch(mesSeleccionadoProvider);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          tooltip: 'Mes anterior',
          onPressed: () => ref.read(mesSeleccionadoProvider.notifier).mover(-1),
        ),
        Text(formatoMes(mes)),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          tooltip: 'Mes siguiente',
          onPressed: () => ref.read(mesSeleccionadoProvider.notifier).mover(1),
        ),
      ],
    );
  }
}
