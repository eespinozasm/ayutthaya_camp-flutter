import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_perfil_logic.dart';

void main() {
  group('adminPerfilInicial', () {
    test('usa la primera letra del correo en mayúscula', () {
      expect(adminPerfilInicial('admin@ayutthaya.com'), 'A');
      expect(adminPerfilInicial('felipe@x.cl'), 'F');
    });

    test('sin correo (o vacío) cae a "A"', () {
      expect(adminPerfilInicial(null), 'A');
      expect(adminPerfilInicial(''), 'A');
      expect(adminPerfilInicial('   '), 'A');
    });
  });

  group('adminPerfilNombre', () {
    test('muestra el displayName', () {
      expect(adminPerfilNombre('Camila Rojas'), 'Camila Rojas');
    });

    test('sin displayName muestra "Administrador"', () {
      expect(adminPerfilNombre(null), 'Administrador');
      expect(adminPerfilNombre(''), 'Administrador');
      expect(adminPerfilNombre('  '), 'Administrador');
    });
  });
}
