import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart'; // generado por flutterfire
import 'inicio.dart';
import 'detalle_page_firebase.dart';
import 'recompensas_page.dart';
import 'registrar_reciclaje_page.dart';
import 'auth/auth_gate.dart';
import 'auth/login_page.dart';
import 'auth/register_page.dart';
import 'perfil_page.dart';
import 'map/recycle_map_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializa Firebase para la plataforma actual (incluye web)
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false, // Oculta la franja de debug
      title: 'Mi APP',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      initialRoute: '/auth',
      routes: {
        '/': (context) => const MyHomePage(title: 'Inicio'),
        '/auth': (context) => const AuthGate(),
        '/login': (context) => const LoginPage(),
        '/register': (context) => const RegisterPage(),
        '/detalle': (context) => const DetallePage(),
        '/recompensas': (context) => const RecompensasPage(),
        '/registrar': (context) => const RegistrarReciclajePage(),
        '/perfil': (context) => const PerfilPage(),
        '/map': (context) => const RecycleMapScreen(),
      },
    );
  }
}
