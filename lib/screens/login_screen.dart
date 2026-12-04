import 'package:flutter/material.dart';

import '../services/auth_storage.dart';
import '../services/biometric_service.dart';
import '../widgets/auth_layout.dart';
import 'home_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.biometriaAutomatica = false,
    this.mostrarSelector = false,
  });

  /// Pide la huella al abrir (si la cuenta seleccionada la tiene vinculada).
  final bool biometriaAutomatica;

  /// Abre de inmediato el selector de cuentas (al usar "Cambiar de cuenta").
  final bool mostrarSelector;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passCtl = TextEditingController();
  final _storage = AuthStorage();
  final _bio = BiometricService();

  List<Cuenta> _cuentas = [];
  Cuenta? _cuenta;
  String? _huellaId;
  bool _huellaDisponible = false;
  bool _modoPassword = true;
  bool _cargando = true;
  bool _ocupado = false;
  bool _ocultar = true;
  String? _error;

  /// La huella solo sirve para la cuenta vinculada y si el sensor está disponible.
  bool get _huellaLista =>
      _cuenta != null && _cuenta!.id == _huellaId && _huellaDisponible;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final cuentas = await _storage.cuentas();
    if (!mounted) return;
    if (cuentas.isEmpty) {
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => const RegisterScreen()));
      return;
    }
    final huellaId = await _storage.cuentaConHuella();
    final disponible = huellaId != null && await _bio.disponible();
    final ultimaId = await _storage.ultimaCuentaId();
    final selId = ultimaId ?? huellaId;
    final cuenta = cuentas.firstWhere((c) => c.id == selId, orElse: () => cuentas.first);
    if (!mounted) return;

    setState(() {
      _cuentas = cuentas;
      _huellaId = huellaId;
      _huellaDisponible = disponible;
      _cuenta = cuenta;
      _cargando = false;
      _modoPassword = !_huellaLista;
      if (cuenta.id == huellaId && !disponible) {
        _error = 'La huella no está disponible en este dispositivo. Usa tu contraseña.';
      }
    });

    if (widget.mostrarSelector) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _abrirSelector());
    } else if (widget.biometriaAutomatica && _huellaLista) {
      _entrarConHuella();
    }
  }

  void _snack(String t, {bool ok = true}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(t), backgroundColor: ok ? Colors.green : Colors.red));
  }

  Future<void> _abrirHome() async {
    await _storage.iniciarSesion(_cuenta!.id);
    if (!mounted) return;
    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => const HomeScreen()));
  }

  Future<void> _entrarConHuella() async {
    if (_ocupado || !_huellaLista) return;
    setState(() {
      _ocupado = true;
      _error = null;
    });
    final r = await _bio.autenticar('Valida tu huella para entrar como ${_cuenta!.nombre}');
    if (!mounted) return;
    if (r.exito) {
      _snack(r.mensaje);
      await _abrirHome();
    } else {
      _snack(r.mensaje, ok: false);
      setState(() {
        _ocupado = false;
        _error = r.mensaje;
      });
    }
  }

  Future<void> _entrarConPassword() async {
    if (!_formKey.currentState!.validate() || _ocupado) return;
    setState(() {
      _ocupado = true;
      _error = null;
    });
    final ok = await _storage.verificarPassword(_cuenta!.id, _passCtl.text);
    if (!mounted) return;
    if (ok) {
      await _abrirHome();
    } else {
      setState(() {
        _ocupado = false;
        _error = 'Contraseña incorrecta';
      });
    }
  }

  void _seleccionar(Cuenta c) {
    setState(() {
      _cuenta = c;
      _passCtl.clear();
      _error = null;
      _modoPassword = !_huellaLista;
    });
  }

  Future<void> _abrirSelector() async {
    if (!mounted) return;
    final accion = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Elige una cuenta',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            for (final c in _cuentas)
              ListTile(
                leading: CircleAvatar(child: Text(c.inicial)),
                title: Text(c.nombre),
                subtitle: Text(c.usuario),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (c.id == _huellaId)
                    const Icon(Icons.fingerprint, color: Colors.green),
                  if (c.id == _cuenta?.id) const Icon(Icons.check),
                ]),
                onTap: () => Navigator.pop(ctx, c),
              ),
            const Divider(),
            ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person_add)),
              title: const Text('Agregar cuenta nueva'),
              onTap: () => Navigator.pop(ctx, 'nueva'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (accion is Cuenta) {
      _seleccionar(accion);
    } else if (accion == 'nueva') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen()));
    }
  }

  @override
  void dispose() {
    _passCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      titulo: _cuenta == null ? 'Fitness App' : 'Hola, ${_cuenta!.nombre}',
      subtitulo:
          _modoPassword ? 'Inicia sesión para continuar' : 'Usa tu huella para entrar',
      icono: _modoPassword ? Icons.lock_open : Icons.fingerprint,
      child: _cargando
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()))
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _tarjetaCuenta(),
                const SizedBox(height: 18),
                _modoPassword ? _formPassword() : _vistaHuella(),
              ],
            ),
    );
  }

  Widget _tarjetaCuenta() {
    final c = _cuenta!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(children: [
        CircleAvatar(child: Text(c.inicial)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.nombre, style: const TextStyle(fontWeight: FontWeight.bold)),
              Text(c.usuario,
                  style: Theme.of(context).textTheme.bodySmall,
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        TextButton(onPressed: _abrirSelector, child: const Text('Cambiar')),
      ]),
    );
  }

  Widget _vistaHuella() {
    final cs = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkResponse(
          onTap: _ocupado ? null : _entrarConHuella,
          radius: 70,
          child: CircleAvatar(
            radius: 54,
            backgroundColor: cs.primaryContainer,
            child: _ocupado
                ? const CircularProgressIndicator()
                : Icon(Icons.fingerprint, size: 70, color: cs.primary),
          ),
        ),
        const SizedBox(height: 14),
        const Text('Toca el ícono y coloca tu dedo en el sensor'),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: cs.error)),
        ],
        const SizedBox(height: 10),
        TextButton.icon(
          onPressed: () => setState(() {
            _modoPassword = true;
            _error = null;
          }),
          icon: const Icon(Icons.password),
          label: const Text('Usar contraseña'),
        ),
      ],
    );
  }

  Widget _formPassword() {
    final cs = Theme.of(context).colorScheme;
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: _passCtl,
            obscureText: _ocultar,
            onFieldSubmitted: (_) => _entrarConPassword(),
            decoration: InputDecoration(
              labelText: 'Contraseña',
              prefixIcon: const Icon(Icons.lock_outline),
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(_ocultar ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _ocultar = !_ocultar),
              ),
            ),
            validator: (v) =>
                (v == null || v.isEmpty) ? 'Escribe tu contraseña' : null,
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: cs.error)),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: _ocupado ? null : _entrarConPassword,
              icon: _ocupado
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.login),
              label: const Text('Iniciar sesión'),
            ),
          ),
          if (_huellaLista)
            TextButton.icon(
              onPressed: () {
                setState(() {
                  _modoPassword = false;
                  _error = null;
                });
                _entrarConHuella();
              },
              icon: const Icon(Icons.fingerprint),
              label: const Text('Usar huella'),
            ),
          TextButton.icon(
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const RegisterScreen())),
            icon: const Icon(Icons.person_add_alt),
            label: const Text('Crear cuenta nueva'),
          ),
        ],
      ),
    );
  }
}
