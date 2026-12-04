import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/workout.dart';
import 'auth_storage.dart';

/// Historial de entrenamientos SEPARADO por cuenta (RF-06).
/// Usa la cuenta con sesión activa para elegir dónde leer y guardar.
class WorkoutStorage {
  Future<String> _key() async {
    final id = await AuthStorage().sesionId();
    return 'workouts_${id ?? "anon"}';
  }

  Future<List<Workout>> cargar() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getStringList(await _key()) ?? [];
    final lista = <Workout>[];
    for (final s in raw) {
      try {
        lista.add(Workout.fromJson(jsonDecode(s) as Map<String, dynamic>));
      } catch (_) {
        // Registro corrupto: se ignora para no tronar la app.
      }
    }
    lista.sort((a, b) => b.fecha.compareTo(a.fecha));
    return lista;
  }

  Future<void> guardar(Workout w) async {
    final p = await SharedPreferences.getInstance();
    final k = await _key();
    final raw = p.getStringList(k) ?? [];
    raw.add(jsonEncode(w.toJson()));
    await p.setStringList(k, raw);
  }

  Future<void> eliminar(String id) async {
    final p = await SharedPreferences.getInstance();
    final k = await _key();
    final lista = await cargar();
    lista.removeWhere((w) => w.id == id);
    await p.setStringList(k, lista.map((w) => jsonEncode(w.toJson())).toList());
  }
}
