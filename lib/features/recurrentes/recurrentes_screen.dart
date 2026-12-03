import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mis_gastos/core/formato.dart';
import 'package:mis_gastos/core/iconos.dart';
import 'package:mis_gastos/data/database.dart';
import 'package:mis_gastos/data/providers.dart';

const frecuencias = <String, String>{
  'semanal': 'Cada semana',
  'quincenal': 'Cada quincena (día 15 y fin de mes)',
  'mensual': 'Cada mes',
};

/// Lista de pagos e ingresos que se registran solos.
class RecurrentesScreen extends ConsumerWidget {
  const RecurrentesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recurrentes = ref.watch(recurrentesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Pagos recurrentes')),
      body: recurrentes.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (lista) => lista.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Agrega tus pagos fijos (renta, internet, celular)\n'
                    'o tu sueldo, y se registrarán solos cada vez que toque.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.only(bottom: 88),
                itemCount: lista.length,
                itemBuilder: (context, i) => _FilaRecurrente(item: lista[i]),
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const NuevoRecurrenteScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo'),
      ),
    );
  }
}

class _FilaRecurrente extends ConsumerWidget {
  const _FilaRecurrente({required this.item});
  final RecurrenteConDetalle item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = item.recurrente;
    final color = Color(item.categoria.color);
    final db = ref.read(databaseProvider);

    return Dismissible(
      key: ValueKey('recurrente-${r.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Colors.red,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (_) async {
        final seguro = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('¿Borrar "${r.nombre}"?'),
            content: const Text('Los movimientos que ya se registraron se quedan.'),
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
        if (seguro == true) await db.borrarRecurrente(r.id);
        return seguro == true;
      },
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.15),
          child: Icon(iconoDe(item.categoria.icono), color: color),
        ),
        title: Text('${r.nombre} · ${r.esIngreso ? '+' : '-'}${formatoMoneda(r.monto)}'),
        subtitle: Text(
          '${frecuencias[r.frecuencia] ?? r.frecuencia}\n'
          'Próximo: ${formatoDia(r.proximaFecha)} · ${item.cuenta.nombre}',
        ),
        isThreeLine: true,
        trailing: Switch(
          value: r.activo,
          onChanged: (activo) => db.activarRecurrente(r.id, activo),
        ),
      ),
    );
  }
}

/// Formulario para un pago o ingreso recurrente.
class NuevoRecurrenteScreen extends ConsumerStatefulWidget {
  const NuevoRecurrenteScreen({super.key});

  @override
  ConsumerState<NuevoRecurrenteScreen> createState() => _NuevoRecurrenteScreenState();
}

class _NuevoRecurrenteScreenState extends ConsumerState<NuevoRecurrenteScreen> {
  final _nombreCtrl = TextEditingController();
  final _montoCtrl = TextEditingController();
  bool _esIngreso = false;
  int? _categoriaId;
  int? _cuentaId;
  String _frecuencia = 'mensual';
  DateTime _primeraFecha = DateTime.now();
  bool _guardando = false;

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _montoCtrl.dispose();
    super.dispose();
  }

  Future<void> _elegirFecha() async {
    final elegida = await showDatePicker(
      context: context,
      initialDate: _primeraFecha,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (elegida != null) setState(() => _primeraFecha = elegida);
  }

  Future<void> _guardar() async {
    final nombre = _nombreCtrl.text.trim();
    final centavos = textoACentavos(_montoCtrl.text);
    final categoriaId = _categoriaId;
    if (nombre.isEmpty) return _avisar('Escribe un nombre (ej. Renta)');
    if (centavos == null) return _avisar('Escribe un monto mayor a 0');
    if (categoriaId == null) return _avisar('Elige una categoría');

    setState(() => _guardando = true);
    final db = ref.read(databaseProvider);
    final cuentaId = _cuentaId ?? (await db.cuentaPrincipal()).id;
    await db.crearRecurrente(
      nombre: nombre,
      cuentaId: cuentaId,
      categoriaId: categoriaId,
      esIngreso: _esIngreso,
      monto: centavos,
      frecuencia: _frecuencia,
      primeraFecha: _primeraFecha,
    );
    // Si la primera fecha es hoy o ya pasó, se registra de una vez.
    final creados = await db.generarRecurrentes();

    if (!mounted) return;
    final avisos = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    if (creados > 0) {
      avisos.showSnackBar(SnackBar(
        content: Text('Listo. Se registraron $creados movimiento(s) que ya tocaban.'),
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
      appBar: AppBar(title: const Text('Nuevo recurrente')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Pago'), icon: Icon(Icons.arrow_downward)),
              ButtonSegment(value: true, label: Text('Ingreso'), icon: Icon(Icons.arrow_upward)),
            ],
            selected: {_esIngreso},
            onSelectionChanged: (s) => setState(() {
              _esIngreso = s.first;
              _categoriaId = null;
            }),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _nombreCtrl,
            decoration: const InputDecoration(
              labelText: 'Nombre (ej. Renta, Internet, Sueldo)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _montoCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Monto',
              prefixText: r'$ ',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _frecuencia,
            decoration: const InputDecoration(
              labelText: 'Se repite',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final f in frecuencias.entries)
                DropdownMenuItem(value: f.key, child: Text(f.value)),
            ],
            onChanged: (v) => setState(() => _frecuencia = v ?? _frecuencia),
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
            leading: const Icon(Icons.event),
            title: Text('Primera vez: ${formatoDia(_primeraFecha)}'),
            subtitle: const Text('Si es hoy o ya pasó, se registra al guardar'),
            onTap: _elegirFecha,
          ),
          const SizedBox(height: 16),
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
