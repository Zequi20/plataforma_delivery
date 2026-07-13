# y4pido_repartidor

Plantilla Flutter para el portal mobile del repartidor de Y4Pido.

Incluye:

- Login dedicado al rol `courier`.
- Dashboard de turno con disponibilidad, entregas activas y metricas del dia.
- Centro preliminar de notificaciones para avisos de entregas asignadas.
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
