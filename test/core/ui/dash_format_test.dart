import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/ui/dash_format.dart';

void main() {
  test('formatClp agrega separador de miles', () {
    expect(formatClp(0), '\$0');
    expect(formatClp(850), '\$850');
    expect(formatClp(1000), '\$1.000');
    expect(formatClp(45000), '\$45.000');
    expect(formatClp(1250000), '\$1.250.000');
    expect(formatClp(-35000), '-\$35.000');
    expect(formatClp(1999.6), '\$2.000');
  });
}
