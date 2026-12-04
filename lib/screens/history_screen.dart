import 'package:flutter/material.dart';

import '../models/workout.dart';
import '../services/workout_storage.dart';
import '../utils/formato.dart';
import 'workout_detail_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _store = WorkoutStorage();
  List<Workout>? _lista;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final l = await _store.cargar();
    if (mounted) setState(() => _lista = l);
  }

  Future<void> _eliminar(Workout w) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar entrenamiento'),
        content: Text('¿Eliminar la sesión del ${formatoFecha(w.fecha)}?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok == true) {
      await _store.eliminar(w.id);
      _cargar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final lista = _lista;
    return Scaffold(
      appBar: AppBar(title: const Text('Historial')),
      body: lista == null
          ? const Center(child: CircularProgressIndicator())
          : lista.isEmpty
              ? const Center(child: Text('Aún no tienes entrenamientos guardados'))
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: lista.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final w = lista[i];
                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.directions_run)),
                        title: Text(formatoFecha(w.fecha)),
                        subtitle: Text(
                            '${formatoDuracion(w.duracionSeg)}  •  ${w.pasos} pasos  •  ${formatoKm(w.distanciaGpsM)} km'),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _eliminar(w),
                        ),
                        onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => WorkoutDetailScreen(workout: w))),
                      ),
                    );
                  },
                ),
    );
  }
}
