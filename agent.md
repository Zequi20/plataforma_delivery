# Agent.md - Yapido Mobile (Flutter)

## Objetivo
Guía para construir una app mobile de pedidos en **Flutter** que consuma los microservicios:
`auth-svc`, `products-svc`, `orders-svc`, `notify-svc`.

El foco es: consistencia de arquitectura, manejo de auth/tokens, consumo de API, manejo de errores y
tiempo real (Socket.IO/FCM).

---

## Stack recomendado
- Flutter **stable** (Dart >= 3).
- HTTP: `dio` (+ interceptors) o `http` (si el proyecto es muy pequeño). Recomendado: **Dio**.
- Modelos: `freezed` + `json_serializable` (inmutables + parsing seguro).
- Estado: `riverpod` (recomendado) o `bloc` (si ya existe esa convención).
- Navegación: `go_router`.
- Persistencia: `flutter_secure_storage` (tokens), + `drift`/`hive` (cache opcional).
- Push: `firebase_messaging` (Android/iOS).
- Realtime: `socket_io_client` (Socket.IO v4 compatible).

## Convenciones (Dart/Flutter)
- Formato: `dart format .`
- Análisis: `flutter analyze`
- No loggear tokens ni PII (email/teléfono) en `release`.
- Preferir tipos explícitos en APIs públicas y `sealed/unions` para estados de UI.
- Errores de red/API deben mapearse a un tipo propio (`AppFailure`/`ApiFailure`) consumible por UI.

## Legibilidad de UI
- Mantener `build` del page/widget principal delgado; extraer secciones en widgets privados (`_Header`, `_Body`, `_ListItem`).
- Evitar anidamiento “cebolla”: preferir composición con widgets pequeños y callbacks en lugar de bloques largos inline.
- Separar estado/side-effects del layout: pasar datos y `VoidCallback`/`Future<void> Function()` a widgets de layout.
- Usar `const` donde aplique para reducir ruido y mejorar rendimiento.

---

## Apple Human Interface Guidelines (iOS/macOS)
Principios clave: **claridad**, **deferencia** y **profundidad**.

Guía práctica para Flutter:
- UI adaptativa: en Apple usar `Cupertino*` (controles, listas, navegación); en Android usar Material.
- Navegación iOS: preferir títulos grandes (`CupertinoSliverNavigationBar`) y transiciones/gestos nativos (`CupertinoPageRoute`).
- Formularios iOS: `CupertinoFormSection.insetGrouped` + `CupertinoTextFormFieldRow` (labels en `prefix`, sin bordes pesados).
- Listas iOS: `CupertinoListSection.insetGrouped` + `CupertinoListTile` (chevron con `CupertinoListTileChevron`).
- Feedback iOS: `CupertinoActivityIndicator` para carga; errores con mensajes claros (evitar `SnackBar` en iOS).
- Colores/tema: preferir `CupertinoColors` (dynamic) y soportar dark mode; no “hardcodear” colores de texto.
- Accesibilidad: respetar Dynamic Type (evitar tamaños fijos), targets táctiles >= 44pt, `Semantics` para botones críticos.
- Safe Areas: no dibujar contenido bajo notch/home indicator; usar `CupertinoPageScaffold`/`SafeArea`.

---

## Servicios a consumir (DEV local)
Base URLs por defecto (docker-compose + colección Postman):
- `AUTH_BASE_URL`: `http://localhost:3001/api/v1`
- `ORDERS_BASE_URL`: `http://localhost:3002/api/v1`
- `NOTIFY_BASE_URL`: `http://localhost:3003/api/v1`
- `PRODUCTS_BASE_URL`: `http://localhost:3004/api/v1`

### Colección Postman (ApiPedidos)
La colección define estas variables (defaults):
- `auth_base_url`: `http://localhost:3001/api/v1`
- `products_base_url`: `http://localhost:3004/api/v1`
- `orders_base_url`: `http://localhost:3002/api/v1`
- `notify_base_url`: `http://localhost:3003/api/v1`

Otras variables útiles (DEV):
- `seed_admin_email`: `admin@apipedidos.local`
- `seed_admin_password`: `ChangeMe123!`
- `auth_password`: `Password123!`
- `merchant_id`: `1`
- `device_platform`: `web` (en mobile usar `android`/`ios`)
- `product_currency`: `PYG`

OpenAPI/Swagger por servicio:
- Swagger UI: `http://localhost:<port>/docs`
- OpenAPI JSON: `http://localhost:<port>/openapi.json`

### Nota importante (emuladores)
- Android Emulator: `localhost` = el emulador. Usar `10.0.2.2` para apuntar al host.
  - Ej: `http://10.0.2.2:3001/api/v1`
- iOS Simulator: `localhost` suele funcionar.
- Dispositivo físico: usar la IP LAN del host (y exponer puertos).

### Config de ambientes
Preferir `--dart-define` o `.env` por flavor:
- `--dart-define=AUTH_BASE_URL=...` etc.
- No hardcodear URLs en código.

---

## Autenticación (auth-svc)
Endpoints base (relativos a `AUTH_BASE_URL`):
- `POST /auth/register` → `{ email, password, phone, role }` (**Idempotency-Key**)  
  - En Postman se usa para crear usuario admin: `role: "ADMIN"`.
- `POST /auth/login` → `{ email, password }`
- `POST /auth/refresh` → `{ refreshToken }`
- `POST /auth/logout` → `{ refreshToken }`
- `GET /auth/me?expand=...`
- `POST /introspect` → `{ token }`
- `POST /auth/password/reset/request` → `{ email }` (**Idempotency-Key**)
- `POST /auth/password/reset/confirm` → `{ token, newPassword }`
- `GET /health`

### Tokens
- Guardar `accessToken` y `refreshToken` en `flutter_secure_storage`.
- En requests a `products/orders/notify` usar:
  - `Authorization: Bearer <accessToken>`
- Refresh flow (regla):
  1) Si un request responde `401`, intentar **1 vez** `POST /auth/refresh`.
  2) Si refresh ok: persistir tokens y reintentar el request original.
  3) Si refresh falla: limpiar sesión y mandar a login.

### Control de sesión
- La app debe tener un `AuthRepository` con:
  - `signIn`, `register`, `refreshSession`, `signOut`, `getCurrentUser`.
- Mantener un “single-flight” para refresh (evitar 5 refresh paralelos).

### Usuarios (admin)
Endpoints (relativos a `AUTH_BASE_URL`):
- `GET /users?limit=&cursor=&userId=&expand=...` → paginado con `cursor`
- `PATCH /users/:userId?expand=...` → `{ email?, phone? }`
- `DELETE /users/:userId` → desactiva
- `POST /users/:userId/reactivate` → reactiva

### Roles (admin)
- `POST /roles/assign` → `{ userId, role }`
- `DELETE /roles/assign` → `{ userId, role }`

### Comercios (merchants)
En esta API, los comercios viven en `auth-svc` como `merchants`.
- `POST /merchants` → crear (requiere auth)
- `GET /merchants/:merchantId`
- `PATCH /merchants/:merchantId`
- `GET /merchants?limit=20` → listar (para pantalla de inicio)
- `DELETE /merchants/:merchantId`

### Couriers
- `POST /couriers` → crear perfil
- `GET /couriers/:courierId?expand=...`
- `PATCH /couriers/:courierId`
- `GET /couriers?limit=20&expand=...`
- `DELETE /couriers/:courierId`

---

## Productos (products-svc)
Endpoints base (relativos a `PRODUCTS_BASE_URL`):
- `POST /products` (**Idempotency-Key**) → `{ merchantId, sku, name, price, currency, available }`
- `GET /products?merchantId=&limit=...`
- `GET /products/:productId`
- `PATCH /products/:productId` → `{ name?, price?, available? }`
- `DELETE /products/:productId`
- `GET /health`

Paginación:
- Respuesta típica: `{ data: [...], cursor: <number|null> }`
- Para infinite scroll: pasar `cursor` del último item.

---

## Órdenes (orders-svc)
Endpoints base (relativos a `ORDERS_BASE_URL`):
- `POST /orders` → crear orden
- `GET /orders` → listar (paginado + `expand`)
- `GET /orders/:orderId` → detalle
- `PATCH /orders/:orderId/status` → cambio de estado (roles no-customer)
- `POST /orders/:orderId/assign` → asignar courier (roles merchant/admin)
- `DELETE /orders/:orderId` (admin)
- `GET /health`

### Crear orden (idempotencia)
Enviar header:
- `Idempotency-Key: <uuid>`

Regla:
- Generar un UUID por **intento lógico** de creación.
- Si hay retry por timeout/reintento del usuario, **reusar la misma key** para evitar duplicados.
- Si el servidor responde replay, puede venir `x-idempotent-replay: true`.

Body mínimo recomendado:
```json
{
  "merchantId": 1,
  "address": "Av. ...",
  "items": [{ "productId": 123, "quantity": 2 }],
  "notes": "..."
}
```

### Concurrencia (expectedVersion)
Al mutar (`/assign`, `/status`) se debe enviar `expectedVersion` (optimistic locking).
Regla:
- Usar siempre `version` de la última lectura/respuesta.
- Si hay `409`, refrescar la orden (`GET /orders/:id`) y pedir confirmación al usuario.

---

## Notificaciones (notify-svc)
Endpoints base (relativos a `NOTIFY_BASE_URL`):
- `POST /devices/register` → `{ fcmToken, platform: "android"|"ios"|"web" }`
- `DELETE /devices/:token`
- `POST /notify/test` (admin/dev) → enviar notificación de prueba a `userId`
- `GET /health`

Reglas:
- Registrar token al iniciar sesión y cuando Firebase lo rote.
- Al logout: intentar `DELETE /devices/:token` (best-effort) y limpiar storage local.

---

## Manejo de errores (RFC9457)
Los servicios responden `application/problem+json` con estructura:
- `type`, `title`, `status`, `detail`, `instance`
- Validaciones: `violations: [{ path, message, code }]`

Mapeo mínimo recomendado:
- `400` → errores de validación (mostrar primer `violation.message` si existe)
- `401` → sesión inválida/expirada (refresh o logout)
- `403` → permisos insuficientes
- `409` → conflicto (idempotencia / expectedVersion / regla de negocio)
- `429` → rate limit (mostrar “intenta más tarde” + backoff)
- `5xx` → error servidor (mensaje genérico + retry)

---

## Realtime (Socket.IO)
Hay gateways Socket.IO en:
- `orders-svc` (eventos de órdenes)
- `notify-svc` (eventos de notificación en-app)

### Config Socket.IO
- URL: mismo host/puerto del servicio (sin `/api/v1`).
- Path: `/ws` (default).
- Rooms/eventos (orders-svc):
  - Join por usuario: `socket.emit('users.join', { userId })`
  - Join por orden: `socket.emit('orders.join', { orderId: "<id>" })`
  - Eventos:
    - `order.created`, `order.assigned`, `order.updated` (por room de usuario)
    - `orders.updated` (por room de orden)

Rooms/eventos (notify-svc):
- `socket.emit('notifications.join', { userId })`
- Evento: `notifications.push`

Reglas:
- Conectar solo con sesión válida (access token vigente).
- Reintentos con backoff y reconexión al volver de background.
- No asumir ordering perfecto: siempre reconciliar con `GET /orders`/`GET /orders/:id` si la app estuvo offline.

---

## Estructura sugerida del proyecto
```
lib/
  app/                 # bootstrap, router, tema, DI
  core/
    config/            # env, build flavors
    http/              # Dio client, interceptors, errors
    realtime/          # socket clients
    storage/           # secure storage, cache
    utils/
  features/
    auth/
      data/ domain/ presentation/
    catalog/
      data/ domain/ presentation/
    cart/
      domain/ presentation/
    orders/
      data/ domain/ presentation/
    notifications/
      data/ presentation/
test/
```

---

## Checklist para PRs
- `flutter analyze` sin warnings nuevos.
- `dart format` aplicado.
- Errores del backend manejados y mostrados de forma usable.
- Tokens y datos sensibles solo en `secure_storage`.
- Los requests mutantes usan idempotencia cuando aplica (`POST /orders`).
- Paginación usa `cursor` del API y evita duplicados.
- Realtime: listeners se limpian (dispose) y no duplican subscripciones.
