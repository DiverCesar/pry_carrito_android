# HTMLStore Android (`pry_carrito_android`)

![HTMLStore](lib/assets/img/logo.png)

> *De aquel primer proyecto web hecho a mano hace 3 semestres en `Pry_Carrito_Semi` (y aquel inolvidable easter egg de Gabo), pasando por la migración móvil `pry_carrito_movil`, hasta esta edición nativa Android en Flutter lista para producción y escalado hacia Google Play.*

---

## Arquitectura y Organización (`lib/` limpio + Android Nativo)

Todo el código Dart reside estrictamente dentro de `lib/` siguiendo **Clean Architecture + MVVM + Provider**:

```text
lib/
├── assets/img/            # Logos, banners PNG, categorías, productos PNG y activos locales
├── core/
│   ├── constants/         # Constantes de negocio, IVA (15%), estados de pedido y categorías
│   ├── errors/            # Excepciones tipadas (ValidationException, AuthException)
│   ├── services/          # Bridges nativos (GPS, Biometría, SQLite), FCM, Notificaciones y PDF
│   ├── theme/             # Paleta dual HTMLStore (Claro + Dark Carbón Metálico) y tokens 4px
│   └── utils/             # PasswordHasher (SHA-256 con salt aleatorio)
├── domain/
│   ├── entities/          # AppUser, Product, ProductGalleryImage, Order, PushNotificationItem
│   ├── repositories/      # Contratos abstractos AuthRepository, CatalogRepository, OrderRepository
│   └── usecases/          # PlaceOrderUseCase, UpdateOrderStatusUseCase
├── data/
│   ├── datasources/       # RestApiDatasource (cliente HTTP hacia backend_api)
│   └── repositories/      # Implementaciones con SQLite + respaldo local sin conexión
├── presentation/
│   ├── viewmodels/        # ThemeViewModel, AuthViewModel, StoreViewModel, CartViewModel, OrderViewModel, NotificationViewModel
│   ├── views/             # Splash (brillo metálico), Shell, Store, ProductDetail, Cart, Orders, Notifications, Auth, Profile
│   └── widgets/           # MetallicSheenOverlay, BannerCarousel, ProductCard, ProductFormSheet, NotificationBanner
└── routes/                # AppRoutes (transición FadeTransition y validación de argumentos)
```

---

## Funcionalidades Principales

1. **Sistema Visual Dual (`ThemeMode.system` + Cambio en Vivo):**
   - **Modo Claro:** Fondo `#FFFFFF` / `#F7F7F8`, bordes `#E6E6EA`, texto `#111114` y vino HTMLStore `#8E1C3A`.
   - **Modo Oscuro (Carbón Metálico):** Fondo `#0A0A0C`, tarjetas `#141417`, superficies elevadas `#1C1C21`, hairline `#2A2A32` y vino legible `#B8294F`.
   - Selector persistido en `Perfil -> Apariencia` (**Sistema**, **Claro**, **Oscuro**).
2. **Autenticación, Roles Reales y Privacidad:**
   - Almacenamiento en **SQLite (`HtmlStoreDbHelper`)** con **hash SHA-256 + salt criptográfico (`package:crypto`)** y campo `role` protegido (`customer` / `admin`), respaldado por reglas de seguridad en `firestore.rules`.
   - Cuentas iniciales preconfiguradas para evaluación:
     - **Cliente:** `cliente@htmlstore.ec` / `Cliente#2026`
     - **Administrador:** `admin@htmlstore.ec` / `Admin#2026`
3. **Integración Real de Hardware Android Nativo (`MainActivity.kt`):**
   - **Cámara y Galería (`image_picker`):** Toma o selecciona foto de perfil y fotos al crear/editar productos desde `ProductFormSheet`.
   - **GPS + Geocodificación (`LocationManager` + `Geocoder`):** Botón *"Usar mi ubicación actual"* en Registro, Edición de Perfil y Checkout a domicilio.
   - **Biometría del sistema (`BiometricPrompt`):** Verificación opcional antes de confirmar compras, configurable desde Perfil.
   - **Retroalimentación Háptica (`HapticFeedback`):** Respuesta táctil sutil en favoritos, menús contextuales y checkout.
   - **Notificaciones Push + Centro de Avisos (`FcmService` + `NotificationService`):** Alertas en barra de estado de Android, banner flotante no invasivo en primer plano e historial local gestionable.
   - **Factura PDF (`PdfInvoiceService` + `FileProvider`):** Comprobante con Subtotal, IVA 15% y Total visualizable o compartible desde el pedido.
4. **Menús Contextuales, Gestos y Responsividad:**
   - **Doble toque:** Alterna favoritos sobre cualquier tarjeta de producto.
   - **Swipe horizontal / `Dismissible`:** Galería deslizable en detalle de producto y eliminación por gesto en carrito.
   - **Menú contextual (`⋮` y pulsación prolongada):** Acciones rápidas en productos (cliente y admin), pedidos (PDF y cambio de estado para admin) y notificaciones.
   - **Diseño adaptativo:** `NavigationBar` en teléfonos y `NavigationRail` en pantallas amplias (`>= 760 dp`).

---

## Backend API REST + Push (`backend_api/`)

Servidor Node.js sin dependencias externas en `backend_api/server.js`:

```bash
cd backend_api
node server.js
```

Endpoints principales:
- `GET /api/health`
- `POST /api/auth/register` y `POST /api/auth/login`
- `GET /api/products`, `POST /api/products`
- `GET /api/orders`, `POST /api/orders` (inicia en `Registrado` y despacha notificación)
- `PATCH /api/orders/:id/status` (`Registrado` -> `En preparación` -> `Listo` -> `Entregado`)
- `GET /api/notifications`, `POST /api/notifications/send`
- `POST /api/devices/token` y `POST /api/devices/register-token`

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
