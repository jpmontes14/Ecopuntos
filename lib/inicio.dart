import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';

class MyHomePage extends StatefulWidget {
  final String title;
  const MyHomePage({super.key, required this.title});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  int _puntos = 0;
  int _selectedIndex = 0;
  String _usuario = 'Usuario';
  final _auth = FirebaseAuth.instance;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _pointsSub;

  @override
  void initState() {
    super.initState();
    final u = _auth.currentUser;
    final name = u?.displayName ?? u?.email?.split('@').first;
    if (name != null && name.isNotEmpty) _usuario = name;
    final uid = u?.uid;
    if (uid != null) {
      _pointsSub = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .snapshots()
          .listen((snap) {
        final data = snap.data();
        if (data != null && mounted) {
          final pts = (data['points'] ?? 0);
          setState(() => _puntos = (pts is num) ? pts.toInt() : int.tryParse('$pts') ?? 0);
        }
      });
    }
  }

  @override
  void dispose() {
    _pointsSub?.cancel();
    super.dispose();
  }

  void _onDestinationSelected(int index) {
    setState(() => _selectedIndex = index);
    if (index == 0) {
      Navigator.pushNamed(context, '/registrar', arguments: _puntos)
          .then((result) {
        if (result is int) {
          setState(() => _puntos = result);
        }
      });
    } else if (index == 1) {
      Navigator.pushNamed(context, '/map');
    } else if (index == 2) {
      _openRecompensas();
    } else if (index == 3) {
      Navigator.pushNamed(context, '/perfil');
    }
  }

  Future<void> _openRecompensas() async {
    final result =
        await Navigator.pushNamed(context, '/recompensas', arguments: _puntos);
    if (result is int) {
      setState(() => _puntos = result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(color),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeroCard(color),
                    const SizedBox(height: 16),
                    _buildInfoCard(color),
                    const SizedBox(height: 24),
                    _buildQuickActions(color),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _onDestinationSelected,
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.recycling_outlined),
              selectedIcon: Icon(Icons.recycling),
              label: 'Registrar'),
          NavigationDestination(
              icon: Icon(Icons.map_outlined),
              selectedIcon: Icon(Icons.map),
              label: 'Mapa'),
          NavigationDestination(
              icon: Icon(Icons.emoji_events_outlined),
              selectedIcon: Icon(Icons.emoji_events),
              label: 'Premios'),
          NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Perfil'),
        ],
      ),
    );
  }

  Widget _buildHeader(ColorScheme color) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(color: Colors.green.shade700),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Hola, $_usuario 👋',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.monetization_on, color: Colors.amberAccent),
                    const SizedBox(width: 6),
                    Text('Puntos: $_puntos',
                        style: const TextStyle(color: Colors.white)),
                  ],
                ),
              ],
            ),
          ),
          const Icon(Icons.eco, color: Colors.white),
        ],
      ),
    );
  }

  Widget _buildHeroCard(ColorScheme color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Text('EcoPuntos 🌿',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w600, color: Colors.green)),
          SizedBox(height: 6),
          Text('Recicla, gana y cuida el planeta 💚'),
        ],
      ),
    );
  }

  Widget _buildInfoCard(ColorScheme color) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: const Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('¡Cada acción cuenta! 🌍',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            SizedBox(height: 8),
            Text(
                'Registra tus materiales reciclados y gana puntos que podrás canjear por premios sostenibles. ¡Haz parte del cambio!'),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActions(ColorScheme color) {
    return Row(
      children: [
        _quickAction(Icons.recycling, 'Registrar', Colors.green, () async {
          final result = await Navigator.pushNamed(context, '/registrar',
              arguments: _puntos);
          if (result is int) {
            setState(() => _puntos = result);
          }
        }),
        _quickAction(Icons.map, 'Mapa', Colors.orange, () {
          Navigator.pushNamed(context, '/map');
        }),
        _quickAction(Icons.emoji_events, 'Premios', color.primary, _openRecompensas),
      ],
    );
  }

  Widget _quickAction(
      IconData icon, String label, Color color, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            children: [
              Container(
                decoration: BoxDecoration(
                    color: color.withOpacity(0.12), shape: BoxShape.circle),
                padding: const EdgeInsets.all(16),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(height: 8),
              Text(label,
                  style:
                      TextStyle(color: color, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}
