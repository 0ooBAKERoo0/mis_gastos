// Solo importamos Value de drift: si importamos todo, sus clases
// Column y Table chocan con los widgets Column y Table de Flutter.
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mis_gastos/core/formato.dart';
import 'package:mis_gastos/core/iconos.dart';
import 'package:mis_gastos/data/database.dart';
import 'package:mis_gastos/data/providers.dart';

/// Formulario para registrar un gasto o un ingreso.
class AgregarMovimientoScreen extends ConsumerStatefulWidget {
  const AgregarMovimientoScreen({super.key});

  @override
  ConsumerState<AgregarMovimientoScreen> createState() =>
      _AgregarMovimientoScreenState();
}

class _AgregarMovimientoScreenState extends ConsumerState<AgregarMovimientoScreen> {
  final _montoCtrl = TextEditingController();
  final _notaCtrl = TextEditingController();
  bool _esIngreso = false;
  int? _categoriaId;
  int? _cuentaId; // null = la primera cuenta
  DateTime _fecha = DateTime.now();
  bool _guardando = false;

  @override
  void dispose() {
    _montoCtrl.dispose();
    _notaCtrl.dispose();
    super.dispose();
  }

  Future<void> _elegirFecha() async {
    final elegida = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (elegida != null) setState(() => _fecha = elegida);
  }

  Future<void> _guardar() async {
    final centavos = textoACentavos(_montoCtrl.text);
    final categoriaId = _categoriaId;
    if (centavos == null) {
      _avisar('Escribe un monto mayor a 0');
      return;
    }
    if (categoriaId == null) {
      _avisar('Elige una categoría');
      return;
    }

    setState(() => _guardando = true);
    final db = ref.read(databaseProvider);
    final cuentaId = _cuentaId ?? (await db.cuentaPrincipal()).id;
    final nota = _notaCtrl.text.trim();

    await db.agregarMovimiento(
      MovimientosCompanion.insert(
        cuentaId: cuentaId,
        categoriaId: categoriaId,
        esIngreso: _esIngreso,
        monto: centavos,
        fecha: _fecha,
        nota: Value(nota.isEmpty ? null : nota),
      ),
    );

    // ¿Te pasaste del presupuesto de esta categoría?
    String? aviso;
    if (!_esIngreso) {
      final limite = await db.limiteDe(categoriaId);
      if (limite != null) {
        final gastado = await db.gastadoEnCategoria(categoriaId, _fecha);
        if (gastado > limite) {
          aviso = 'Te pasaste del presupuesto: llevas ${formatoMoneda(gastado)} '
              'de ${formatoMoneda(limite)}';
        } else if (gastado >= limite * 0.8) {
          aviso = 'Ya usaste el ${(gastado * 100 / limite).round()}% '
              'del presupuesto de esta categoría';
        }
      }
    }

    if (!mounted) return;
    final avisos = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    if (aviso != null) {
      avisos.showSnackBar(SnackBar(
        content: Text(aviso),
        duration: const Duration(seconds: 6),
      ));
    }
  }

  void _avisar(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  @override
  Widget build(BuildContext context) {
    final categorias = ref.watch(categoriasProvider(_esIngreso));
    final cuentas = ref.watch(cuentasProvider);
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(_esIngreso ? 'Nuevo ingreso' : 'Nuevo gasto')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Gasto'), icon: Icon(Icons.arrow_downward)),
              ButtonSegment(value: true, label: Text('Ingreso'), icon: Icon(Icons.arrow_upward)),
            ],
            selected: {_esIngreso},
            onSelectionChanged: (seleccion) => setState(() {
              _esIngreso = seleccion.first;
              _categoriaId = null;
            }),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _montoCtrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: tema.textTheme.headlineMedium,
            decoration: const InputDecoration(
              labelText: 'Monto',
              prefixText: r'$ ',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          Text('Categoría', style: tema.textTheme.titleSmall),
          const SizedBox(height: 8),
          categorias.when(
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => Text('Error: $e'),
            data: (lista) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in lista)
                  ChoiceChip(
                    showCheckmark: false,
                    avatar: Icon(iconoDe(c.icono), size: 18, color: Color(c.color)),
                    label: Text(c.nombre),
                    selected: _categoriaId == c.id,
                    onSelected: (_) => setState(() => _categoriaId = c.id),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Cuenta', style: tema.textTheme.titleSmall),
          const SizedBox(height: 8),
          cuentas.when(
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => Text('Error: $e'),
            data: (lista) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in lista)
                  ChoiceChip(
                    showCheckmark: false,
                    avatar: Icon(iconoDeCuenta(c.tipo), size: 18),
                    label: Text(c.nombre),
                    selected: (_cuentaId ?? lista.first.id) == c.id,
                    onSelected: (_) => setState(() => _cuentaId = c.id),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_today),
            title: Text(formatoDia(_fecha)),
            subtitle: const Text('Toca para cambiar la fecha'),
            onTap: _elegirFecha,
          ),
          TextField(
            controller: _notaCtrl,
            decoration: const InputDecoration(
              labelText: 'Nota (opcional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _guardando ? null : _guardar,
            icon: const Icon(Icons.check),
            label: const Text('Guardar'),
          ),
        ],
      ),
    );
  }
}
