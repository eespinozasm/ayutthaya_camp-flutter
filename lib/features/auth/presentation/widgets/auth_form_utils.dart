import 'package:flutter/widgets.dart';

/// Devuelve el [FormFieldState] de texto que vive bajo [context] (por
/// ejemplo el del `TextFormField` interno de un `DashTextField` envuelto en
/// un widget con GlobalKey), o null si no hay.
///
/// `DashTextField` es un StatelessWidget: su GlobalKey no da acceso al estado
/// del FormField. Esta búsqueda permite seguir usando `hasError`/`validate()`
/// por campo (scroll al primer error, revalidar "Confirmar") sin tocar la
/// primitiva compartida.
FormFieldState<String>? findFormFieldState(BuildContext? context) {
  if (context == null) return null;
  FormFieldState<String>? found;

  void visit(Element element) {
    if (found != null) return;
    if (element is StatefulElement && element.state is FormFieldState<String>) {
      found = element.state as FormFieldState<String>;
      return;
    }
    element.visitChildren(visit);
  }

  (context as Element).visitChildren(visit);
  return found;
}
