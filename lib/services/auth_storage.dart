import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Cuenta {
  Cuenta({
    required this.id,
    required this.nombre,
    required this.usuario,
    required this.sal,
    required this.hash,
    this.huellaOfrecida = false,
  });

  final String id;
  final String nombre;
  final String usuario;
  final String sal;
  final String hash;
  bool huellaOfrecida;

  String get inicial => nombre.isEmpty ? '?' : nombre[0].toUpperCase();

  Map<String, dynamic> toJson() => {
        'id': id,
        'nombre': nombre,
        'usuario': usuario,
        'sal': sal,
        'hash': hash,
        'huellaOfrecida': huellaOfrecida,
      };

  factory Cuenta.fromJson(Map<String, dynamic> j) => Cuenta(
        id: j['id'] as String,
        nombre: j['nombre'] as String,
        usuario: j['usuario'] as String,
        sal: j['sal'] as String,
        hash: j['hash'] as String,
        huellaOfrecida: (j['huellaOfrecida'] as bool?) ?? false,
      );
}

/// Varias cuentas locales. Las contraseñas se guardan con sal + SHA-256.
/// La huella solo puede estar vinculada a UNA cuenta a la vez.
class AuthStorage {
  static const _kCuentas = 'cuentas_json';
  static const _kSesionId = 'sesion_cuenta_id';
  static const _kHuellaId = 'huella_cuenta_id';
  static const _kUltimaId = 'ultima_cuenta_id';

  Future<SharedPreferences> get _p => SharedPreferences.getInstance();

  // ---------- Cuentas ----------
  Future<List<Cuenta>> cuentas() async {
    final raw = (await _p).getString(_kCuentas);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => Cuenta.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _guardar(List<Cuenta> l) async => (await _p)
      .setString(_kCuentas, jsonEncode(l.map((c) => c.toJson()).toList()));

  Future<bool> hayCuentas() async => (await cuentas()).isNotEmpty;

  Future<Cuenta?> cuentaPorId(String? id) async {
    if (id == null) return null;
    for (final c in await cuentas()) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<bool> existeUsuario(String usuario) async {
    final u = usuario.trim().toLowerCase();
    return (await cuentas()).any((c) => c.usuario == u);
  }

  String _hash(String sal, String password) =>
      sha256.convert(utf8.encode('$sal:$password')).toString();

  String _nuevaSal() {
    final r = Random.secure();
    return base64UrlEncode(List<int>.generate(16, (_) => r.nextInt(256)));
  }

  /// Crea la cuenta e inicia sesión con ella. La huella no se toca aquí.
  Future<Cuenta> registrarCuenta({
    required String nombre,
    required String usuario,
    required String password,
  }) async {
    final lista = await cuentas();
    final sal = _nuevaSal();
    final c = Cuenta(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      nombre: nombre.trim(),
      usuario: usuario.trim().toLowerCase(),
      sal: sal,
      hash: _hash(sal, password),
    );
    lista.add(c);
    await _guardar(lista);
    await iniciarSesion(c.id);
    return c;
  }

  Future<bool> verificarPassword(String cuentaId, String password) async {
    final c = await cuentaPorId(cuentaId);
    if (c == null) return false;
    return c.hash == _hash(c.sal, password);
  }

  // ---------- Sesión ----------
  Future<String?> sesionId() async => (await _p).getString(_kSesionId);

  Future<Cuenta?> cuentaActual() async => cuentaPorId(await sesionId());

  Future<String?> ultimaCuentaId() async => (await _p).getString(_kUltimaId);

  Future<void> iniciarSesion(String id) async {
    final p = await _p;
    await p.setString(_kSesionId, id);
    await p.setString(_kUltimaId, id);
  }

  /// Cierra sesión pero conserva las cuentas (para poder cambiar de cuenta).
  Future<void> cerrarSesion() async => (await _p).remove(_kSesionId);

  // ---------- Huella (una sola cuenta) ----------
  Future<String?> cuentaConHuella() async => (await _p).getString(_kHuellaId);

  Future<void> vincularHuella(String cuentaId) async =>
      (await _p).setString(_kHuellaId, cuentaId);

  Future<void> desvincularHuella() async => (await _p).remove(_kHuellaId);

  Future<void> marcarHuellaOfrecida(String cuentaId) async {
    final lista = await cuentas();
    for (final c in lista) {
      if (c.id == cuentaId) c.huellaOfrecida = true;
    }
    await _guardar(lista);
  }
}
