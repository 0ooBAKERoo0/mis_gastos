import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mis_gastos/data/providers.dart';
import 'package:mis_gastos/features/bloqueo/bloqueo.dart';
import 'package:mis_gastos/features/principal/pantalla_principal.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_MX');
  runApp(const ProviderScope(child: MisGastosApp()));
}

class MisGastosApp extends ConsumerWidget {
  const MisGastosApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Sistema, claro u oscuro, según lo elegido en Ajustes.
    final tema = ref.watch(temaProvider).value ?? ThemeMode.system;

    return MaterialApp(
      title: 'Mis gastos',
      debugShowCheckedModeBanner: false,
      themeMode: tema,
      theme: ThemeData(colorSchemeSeed: Colors.teal, brightness: Brightness.light),
      darkTheme: ThemeData(colorSchemeSeed: Colors.teal, brightness: Brightness.dark),
      locale: const Locale('es', 'MX'),
      supportedLocales: const [Locale('es', 'MX'), Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // El bloqueo envuelve todas las pantallas.
      builder: (context, child) => Bloqueo(child: child ?? const SizedBox()),
      home: const PantallaPrincipal(),
    );
  }
}
