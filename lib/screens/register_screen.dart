import 'package:flutter/material.dart';

import '../services/auth_storage.dart';
import '../utils/password_policy.dart';
import '../widgets/auth_layout.dart';
import 'home_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nombreCtl = TextEditingController();
  final _usuarioCtl = TextEditingController();
  final _passCtl = TextEditingController();
  final _pass2Ctl = TextEditingController();
  final _storage = AuthStorage();

  bool _ocultar = true;
  bool _guardando = false;
  String? _errorUsuario;

  Future<void> _crear() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _guardando = true);

    if (await _storage.existeUsuario(_usuarioCtl.text)) {
      setState(() {
        _guardando = false;
        _errorUsuario = 'Ese usuario ya está registrado';
      });
      _formKey.currentState!.validate();
      return;
    }

    await _storage.registrarCuenta(
      nombre: _nombreCtl.text,
      usuario: _usuarioCtl.text,
      password: _passCtl.text,
    );
    if (!mounted) return;
    // Entra normal a la cuenta recién creada; la huella se ofrece en Home.
    Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (_) => false);
  }

  @override
  void dispose() {
    _nombreCtl.dispose();
    _usuarioCtl.dispose();
    _passCtl.dispose();
    _pass2Ctl.dispose();
    super.dispose();
  }

  Widget _requisitos() {
    final cs = Theme.of(context).colorScheme;
    final reqs = PasswordPolicy.evaluar(_passCtl.text);
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final r in reqs)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 1.5),
                child: Row(children: [
                  Icon(r.cumple ? Icons.check_circle : Icons.radio_button_unchecked,
                      size: 18, color: r.cumple ? Colors.green : cs.outline),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(r.texto,
                        style: TextStyle(
                            fontSize: 13,
                            color: r.cumple ? Colors.green : cs.onSurfaceVariant)),
                  ),
                ]),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      titulo: 'Crea tu cuenta',
      subtitulo: 'Después de entrar podrás vincular tu huella.',
      onBack: Navigator.canPop(context) ? () => Navigator.pop(context) : null,
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nombreCtl,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                  labelText: 'Nombre',
                  prefixIcon: Icon(Icons.badge_outlined),
                  border: OutlineInputBorder()),
              validator: (v) =>
                  (v == null || v.trim().length < 2) ? 'Escribe tu nombre' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _usuarioCtl,
              autocorrect: false,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              onChanged: (_) {
                if (_errorUsuario != null) setState(() => _errorUsuario = null);
              },
              decoration: const InputDecoration(
                  labelText: 'Usuario o correo',
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder()),
              validator: (v) {
                if (_errorUsuario != null) return _errorUsuario;
                final t = v?.trim() ?? '';
                if (t.length < 3) return 'Mínimo 3 caracteres';
                if (t.contains(' ')) return 'No uses espacios';
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _passCtl,
              obscureText: _ocultar,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Contraseña',
                prefixIcon: const Icon(Icons.lock_outline),
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(_ocultar ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => _ocultar = !_ocultar),
                ),
              ),
              validator: (v) => PasswordPolicy.cumple(v ?? '')
                  ? null
                  : 'La contraseña no cumple los requisitos',
            ),
            _requisitos(),
            const SizedBox(height: 14),
            TextFormField(
              controller: _pass2Ctl,
              obscureText: _ocultar,
              onFieldSubmitted: (_) => _crear(),
              decoration: const InputDecoration(
                  labelText: 'Confirmar contraseña',
                  prefixIcon: Icon(Icons.lock_reset),
                  border: OutlineInputBorder()),
              validator: (v) =>
                  v != _passCtl.text ? 'Las contraseñas no coinciden' : null,
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: _guardando ? null : _crear,
                icon: _guardando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.check),
                label: const Text('Crear cuenta'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
