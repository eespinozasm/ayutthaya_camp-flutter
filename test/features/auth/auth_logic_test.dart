import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/auth/presentation/widgets/auth_logic.dart';
import 'package:ayutthaya_camp/utils/validators.dart';

void main() {
  group('passwordRequirements', () {
    test('devuelve las tres reglas en orden, con el largo de Validators', () {
      final rules = passwordRequirements('');
      expect(rules.map((r) => r.label), [
        '${Validators.passwordMinLength}+ caracteres',
        'Mayúscula',
        'Letras y números',
      ]);
      expect(rules.every((r) => !r.met), isTrue);
    });

    test('marca solo las reglas que se cumplen', () {
      // Solo minúsculas y largo corto.
      var rules = passwordRequirements('abc');
      expect(rules.map((r) => r.met), [false, false, false]);

      // Letras + mayúscula, pero sin número ni largo.
      rules = passwordRequirements('Abc');
      expect(rules.map((r) => r.met), [false, true, false]);

      // Largo suficiente solo con minúsculas y números.
      rules = passwordRequirements('abcdefghi1');
      expect(rules.map((r) => r.met), [true, false, true]);

      // Todo cumplido.
      rules = passwordRequirements('Abcdefghi1');
      expect(rules.map((r) => r.met), [true, true, true]);
    });

    test('evalúa sobre el valor con trim, como el login/registro', () {
      final espacios = ' ' * (Validators.passwordMinLength + 2);
      expect(passwordRequirements(espacios).first.met, isFalse);
      expect(passwordRequirements(null).any((r) => r.met), isFalse);
    });

    test('todos los chips en verde equivalen a una contraseña válida', () {
      const muestras = [
        '',
        'abc',
        'Abc',
        'abcdefghij',
        'ABCDEFGHIJ',
        '1234567890',
        'Abcdefghi1',
        'abcdefghi1',
        'ABCDEFGHI1',
        'Contraseña1234',
        '  Abcdefghi1  ',
        'Ab1',
      ];
      for (final m in muestras) {
        expect(
          passwordRequirementsMet(m),
          Validators.validatePassword(m) == null,
          reason: 'desfase entre chips y validación con "$m"',
        );
      }
    });
  });

  group('mensajes de error', () {
    test('login', () {
      expect(loginErrorMessage('user-not-found'), 'Usuario no encontrado');
      expect(loginErrorMessage('wrong-password'), 'Contraseña incorrecta');
      expect(loginErrorMessage('invalid-email'), 'Email inválido');
      expect(
        loginErrorMessage('too-many-requests'),
        'Demasiados intentos, inténtalo más tarde',
      );
      expect(loginErrorMessage('otro'), 'Error de autenticación');
    });

    test('registro', () {
      expect(
        registerErrorMessage('email-already-in-use'),
        'Ese correo ya está registrado. Intenta iniciar sesión.',
      );
      expect(registerErrorMessage('invalid-email'), 'El correo no es válido');
      expect(
        registerErrorMessage('weak-password'),
        'La contraseña es muy débil',
      );
      expect(
        registerErrorMessage('network-request-failed'),
        'Sin conexión. Revisa tu internet e intenta de nuevo.',
      );
      expect(
        registerErrorMessage('too-many-requests'),
        'Demasiados intentos. Espera unos minutos e intenta de nuevo.',
      );
      expect(
        registerErrorMessage('otro'),
        'No se pudo crear la cuenta. Intenta de nuevo.',
      );
    });

    test('cambio obligatorio de contraseña', () {
      expect(
        forcePasswordErrorMessage('requires-recent-login'),
        'Por seguridad, vuelve a iniciar sesión e inténtalo de nuevo.',
      );
      expect(
        forcePasswordErrorMessage('weak-password'),
        'La contraseña es muy débil.',
      );
      expect(
        forcePasswordErrorMessage('otro'),
        'No se pudo cambiar la contraseña. Intenta de nuevo.',
      );
    });

    test('beta', () {
      expect(betaErrorMessage('invalid-argument'), 'Correo inválido');
      expect(
        betaErrorMessage('resource-exhausted'),
        'Demasiadas solicitudes, inténtalo más tarde',
      );
      expect(betaErrorMessage('otro'), 'No se pudo completar la inscripción');
    });
  });

  group('validadores', () {
    test('correo de recuperar contraseña', () {
      expect(validateResetEmail(null), 'Por favor ingresa tu email');
      expect(validateResetEmail(''), 'Por favor ingresa tu email');
      expect(validateResetEmail('sin-arroba'), 'Email inválido');
      expect(validateResetEmail('a@b'), 'Email inválido');
      expect(validateResetEmail('juan@correo.cl'), isNull);
    });

    test('login', () {
      expect(validateLoginEmail(''), 'Ingresa tu email');
      expect(validateLoginEmail(null), 'Ingresa tu email');
      expect(validateLoginEmail('x'), isNull);
      expect(validateLoginPassword('12345'), 'Mínimo 6 caracteres');
      expect(validateLoginPassword(null), 'Mínimo 6 caracteres');
      expect(validateLoginPassword('123456'), isNull);
    });
  });

  group('mustBlockUnverifiedLogin', () {
    bool block({
      bool hasUser = true,
      bool verified = false,
      bool admin = false,
      String email = 'ana@test.cl',
    }) => mustBlockUnverifiedLogin(
      hasUser: hasUser,
      emailVerified: verified,
      isAdmin: admin,
      email: email,
    );

    test('bloquea a un alumno sin verificar', () {
      expect(block(), isTrue);
    });

    test('deja pasar a verificados, admins y cuentas admin*', () {
      expect(block(verified: true), isFalse);
      expect(block(admin: true), isFalse);
      expect(block(email: 'admin@ayutthaya.com'), isFalse);
    });

    test('sin usuario no bloquea (el login ya falló antes)', () {
      expect(block(hasUser: false), isFalse);
    });
  });

  group('faltaSexo', () {
    test('alumno sin sexo: falta', () {
      expect(faltaSexo(role: 'student', sex: null), isTrue);
      expect(faltaSexo(role: 'student', sex: ''), isTrue);
      expect(faltaSexo(role: 'student', sex: 'otro'), isTrue);
    });

    test('alumno con sexo válido: no falta', () {
      expect(faltaSexo(role: 'student', sex: 'female'), isFalse);
      expect(faltaSexo(role: 'student', sex: 'male'), isFalse);
    });

    test('admin nunca lo necesita (no agenda)', () {
      expect(faltaSexo(role: 'admin', sex: null), isFalse);
    });
  });
}
