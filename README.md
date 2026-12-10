# HTMLStore Android (`pry_carrito_android`)

![HTMLStore · Gabo Edition](lib/assets/img/gabo_easter_egg.png)

> *De aquel primer proyecto web hecho a mano hace 3 semestres en `Pry_Carrito_Semi` (y aquel inolvidable easter egg de Gabo al pasar el mouse por el logo), pasando por la migración móvil `pry_carrito_movil`, hasta esta edición nativa Android en Flutter lista para escalar hacia Google Play.*

---

## Arquitectura y Organización (`lib/` limpio + Android Nativo)

Todo el código Dart reside estrictamente dentro de `lib/` siguiendo **Clean Architecture + MVVM + Provider**:

```text
lib/
├── assets/img/            # Logos, banners PNG, categorías, productos PNG y gabo_easter_egg.png
├── core/
│   ├── constants/         # Paleta original HTMLStore (#0E0A1D, #BC3A61, #2CACCE, #D09641) y constantes
│   ├── errors/            # Excepciones tipadas (ValidationException, AuthException)
│   ├── services/          # Bridges nativos (Hardware, SQLite), Notificaciones Locales y Generador PDF
│   └── utils/             # PasswordHasher (SHA-256 con salt aleatorio)
├── domain/
│   ├── entities/          # AppUser, Product, ProductGalleryImage, Order, PushNotificationItem
│   ├── repositories/      # Contratos abstractos AuthRepository, CatalogRepository, OrderRepository
│   └── usecases/          # PlaceOrderUseCase, UpdateOrderStatusUseCase
├── data/
│   ├── datasources/       # RestApiDatasource (cliente HTTP hacia backend_api)
│   └── repositories/      # Implementaciones con SQLite + fallback automático sin conexión
├── presentation/
│   ├── theme/             # AppTheme Cyber-Gaming (BeveledRectangleBorder, alto contraste)
│   ├── viewmodels/        # AuthViewModel, CatalogViewModel, OrderViewModel (ChangeNotifier)
│   ├── views/             # Splash, MainShell, Products, ProductDetail, Cart, Orders, Notifications, Auth/Perfil, Admin
│   └── widgets/           # CyberHudFrame, ProductCard (menú contextual), BannerCarousel (parallax)
└── routes/                # AppRoutes (rutas nombradas con validación estricta de arguments)
```

---

## Mejoras Clave frente a `Pry_Carrito_Semi` y `pry_carrito_movil`

1. **Seguridad de Roles y Autenticación Real (Adiós comparación de texto):**
   - Se eliminó la comparación insegura de texto (`admini@gmail.com`) heredada de `main.js`.
   - Ahora los usuarios se almacenan en **SQLite (`HtmlStoreDbHelper`)** con **hash SHA-256 + salt criptográfico (`package:crypto`)** y campo `role` protegido (`customer` / `admin`), respaldado por reglas de seguridad en `firestore.rules`.
   - Cuentas de prueba preconfiguradas:
     - **Cliente:** `cliente@htmlstore.ec` / `Cliente#2026`
     - **Administrador:** `admin@htmlstore.ec` / `Admin#2026`
2. **Integración Real de Hardware Android Nativo (`MainActivity.kt`):**
   - **Cámara y Galería (`image_picker`):** Toma o sube foto de perfil al registrarte o desde tu Perfil, y captura fotos reales al crear/editar productos en el Panel Admin.
   - **Giroscopio y Acelerómetro (`SensorManager` via `EventChannel`):** Parallax HUD en vivo en el carrusel principal + **Shake Deal** (agita el teléfono para desbloquear una oferta destacada).
   - **Biometría / PIN del dispositivo (`BiometricPrompt`):** Confirmación biométrica opcional antes de pagar.
   - **Motor Háptico (`VibrationEffect`):** Pulsos calibrados en favoritos, carrito, swipe y compra.
   - **Notificaciones Push + Tray (`flutter_local_notifications`):** Alertas reales en la barra de estado de Android y buzón interno de notificaciones.
   - **Generación y Compartición de Factura PDF (`PdfInvoiceService` + `FileProvider`):** Comprobante PDF real con desglose de Subtotal + IVA 15% + Total, compartible por WhatsApp/Gmail/Drive.
3. **Menús Contextuales, Gestos y Responsividad:**
   - **Gesto 1:** Doble toque en tarjeta para alternar favoritos (`CatalogViewModel`).
   - **Gesto 2:** Deslizamiento horizontal `PageView` en la galería de detalle.
   - **Gesto 3:** `Dismissible` en carrito para eliminar artículos deslizando.
   - **Menús contextuales:** Menú `⋮` y presión prolongada (`onLongPress`) en tarjetas de producto y pedidos (`Ver ficha`, `Favorito`, `Copiar SKU`, `Abrir/Compartir PDF`).
   - **Responsive:** `LayoutBuilder` + `NavigationRail` en tablets + `FittedBox` en botones para evitar desbordamientos en pantallas pequeñas.
4. **Easter Egg de Gabo:**
   - Toca 3 veces (o mantén presionado) el logo de **HTMLStore** en la barra superior para invocar a **Gabo** (`lib/assets/img/gabo_easter_egg.png`).

---

## Backend API REST + Push (`backend_api/`)

Incluye servidor Node.js sin dependencias externas en `backend_api/server.js`:

```bash
cd backend_api
node server.js
```

Endpoints disponibles:
- `GET /api/health`
- `POST /api/auth/register` y `POST /api/auth/login`
- `GET /api/products`, `POST /api/products`
- `GET /api/orders`, `POST /api/orders` (inicia en `Registrado` y despacha Push)
- `PATCH /api/orders/:id/status` (`Registrado` -> `En preparación` -> `Listo` -> `Entregado` + Push)
- `GET /api/notifications`, `POST /api/notifications/send`
- `POST /api/devices/register-token`

---

## Ejecución y Pruebas

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

Consulta [FIREBASE_CONNECT.md](FIREBASE_CONNECT.md) para enlazar tu proyecto en Firebase Console y [PLAY_STORE_COMPLIANCE.md](PLAY_STORE_COMPLIANCE.md) para la lista de verificación previa a Google Play.

---

## Créditos y Licencia

Proyecto académico evolucionado desde la línea base de **César Galarza, Jilmar Calderón y Michael Simbaña** (ESPE), junto con las mejoras móviles de **César Galarza, Juan Gutiérrez y Sariel Peralta**.
Licencia MIT.
