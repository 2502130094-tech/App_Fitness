import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'services/auth_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storage = AuthStorage();
  final hayCuentas = await storage.hayCuentas();
  final sesionId = await storage.sesionId();
  final huellaId = await storage.cuentaConHuella();

  final Widget inicio;
  if (!hayCuentas) {
    inicio = const RegisterScreen();
  } else if (sesionId != null && sesionId != huellaId) {
    // Sesión abierta en una cuenta SIN huella vinculada: entra directo.
    inicio = const HomeScreen();
  } else {
    // Sin sesión, o la cuenta de la sesión tiene huella: se pide validación.
    inicio = const LoginScreen(biometriaAutomatica: true);
  }

  runApp(FitnessApp(inicio: inicio));
}

class FitnessApp extends StatelessWidget {
  const FitnessApp({super.key, required this.inicio});

  final Widget inicio;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fitness App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: inicio,
    );
  }
}
