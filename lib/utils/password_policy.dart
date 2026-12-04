class Requisito {
  const Requisito(this.texto, this.cumple);
  final String texto;
  final bool cumple;
}

/// Política de contraseñas: longitud, minúscula, mayúscula, número y carácter especial.
class PasswordPolicy {
  static const int minLongitud = 8;

  static List<Requisito> evaluar(String p) => [
        Requisito('Mínimo $minLongitud caracteres', p.length >= minLongitud),
        Requisito('Al menos una letra minúscula',
            RegExp(r'\p{Ll}', unicode: true).hasMatch(p)),
        Requisito('Al menos una letra MAYÚSCULA',
            RegExp(r'\p{Lu}', unicode: true).hasMatch(p)),
        Requisito('Al menos un número', RegExp(r'\d').hasMatch(p)),
        Requisito('Al menos un carácter especial (!@#\$%&*...)',
            RegExp(r'[^\p{L}\p{N}\s]', unicode: true).hasMatch(p)),
      ];

  static bool cumple(String p) => evaluar(p).every((r) => r.cumple);
}
