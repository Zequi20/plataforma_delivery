# y4pido_repartidor

Portal mobile del repartidor de Y4Pido. Recibe ofertas de pedidos en tiempo real,
sincroniza su vencimiento con el reloj del servidor y permite aceptarlas o rechazarlas
antes de que el backend continúe con el siguiente repartidor.

Incluye:

- Login dedicado al rol `courier`.
- Dashboard de turno con disponibilidad, entregas activas y metricas del dia.
- Ofertas con cuenta regresiva, recuperación REST y acciones de aceptar o rechazar.
- Centro de notificaciones para ofertas y entregas asignadas.
- Avance de estados de entrega: retiro, salida al cliente y entrega.
- Captura de ubicacion con `geolocator`.
- Repositorio API preparado para `auth-svc` y `orders-svc`.
- Repositorio fake para tests y desarrollo de UI sin backend.

## Variables de entorno

Copia `.env.example` a `.env` y ajusta las URLs segun tu ambiente.

```bash
cp .env.example .env
flutter run --dart-define-from-file=.env
```

En Android Emulator usa `10.0.2.2` para apuntar al host.

Para generar el APK release con estas mismas URLs:

```bash
flutter build apk --release --dart-define-from-file=.env
```

## Comandos utiles

```bash
flutter pub get
dart format .
flutter analyze
flutter test
```

## Pruebas de regresion

La suite de regresion recorre las ofertas y el ciclo completo de entrega para
pedidos de catalogo y pedidos libres, incluida la confirmacion de precio de
estos ultimos.

```bash
flutter test test/regression
```

## Mensajería operativa al cliente

En el detalle de una entrega `ASSIGNED` o `PICKED_UP`, el Driver dispone del
selector de mensajes predefinidos y de la opción `Otro mensaje` (hasta 300
caracteres). El envío solicita confirmación, muestra estado de carga/éxito y
evita solicitudes duplicadas. La API usa `POST /orders/{orderId}/messages`;
los errores de permisos, estado del pedido, validación y conectividad se
traducen a mensajes seguros para la interfaz.
