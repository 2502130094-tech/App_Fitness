import 'package:flutter/material.dart';

import '../models/workout.dart';
import '../services/auth_storage.dart';
import '../services/biometric_service.dart';
import '../services/workout_storage.dart';
import '../utils/formato.dart';
import 'history_screen.dart';
import 'login_screen.dart';
import 'workout_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _auth = AuthStorage();
  final _store = WorkoutStorage();
  final _bio = BiometricService();

  Cuenta? _cuenta;
  String? _huellaId; // cuenta que tiene la huella vinculada (puede ser otra)
  List<Workout> _workouts = [];

  bool get _huellaAqui => _cuenta != null && _huellaId == _cuenta!.id;

  @override
  void initState() {
    super.initState();
    _cargar().then((_) => _ofrecerHuella());
  }

  Future<void> _cargar() async {
    final c = await _auth.cuentaActual();
    final h = await _auth.cuentaConHuella();
    final w = await _store.cargar();
    if (!mounted) return;
    setState(() {
      _cuenta = c;
      _huellaId = h;
      _workouts = w;
    });
  }

  void _snack(String t, {bool ok = true}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(t), backgroundColor: ok ? Colors.green : Colors.red));
  }

  /// Tras el primer ingreso, ofrece vincular la huella SOLO si ninguna
  /// otra cuenta la tiene ya vinculada.
  Future<void> _ofrecerHuella() async {
    final c = _cuenta;
    if (!mounted || c == null) return;
    if (c.huellaOfrecida || _huellaId != null) return;
    if (!await _bio.disponible()) return;
    if (!mounted) return;

    final si = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.fingerprint, size: 48),
        title: const Text('Entra más rápido con tu huella'),
        content: const Text(
            'Vincula tu huella a esta cuenta y la próxima vez podrás iniciar sesión '
            'solo con ella. La huella solo puede estar vinculada a una cuenta a la '
            'vez, y puedes cambiarla o desactivarla cuando quieras.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Más tarde')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Vincular huella')),
        ],
      ),
    );
    await _auth.marcarHuellaOfrecida(c.id);
    if (si == true) await _vincularHuella();
  }

  Future<void> _vincularHuella() async {
    final c = _cuenta;
    if (c == null) return;
    final r = await _bio.autenticar('Coloca tu huella para vincularla a ${c.nombre}');
    if (!mounted) return;
    if (r.exito) {
      await _auth.vincularHuella(c.id);
      if (!mounted) return;
      setState(() => _huellaId = c.id);
      _snack('Huella vinculada a ${c.nombre}');
    } else {
      _snack(r.mensaje, ok: false);
    }
  }

  Future<void> _alternarHuella() async {
    final c = _cuenta;
    if (c == null) return;

    if (_huellaAqui) {
      await _auth.desvincularHuella();
      if (!mounted) return;
      setState(() => _huellaId = null);
      _snack('Acceso con huella desactivado');
      return;
    }

    if (!await _bio.disponible()) {
      if (!mounted) return;
      _snack('Este dispositivo no tiene huellas registradas', ok: false);
      return;
    }

    if (_huellaId != null) {
      final otra = await _auth.cuentaPorId(_huellaId);
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Huella en uso'),
          content: Text(
              'La huella ya está vinculada a la cuenta "${otra?.nombre ?? 'otra cuenta'}". '
              'Solo una cuenta puede usarla. ¿Moverla a "${c.nombre}"?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Mover huella')),
          ],
        ),
      );
      if (ok != true) return;
    }
    await _vincularHuella();
  }

  Future<void> _abrir(Widget pantalla) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => pantalla));
    _cargar();
  }

  Future<void> _cerrarSesion({bool cambiar = false}) async {
    await _auth.cerrarSesion();
    if (!mounted) return;
    Navigator.pushReplacement(
        context,
        MaterialPageRoute(
            builder: (_) => LoginScreen(mostrarSelector: cambiar)));
  }

  @override
  Widget build(BuildContext context) {
    final totalPasos = _workouts.fold<int>(0, (a, w) => a + w.pasos);
    final totalDist = _workouts.fold<double>(0, (a, w) => a + w.distanciaGpsM);
    final totalSeg = _workouts.fold<int>(0, (a, w) => a + w.duracionSeg);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Fitness App'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Cuenta',
            icon: const Icon(Icons.account_circle),
            onSelected: (v) {
              if (v == 'huella') _alternarHuella();
              if (v == 'cambiar') _cerrarSesion(cambiar: true);
              if (v == 'salir') _cerrarSesion();
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'huella',
                child: ListTile(
                  leading: Icon(Icons.fingerprint,
                      color: _huellaAqui ? Colors.green : null),
                  title: Text(_huellaAqui
                      ? 'Desactivar huella'
                      : 'Vincular huella a esta cuenta'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'cambiar',
                child: ListTile(
                  leading: Icon(Icons.switch_account),
                  title: Text('Cambiar de cuenta'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'salir',
                child: ListTile(
                  leading: Icon(Icons.logout),
                  title: Text('Cerrar sesión'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(children: [
                  CircleAvatar(
                      radius: 24, child: Text(_cuenta?.inicial ?? '?')),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('¡Hola, ${_cuenta?.nombre ?? ''}!',
                            style: Theme.of(context).textTheme.titleLarge),
                        Text(_cuenta?.usuario ?? '',
                            style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                  if (_huellaAqui)
                    const Tooltip(
                        message: 'Huella vinculada',
                        child: Icon(Icons.fingerprint, color: Colors.green)),
                ]),
                const SizedBox(height: 16),
                Card(
                  color: cs.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _Stat(Icons.fitness_center, '${_workouts.length}', 'Sesiones'),
                        _Stat(Icons.directions_walk, '$totalPasos', 'Pasos'),
                        _Stat(Icons.route, formatoKm(totalDist), 'km'),
                        _Stat(Icons.timer, formatoDuracion(totalSeg), 'Tiempo'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(60)),
                  onPressed: () => _abrir(const WorkoutScreen()),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Iniciar entrenamiento',
                      style: TextStyle(fontSize: 18)),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52)),
                  onPressed: () => _abrir(const HistoryScreen()),
                  icon: const Icon(Icons.history),
                  label: const Text('Ver historial'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.icono, this.valor, this.etiqueta);
  final IconData icono;
  final String valor;
  final String etiqueta;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icono),
        const SizedBox(height: 4),
        Text(valor, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        Text(etiqueta, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
