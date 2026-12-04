import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mis_gastos/core/seguridad.dart';
import 'package:mis_gastos/data/providers.dart';

/// Si saliste de la app más de este tiempo, se vuelve a bloquear.
/// (Así no se bloquea cada vez que compartes un archivo o eliges uno.)
const _tiempoAntesDeBloquear = Duration(seconds: 60);

/// Envuelve toda la app. Si hay PIN, muestra la pantalla de bloqueo
/// al abrir la app y al volver después de [_tiempoAntesDeBloquear].
class Bloqueo extends ConsumerStatefulWidget {
  const Bloqueo({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<Bloqueo> createState() => _BloqueoState();
}

class _BloqueoState extends ConsumerState<Bloqueo> {
  bool _revisado = false;
  bool _bloqueado = false;
  DateTime? _salio;
  late final AppLifecycleListener _ciclo;

  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(
      onHide: () => _salio = DateTime.now(),
      onShow: _alVolver,
    );
    _revisarAlAbrir();
  }

  @override
  void dispose() {
    _ciclo.dispose();
    super.dispose();
  }

  Future<bool> _hayPin() async =>
      await ref.read(databaseProvider).leerPreferencia('pin_hash') != null;

  Future<void> _revisarAlAbrir() async {
    final bloquear = await _hayPin();
    if (!mounted) return;
    setState(() {
      _bloqueado = bloquear;
      _revisado = true;
    });
  }

  Future<void> _alVolver() async {
    final salio = _salio;
    _salio = null;
    if (salio == null || _bloqueado) return;
    if (DateTime.now().difference(salio) < _tiempoAntesDeBloquear) return;
    if (await _hayPin() && mounted) setState(() => _bloqueado = true);
  }

  @override
  Widget build(BuildContext context) {
    if (!_revisado) {
      return ColoredBox(color: Theme.of(context).colorScheme.surface);
    }
    return Stack(
      children: [
        // La app sigue viva debajo (no pierdes la pantalla en la que estabas).
        Offstage(
          offstage: _bloqueado,
          child: TickerMode(enabled: !_bloqueado, child: widget.child),
        ),
        if (_bloqueado)
          PantallaBloqueo(onDesbloquear: () => setState(() => _bloqueado = false)),
      ],
    );
  }
}

/// Pantalla para escribir el PIN (o usar la huella).
class PantallaBloqueo extends ConsumerStatefulWidget {
  const PantallaBloqueo({super.key, required this.onDesbloquear});
  final VoidCallback onDesbloquear;

  @override
  ConsumerState<PantallaBloqueo> createState() => _PantallaBloqueoState();
}

class _PantallaBloqueoState extends ConsumerState<PantallaBloqueo> {
  String _pin = '';
  String? _error;
  bool _huella = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _intentarHuellaAlInicio());
  }

  Future<void> _intentarHuellaAlInicio() async {
    final activa = await ref.read(databaseProvider).leerPreferencia('huella') == 'si';
    if (!mounted || !activa) return;
    setState(() => _huella = true);
    await _usarHuella();
  }

  Future<void> _usarHuella() async {
    if (await autenticarConHuella()) widget.onDesbloquear();
  }

  Future<void> _digito(String d) async {
    if (_pin.length >= 4) return;
    setState(() {
      _pin += d;
      _error = null;
    });
    if (_pin.length < 4) return;

    final guardado = await ref.read(databaseProvider).leerPreferencia('pin_hash');
    if (!mounted) return;
    if (guardado == hashPin(_pin)) {
      widget.onDesbloquear();
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _pin = '';
        _error = 'PIN incorrecto';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock, size: 48),
              const SizedBox(height: 12),
              Text('Escribe tu PIN', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 24),
              PuntosPin(cantidad: _pin.length),
              SizedBox(
                height: 32,
                child: Center(
                  child: Text(_error ?? '', style: const TextStyle(color: Colors.red)),
                ),
              ),
              TecladoPin(
                onDigito: _digito,
                onBorrar: () => setState(() {
                  if (_pin.isNotEmpty) _pin = _pin.substring(0, _pin.length - 1);
                }),
                extra: _huella
                    ? IconButton(
                        iconSize: 32,
                        icon: const Icon(Icons.fingerprint),
                        onPressed: _usarHuella,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Los 4 circulitos que se llenan al escribir.
class PuntosPin extends StatelessWidget {
  const PuntosPin({super.key, required this.cantidad});
  final int cantidad;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 4; i++)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 8),
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < cantidad ? color : Colors.transparent,
              border: Border.all(color: color, width: 2),
            ),
          ),
      ],
    );
  }
}

/// Teclado numérico. [extra] va abajo a la izquierda (ej. botón de huella).
class TecladoPin extends StatelessWidget {
  const TecladoPin({
    super.key,
    required this.onDigito,
    required this.onBorrar,
    this.extra,
  });
  final ValueChanged<String> onDigito;
  final VoidCallback onBorrar;
  final Widget? extra;

  Widget _tecla(String d) => SizedBox(
        width: 80,
        height: 72,
        child: TextButton(
          style: TextButton.styleFrom(shape: const CircleBorder()),
          onPressed: () => onDigito(d),
          child: Text(d, style: const TextStyle(fontSize: 28)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final fila in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(mainAxisSize: MainAxisSize.min, children: [for (final d in fila) _tecla(d)]),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(width: 80, height: 72, child: Center(child: extra)),
            _tecla('0'),
            SizedBox(
              width: 80,
              height: 72,
              child: IconButton(
                iconSize: 28,
                icon: const Icon(Icons.backspace_outlined),
                onPressed: onBorrar,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Crear (o cambiar) el PIN: se escribe dos veces para confirmar.
class CrearPinScreen extends ConsumerStatefulWidget {
  const CrearPinScreen({super.key});

  @override
  ConsumerState<CrearPinScreen> createState() => _CrearPinScreenState();
}

class _CrearPinScreenState extends ConsumerState<CrearPinScreen> {
  String _pin = '';
  String? _primero;
  String? _error;

  Future<void> _digito(String d) async {
    if (_pin.length >= 4) return;
    setState(() {
      _pin += d;
      _error = null;
    });
    if (_pin.length < 4) return;

    if (_primero == null) {
      setState(() {
        _primero = _pin;
        _pin = '';
      });
      return;
    }

    if (_pin != _primero) {
      HapticFeedback.heavyImpact();
      setState(() {
        _pin = '';
        _primero = null;
        _error = 'No coinciden. Empieza de nuevo.';
      });
      return;
    }

    await ref.read(databaseProvider).guardarPreferencia('pin_hash', hashPin(_pin));
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Crear PIN')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _primero == null ? 'Escribe un PIN de 4 números' : 'Escríbelo otra vez',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 24),
            PuntosPin(cantidad: _pin.length),
            SizedBox(
              height: 32,
              child: Center(
                child: Text(_error ?? '', style: const TextStyle(color: Colors.red)),
              ),
            ),
            TecladoPin(
              onDigito: _digito,
              onBorrar: () => setState(() {
                if (_pin.isNotEmpty) _pin = _pin.substring(0, _pin.length - 1);
              }),
            ),
          ],
        ),
      ),
    );
  }
}
