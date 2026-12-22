/// El pago con Webpay (Transbank) todavía NO está implementado: el trámite
/// con Transbank sigue pendiente. Mientras sea `false` la pestaña Pagos solo
/// ofrece subir el comprobante de una transferencia, que es el flujo real.
///
/// Al ponerlo en `true` aparece el botón "Pagar con Webpay" (hoy sin acción:
/// ver `onWebpay` en `PagosPage`) y la subida de comprobante pasa a ser un
/// enlace secundario.
const bool kWebpayHabilitado = false;
