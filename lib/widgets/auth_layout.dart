import 'package:flutter/material.dart';

/// Marco visual compartido por las pantallas de registro e inicio de sesión.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.titulo,
    required this.subtitulo,
    required this.child,
    this.icono = Icons.directions_run,
    this.onBack,
  });

  final String titulo;
  final String subtitulo;
  final IconData icono;
  final Widget child;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [cs.primary, cs.tertiary],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 40,
                          backgroundColor: cs.onPrimary.withValues(alpha: 0.2),
                          child: Icon(icono, size: 44, color: cs.onPrimary),
                        ),
                        const SizedBox(height: 16),
                        Text(titulo,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                color: cs.onPrimary, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        Text(subtitulo,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: cs.onPrimary.withValues(alpha: 0.9))),
                        const SizedBox(height: 24),
                        Card(
                          elevation: 6,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20)),
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: child,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (onBack != null)
                Positioned(
                  top: 4,
                  left: 4,
                  child: IconButton(
                    tooltip: 'Volver',
                    icon: Icon(Icons.arrow_back, color: cs.onPrimary),
                    onPressed: onBack,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
