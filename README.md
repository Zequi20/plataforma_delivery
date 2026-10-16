# El Ponce driver

App móvil de repartidor de Múltiple El Ponce. Recibe ofertas de pedidos en tiempo real,
sincroniza su vencimiento con el reloj del servidor y permite aceptarlas o rechazarlas
antes de que el backend continúe con el siguiente repartidor.

Incluye:

- Login dedicado al rol `courier`, con errores en línea.
- Cuenta: nombre y teléfono editables (`PATCH /auth/me`), política de
  privacidad, cierre de sesión con confirmación y solicitud de baja.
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

Variables opcionales (cada enlace queda oculto en Cuenta mientras su valor está
vacío):

```env
# URL pública de la política de privacidad.
PRIVACY_POLICY_URL=
# Formulario web para pedir la baja de la cuenta. Google Play exige esta URL y
# la app la abre desde Cuenta > Eliminar mi cuenta.
ACCOUNT_DELETION_URL=
```

Las cuentas de repartidor no se eliminan desde la app: `DELETE /auth/me`
responde 409 para el rol `COURIER` y la baja la hace un administrador. Por eso
"Eliminar mi cuenta" explica el proceso y abre `ACCOUNT_DELETION_URL`.

Para generar el APK release con estas mismas URLs (solo para pruebas locales):

```bash
flutter build apk --release --dart-define-from-file=.env
```

## Publicación en Google Play

Play solo acepta App Bundles firmados con la clave de subida. Crea el keystore
una vez, guárdalo junto con sus contraseñas fuera del repositorio (las
actualizaciones deben firmarse con la misma clave) y configúralo en
`android/key.properties`:

```bash
cp android/key.properties.example android/key.properties   # y complétalo
flutter build appbundle --release --dart-define-from-file=.env
```

Sin `android/key.properties`, `flutter build appbundle` se detiene con un error
en lugar de generar un bundle firmado con la clave de debug. Sube `version` en
`pubspec.yaml` (el número después de `+` es el `versionCode`) antes de cada
envío.

`PRIVACY_POLICY_URL` y `ACCOUNT_DELETION_URL` apuntan a las páginas que sirve
auth-svc (`<host de auth>/legal/privacidad` y `<host de auth>/legal/eliminar-cuenta`);
las mismas URLs se cargan en Play Console.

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
