# HTMLStore Android `v1.2.4` (`pry_carrito_android`)

![HTMLStore](lib/assets/img/logo.png)

> *De aquel primer proyecto web hecho a mano hace 3 semestres en `Pry_Carrito_Semi` (y aquel inolvidable easter egg de Gabo), pasando por la migración móvil `pry_carrito_movil`, hasta esta edición nativa Android en Flutter (`v1.2.4+4`) integrada con **Firebase Auth, Google OAuth 2.0, Cloud Firestore, FCM y Factura PDF Vectorial con logo HTMLStore**.*

---

## Arquitectura y Organización (`lib/` limpio + Firebase + Android Nativo)

Todo el código Dart reside estrictamente dentro de `lib/` siguiendo **Clean Architecture + MVVM + Provider**:

```text
lib/
├── assets/img/            # Logos, banners PNG, categorías, productos PNG y activos locales
├── core/
│   ├── constants/         # Versión 1.2.4+4, IVA (15%), estados de pedido y tópico htmlstore_offers
│   ├── errors/            # Excepciones tipadas (ValidationException, AuthException)
│   ├── services/          # FirebaseMessaging (FCM), GPS/Geocoder, Biometría, Háptica, SQLite y PDF
│   ├── theme/             # Paleta dual HTMLStore (Claro + Dark Carbón Metálico) y tokens 4px
│   └── utils/             # PasswordHasher (SHA-256 con salt aleatorio)
├── domain/
│   ├── entities/          # AppUser, Product, ProductGalleryImage, Order, PushNotificationItem
│   ├── repositories/      # Contratos abstractos AuthRepository, CatalogRepository, OrderRepository
│   └── usecases/          # PlaceOrderUseCase, UpdateOrderStatusUseCase
├── data/
│   ├── datasources/       # RestApiDatasource (InternetAddress lookup + API REST opcional)
│   └── repositories/      # Firebase Auth / Google Sign-In + Cloud Firestore + respaldo SQLite
├── presentation/
│   ├── viewmodels/        # ThemeViewModel, AuthViewModel, StoreViewModel, CartViewModel, OrderViewModel, NotificationViewModel
│   ├── views/             # Splash, Shell (PopScope), Store, ProductDetail, Cart, Orders, Notifications, Auth, Profile, Settings
│   └── widgets/           # MetallicSheenOverlay, BannerCarousel, ProductCard, ProductFormSheet, NotificationBanner
└── routes/                # AppRoutes (FadeTransition, /settings y validación de argumentos)
```

---

## Novedades de la Versión `v1.2.4`

1. **Estabilidad de Modales y Auditoría Completa de Botones (`v1.2.4+4`):**
   - Refactorización de todos los `showModalBottomSheet` y `showDialog` con formularios (`_EditProfileSheet`, `_ChangePasswordDialog`, `_DeleteAccountDialog`, `_AddressEditSheet`, `_StockEditDialog`, `_ForgotPasswordDialog`) a `StatefulWidget` dedicados cuyo `State.dispose()` libera los `TextEditingController` tras finalizar las animaciones de cierre, erradicando la aserción `_dependents.isEmpty`.
   - Auditoría integral de botones y diálogos en `SettingsView`, `ProfileView`, `StoreView`, `CartView` (descarga/compartido PDF antes de cerrar el carrito) y `OrdersView`, garantizando confirmación visual inmediata con `SnackBar`.
2. **Firebase Real en Producción (`htmlstore-espe-movil`):**
   - **Firebase Auth + Google Sign-In (`google_sign_in 7.2.0`):** Inicio con correo/contraseña, botón *"Continuar con Google"* y recuperación por *"¿Olvidaste tu contraseña?"*.
   - **Cloud Firestore (`users`, `products`, `orders`, `users/{uid}/notifications`, `broadcast_notifications`, `deviceTokens`):** Catálogo, pedidos en vivo (`.snapshots()`) y bandejas privadas sincronizadas con reglas estrictas en `firestore.rules`.
   - **FCM Segmentado + Tópicos + Registro Directo:** Obtención garantizada de token mediante `register()` con respaldo automático a `getToken()`, notificaciones privadas por usuario y tópico global `htmlstore_offers`.
3. **Factura PDF Vectorial con Marca HTMLStore (`MainActivity.kt` + `PdfInvoiceService`):**
   - Renderizado nativo Android con `PdfDocument`, isotipo `logo.png`, cabecera vino `#8E1C3A`, tarjetas segmentadas de cliente/entrega, tabla de artículos, totales con IVA 15% y soporte UTF-8 / WinAnsi completo para tildes y `ñ`.
4. **Pantalla de Perfil Limpia + Ajustes Dedicados (`SettingsView`):**
   - En `Perfil`: cabecera de usuario, accesos rápidos (*Mis pedidos*, *Favoritos*, *Direcciones guardadas*, *Ajustes*) e ícono de engranaje superior derecho.
   - En `Ajustes`: secciones *Cuenta y seguridad*, *Apariencia y experiencia* (tema + háptica), *Notificaciones* (permiso Android + ofertas), *Almacenamiento y datos* (limpiar caché temporal) y *Estado de la nube y acerca de* (ping en vivo a Firestore, proyecto, token FCM copiable y versión `HTMLStore v1.2.4 (Build 4)`).
5. **Gramática Gestual Completa (Heurísticas de Nielsen):**
   - **Avisos:** `Dismissible` bidireccional (derecha elimina con *Deshacer* 5s; izquierda navega al pedido sin borrar), toque simple y menú contextual (`⋮` / pulsación prolongada).
   - **Tienda:** Doble toque en tarjeta para favoritos con `AnimatedScale`, pulsación prolongada / `⋮`, y `RefreshIndicator`.
   - **Detalle:** `PageView` horizontal + visor ampliado con `InteractiveViewer` (pellizcar para zoom).
   - **Carrito:** `Dismissible` con *Deshacer* 5s.
   - **Navegación global (`PopScope`):** Desde cualquier pestaña secundaria vuelve a *Tienda*; en *Tienda*, doble toque para salir.
6. **Backend API REST + FCM (`backend_api/server.js`):**
   - Incluye `POST /api/notifications/broadcast` hacia el tópico `htmlstore_offers`, además de `POST /api/orders`, `PATCH /api/orders/:id/status` y `POST /api/notifications/send`.

---

## Ejecución y Pruebas

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

---

## Créditos y Licencia

Proyecto académico evolucionado desde la línea base de **César Galarza, Jilmar Calderón y Michael Simbaña** (ESPE), junto con las mejoras móviles de **César Galarza, Juan Gutiérrez y Sariel Peralta**.
Licencia MIT.
