# Arquitectura y Diseño Técnico — HTMLStore `v1.2.4` (`pry_carrito_android`)

## 1. Estructura y Versión del Proyecto

- **Versión:** `1.2.4+4` (`HTMLStore v1.2.4 (Build 4)`)
- **Paquete Android (`applicationId`):** `com.htmlstore.pry_carrito_android`
- **Arquitectura:** Clean Architecture (`core`, `domain`, `data`, `presentation`, `routes`) + **MVVM (`Provider`)** + **Firebase Cloud (`htmlstore-espe-movil`)**.

```text
lib/
├── assets/img/            # Logos, banners PNG, categorías, productos PNG
├── core/
│   ├── constants/
│   │   └── app_constants.dart      # Versión 1.2.4+4, IVA 15%, estados de pedido, tópico htmlstore_offers
│   ├── errors/
│   │   └── app_exception.dart      # ValidationException, AuthException
│   ├── services/
│   │   ├── biometric_service.dart
│   │   ├── fcm_service.dart        # FCM background/foreground, respaldo getToken(), tópico ofertas, diagnóstico
│   │   ├── haptic_helper.dart      # Control centralizado de vibración táctil (Switch en Ajustes)
│   │   ├── hardware_bridge_service.dart # MethodChannel nativo (Biometría, PDF, Share, Permiso notificaciones)
│   │   ├── local_db_service.dart   # Puente SQLite local de respaldo
│   │   ├── location_service.dart   # GPS + Geocoder inverso
│   │   ├── notification_service.dart # flutter_local_notifications (canal htmlstore_orders_channel)
│   │   └── pdf_invoice_service.dart # Facturas PDF nativas (PdfDocument + logo) y fallback WinAnsi en getTemporaryDirectory()
│   ├── theme/
│   │   ├── app_theme.dart          # AppTheme.light() y AppTheme.dark() Material 3
│   │   └── htmlstore_colors.dart   # Grilla 4px (AppSpacing), AppRadius y HtmlStoreColors
│   └── utils/
│       └── password_hasher.dart    # SHA-256 + salt criptográfico
├── data/
│   ├── datasources/
│   │   └── rest_api_datasource.dart # Conectividad real InternetAddress + API REST opcional
│   └── repositories/
│       ├── auth_repository_impl.dart # Firebase Auth + Google Sign-In 7.2.0 + Firestore users/{uid}
│       ├── catalog_repository_impl.dart # Firestore products + respaldo SQLite
│       └── order_repository_impl.dart # Firestore orders (.snapshots()) + users/{uid}/notifications
├── domain/
│   ├── entities/          # AppUser, Product, ProductGalleryImage, Order, PushNotificationItem
│   ├── repositories/      # AuthRepository, CatalogRepository, OrderRepository
│   └── usecases/          # PlaceOrderUseCase, UpdateOrderStatusUseCase
├── presentation/
│   ├── viewmodels/        # ThemeViewModel, AuthViewModel, StoreViewModel, CartViewModel, OrderViewModel, NotificationViewModel
│   ├── views/
│   │   ├── auth/auth_view.dart     # Correo/clave, "¿Olvidaste tu contraseña?", "Continuar con Google"
│   │   ├── cart/cart_view.dart     # Dismissible con "Deshacer", GPS y checkout biométrico
│   │   ├── notifications/notifications_view.dart # Dismissible bidireccional + menú contextual
│   │   ├── orders/orders_view.dart # Progreso en vivo, PDF y cambio de estado Admin
│   │   ├── product_detail/product_detail_view.dart # PageView + InteractiveViewer zoom
│   │   ├── profile/profile_view.dart # Cabecera enfocada en usuario + accesos rápidos + engrane Ajustes
│   │   ├── settings/settings_view.dart # Cuenta, Apariencia, Notificaciones, Caché y Diagnóstico Firebase
│   │   ├── shell/main_shell_view.dart # PopScope estilo Facebook + Banner FCM flotante 3.5s
│   │   ├── splash/splash_view.dart # Logo con MetallicSheenOverlay
│   │   └── store/store_view.dart   # Catálogo responsivo + RefreshIndicator + ProductFormSheet
│   └── widgets/           # MetallicSheenOverlay, BannerCarousel, ProductCard, ProductFormSheet, NotificationBanner
└── routes/
    └── app_routes.dart             # Rutas nombradas (/settings, /product-detail, /cart, FadeTransition)
```

---

## 2. Integración Real con Firebase (`htmlstore-espe-movil`)

1. **Proyecto y App Android:**
   - **Project ID:** `htmlstore-espe-movil` (`project_number`: `1033744191377`)
   - **Android App ID:** `1:1033744191377:android:24d926bace6917bcb21430` (`package_name`: `com.htmlstore.pry_carrito_android`)
   - **Huellas registradas en Firebase:**
     - `SHA-1`: `B8:B3:DA:25:5A:F8:37:FC:FB:17:E5:2A:0E:C5:C5:A3:97:6A:1D:2E`
     - `SHA-256`: `8C:AF:00:D8:2E:19:0F:07:33:9A:65:7E:1B:BF:3E:AE:19:A3:42:A3:82:27:EF:94:0E:B7:1D:44:C1:84:FA:4F`
   - **Reglas de Seguridad (`firestore.rules`):** Desplegadas con `firebase deploy --only firestore:rules` sobre la base `(default)`.
   - **Gradle Kotlin DSL:** `android/settings.gradle.kts` declara `id("com.google.gms.google-services") version "4.4.2" apply false`; `android/app/build.gradle.kts` aplica `id("com.google.gms.google-services")` e incluye `com.google.firebase:firebase-bom:33.7.0` y `firebase-messaging`.
2. **Firebase Auth + Google OAuth 2.0:**
   - `AuthView` soporta inicio/registro con correo y contraseña, recuperación por correo (`sendPasswordResetEmail`) y **"Continuar con Google"** (`GoogleSignIn.instance.authenticate()` + `GoogleAuthProvider.credential`).
   - Cada inicio sincroniza `users/{uid}` en Cloud Firestore (`uid`, `name`/`nombre`, `email`, `phone`/`telefono`, `address`/`direccion`, `role`/`rol`, `avatarUrl`/`photoUrl`, `fcmToken`, `offersSubscribed`, `biometricEnabled`, `updatedAt`).
3. **Cloud Firestore + FCM Segmentado por Usuario y Tópico `htmlstore_offers`:**
   - **Pedidos en tiempo real:** `OrderRepositoryImpl` escribe en `orders/{orderId}` y expone `.snapshots()` en `OrderViewModel.bindToUser`, actualizando en vivo la barra de 4 pasos (`Registrado` -> `En preparación` -> `Listo` -> `Entregado`).
   - **Bandeja privada por usuario:** Las notificaciones de pedidos se almacenan en `users/{uid}/notifications/{notifId}`, evitando fuga entre cuentas. En `backend_api/server.js`, `dispatchFcmPush` dirige mensajes individuales al `token` del propietario.
   - **Tópico global de ofertas (`htmlstore_offers`):** `FcmService` suscribe o desuscribe el dispositivo según `offersSubscribed` desde `SettingsView`. El servidor Node.js expone `POST /api/notifications/broadcast` hacia `topic: 'htmlstore_offers'`.

---

## 3. Pantalla Dedicada de Ajustes (`SettingsView`)

Accesible desde el ícono de engranaje en el `AppBar` de `ProfileView` (`SettingsView.routeName = '/settings'`), organizada en 5 secciones:

1. **Cuenta y seguridad:** Edición de perfil y foto (`_EditProfileSheet` con `State.dispose()` seguro), dirección predeterminada con GPS, cambio de contraseña (`_ChangePasswordDialog`), confirmación biométrica para compras, cierre de sesión y eliminación de cuenta (`_DeleteAccountDialog`), todos con confirmación explícita vía `SnackBar`.
2. **Apariencia y experiencia:** Selector de tema (`Sistema`, `Claro`, `Oscuro`) y switch de **Respuesta háptica** (`HapticHelper.enabled`).
3. **Notificaciones:** Estado en vivo del permiso del sistema con acceso directo a ajustes de Android (`openAppNotificationSettings`) y switch de **Ofertas y promociones** (`subscribeToTopic('htmlstore_offers')`).
4. **Almacenamiento y datos:** Limpieza de caché y comprobantes PDF temporales en `getTemporaryDirectory()` reportando espacio liberado.
5. **Estado de la nube y acerca de:** Ping real a servidor Firestore (`Source.server`), indicador verde/rojo (`Conectado a Firebase` / `Sin conexión a la nube`), Project ID, estado de FCM (`getToken()` + `register()`), botón **Copiar token FCM** y versión `HTMLStore v1.2.4 (Build 4)`.

---

## 4. Tabla de Gestos e Heurísticas de Usabilidad (Nielsen)

| Pantalla | Gesto / Interacción | Comportamiento Implementado | Heurística Respaldada |
|---|---|---|---|
| **Avisos** (`NotificationsView`) | Deslizar derecha (`startToEnd`) | Fondo rojo + icono papelera `Eliminar` con `SnackBar` **Deshacer** (5 s) | Control y libertad del usuario |
| **Avisos** (`NotificationsView`) | Deslizar izquierda (`endToStart`) | Fondo vino `Ver pedido`; `confirmDismiss` retorna `false` y abre el pedido | Eficiencia y prevención de errores |
| **Avisos** (`NotificationsView`) | Toque simple / Pulsación larga / `⋮` | Abre pedido y marca leída / menú contextual completo | Flexibilidad y eficiencia |
| **Tienda** (`StoreView` / `ProductCard`) | Doble toque (`onDoubleTap`) | Alterna favorito con animación `AnimatedScale` en el corazón + háptica | Retroalimentación inmediata |
| **Tienda** (`ProductCard`) | Pulsación prolongada / `⋮` / `RefreshIndicator` | Menú contextual Cliente/Admin + recarga sincronizada con Firestore | Visibilidad del estado |
| **Detalle** (`ProductDetailView`) | Swipe horizontal / Toque en foto | `PageView` entre galería + visor ampliado con `InteractiveViewer` (zoom 4x) | Control del usuario |
| **Carrito** (`CartView`) | Deslizar izquierda (`Dismissible`) | Elimina ítem con `SnackBar` **Deshacer** para restaurar cantidad | Control y recuperación ante errores |
| **Pedidos** (`OrdersView`) | `⋮` / Pulsación prolongada / Pull-to-refresh | Ver/Compartir PDF nativo UTF-8 con logo HTMLStore (`FileProvider` en `cache/`) y cambio de estado Admin | Consistencia y estándares |
| **Global** (`MainShellView`) | Botón físico *Atrás* (`PopScope`) | En tabs secundarios regresa a *Tienda*; en *Tienda*, doble toque en 2 s para salir | Prevención de salidas accidentales |

---

## 5. Verificación Técnica (Salidas Literales)

### 5.1 Análisis Estático (`dart analyze lib test`)

```text
Analyzing lib, test...
No issues found!
```

### 5.2 Pruebas Unitarias y de Widgets (`flutter test --no-pub`)

```text
00:00 +0: loading /home/devcesar/Documents/ProyectosFlutter/pry_carrito_android/test/htmlstore_test.dart
00:00 +0: PasswordHasher genera salt y verifica hashes SHA-256 correctamente
00:00 +1: StoreViewModel y CartViewModel controlan stock máximo y calculan IVA 15%
00:00 +2: PlaceOrderUseCase y UpdateOrderStatusUseCase validan rol admin y flujo de pedido
00:00 +3: ThemeViewModel persiste y restaura ThemeMode
00:00 +4: AppRoutes valida argumentos obligatorios en /product-detail
00:00 +5: ProductCard alterna favoritos al doble toque y abre menú contextual
00:03 +6: OrderViewModel verifica internet real sin depender de 10.0.2.2
00:03 +7: NotificationViewModel elimina, restaura y marca como leída correctamente
00:03 +8: ThemeViewModel persiste hapticsEnabled y sincroniza HapticHelper
00:03 +9: PdfInvoiceService genera factura con tildes WinAnsi y versión 1.2.4+4
00:03 +10: SettingsView edita perfil y teléfono sin errores de dependents al cerrar modal
00:05 +11: All tests passed!
```

### 5.3 Compilación APK Debug (`flutter build apk --debug --no-pub`)

```text
Running Gradle task 'assembleDebug'...                            162.1s
✓ Built build/app/outputs/flutter-apk/app-debug.apk
177945117 build/app/outputs/flutter-apk/app-debug.apk
```
