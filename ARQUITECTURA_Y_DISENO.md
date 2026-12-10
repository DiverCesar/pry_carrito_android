# Arquitectura y Diseño Técnico — HTMLStore (`pry_carrito_android`)

## 1. Estructura Completa del Proyecto

Todo el código fuente Dart y los recursos visuales propios del módulo residen estrictamente dentro de `lib/`, organizados bajo **Clean Architecture + MVVM con `Provider`**:

```text
lib/
├── assets/img/
│   ├── banners/                    # Banners promocionales (banner_1.png..banner_3.png)
│   ├── categories/                 # Recursos de categorías
│   ├── products/                   # Galería PNG del catálogo + ATTRIBUTION.txt
│   ├── gabo_easter_egg.png
│   └── logo.png                    # Isotipo HTMLStore usado en Splash y AppBar
├── core/
│   ├── constants/
│   │   └── app_constants.dart      # IVA 15%, estados de pedido y pestañas de categoría
│   ├── errors/
│   │   └── app_exception.dart      # ValidationException, AuthException
│   ├── services/
│   │   ├── biometric_service.dart  # Canal nativo hacia BiometricPrompt
│   │   ├── fcm_service.dart        # Stream de notificaciones en primer plano + NotificationService
│   │   ├── hardware_bridge_service.dart # MethodChannel para specs, vibración, share y PDF
│   │   ├── local_db_service.dart   # Puente SQLite nativo (HtmlStoreDbHelper)
│   │   ├── location_service.dart   # Puente GPS + Geocoder (es_EC)
│   │   ├── notification_service.dart # flutter_local_notifications en barra Android
│   │   └── pdf_invoice_service.dart # Generación local de comprobante PDF
│   ├── theme/
│   │   ├── app_theme.dart          # AppTheme.light() y AppTheme.dark() (Material 3)
│   │   └── htmlstore_colors.dart   # AppSpacing (4px), AppRadius y ThemeExtension HtmlStoreColors
│   └── utils/
│       └── password_hasher.dart    # Hash SHA-256 + salt criptográfico por usuario
├── data/
│   ├── datasources/
│   │   └── rest_api_datasource.dart # Cliente HTTP hacia backend_api REST
│   └── repositories/
│       ├── auth_repository_impl.dart
│       ├── catalog_repository_impl.dart
│       └── order_repository_impl.dart
├── domain/
│   ├── entities/
│   │   ├── app_user.dart
│   │   ├── order.dart
│   │   ├── product.dart
│   │   ├── product_gallery_image.dart
│   │   └── push_notification_item.dart
│   ├── repositories/
│   │   ├── auth_repository.dart
│   │   ├── catalog_repository.dart
│   │   └── order_repository.dart
│   └── usecases/
│       ├── place_order_usecase.dart
│       └── update_order_status_usecase.dart
├── presentation/
│   ├── viewmodels/
│   │   ├── auth_viewmodel.dart
│   │   ├── cart_viewmodel.dart
│   │   ├── notification_viewmodel.dart
│   │   ├── order_viewmodel.dart
│   │   ├── store_viewmodel.dart
│   │   └── theme_viewmodel.dart
│   ├── views/
│   │   ├── auth/auth_view.dart
│   │   ├── cart/cart_view.dart
│   │   ├── notifications/notifications_view.dart
│   │   ├── orders/orders_view.dart
│   │   ├── product_detail/product_detail_view.dart
│   │   ├── profile/profile_view.dart
│   │   ├── shell/main_shell_view.dart
│   │   ├── splash/splash_view.dart
│   │   └── store/store_view.dart
│   └── widgets/
│       ├── banner_carousel.dart
│       ├── metallic_sheen_overlay.dart
│       ├── notification_banner.dart
│       ├── product_card.dart
│       ├── product_form_sheet.dart
│       └── product_image_view.dart
├── routes/
│   └── app_routes.dart             # AppRoutes.fadeTo y validación de argumentos
└── main.dart                       # Composición de dependencias, MultiProvider y MaterialApp

android/app/src/main/
├── AndroidManifest.xml             # Permisos declarados bajo mínimo privilegio + FileProvider
├── kotlin/com/htmlstore/pry_carrito_android/
│   ├── HtmlStoreDbHelper.kt        # SQLiteOpenHelper nativo
│   └── MainActivity.kt             # BiometricPrompt, LocationManager+Geocoder, PDF, Share
└── res/                            # Splash nativo claro (#FFFFFF) y oscuro (#0A0A0C)

backend_api/
├── package.json
└── server.js                       # API REST Node.js sin dependencias externas + despacho FCM/local
```

---

## 2. Sistema Visual Dual y Reglas de Diseño (`AppTheme` + `HtmlStoreColors`)

La aplicación inicia respetando la configuración del sistema (`ThemeMode.system`) mediante `ThemeViewModel` persistido en `SharedPreferences`, permitiendo cambio en vivo entre **Sistema**, **Claro** y **Oscuro** desde `ProfileView`.

### Paleta Oficial

| Token (`HtmlStoreColors`) | Modo Claro | Modo Oscuro (Carbón Metálico) | Rol |
|---|---|---|---|
| `scaffoldBg` | `#F7F7F8` | `#0A0A0C` | Fondo principal (`SplashView` usa `Theme.of(context).scaffoldBackgroundColor`) |
| `cardSurface` | `#FFFFFF` | `#141417` | Tarjetas base con elevación `0` y borde `1dp` |
| `elevatedSurface` | `#FFFFFF` | `#1C1C21` | Diálogos, hojas modales y elementos destacados |
| `hairline` | `#E6E6EA` | `#2A2A32` | Divisores, bordes de tarjetas e inputs |
| `brandWine` | `#8E1C3A` | `#B8294F` | Vino identidad HTMLStore en botones, precios y estados activos |
| `brandWinePressed` | `#72142D` | `#9C2041` | Estado presionado |
| `textPrimary` | `#111114` | `#F4F4F6` | Títulos y lectura principal |
| `textSecondary` | `#5C5C66` | `#9A9AA6` | Subtítulos y metadatos |
| `success` | `#15803D` | `#22C55E` | Stock disponible / Pedido entregado |
| `warning` | `#B45309` | `#D09641` | Alertas moderadas / Conectividad |
| `danger` | `#B91C1C` | `#EF4444` | Acciones destructivas y agotados |

### Tokens Geométricos y Tipografía

- **Espaciado (grilla 4px):** `AppSpacing.xs = 4`, `sm = 8`, `md = 12`, `lg = 16`, `xl = 24`, `xxl = 32`.
- **Familia única de radios (`AppRadius`):** `card = 12`, `modal = 16`, `pill = 999`.
- **Números tabulares:** Todos los precios, cantidades, subtotales, IVA, totales, timestamps y códigos de orden usan `FontFeature.tabularFigures()` sobre `Theme.of(context).textTheme`.
- **Splash minimalista:** `SplashView` renderiza únicamente `lib/assets/img/logo.png` dentro de `MetallicSheenOverlay(continuous: true)` sobre fondo sólido mientras precarga ViewModels, haciendo transición con `FadeTransition` (`350 ms`) hacia `MainShellView`.

---

## 3. Fragmento Clave de Tokens (`lib/core/theme/htmlstore_colors.dart`)

```dart
class AppSpacing {
  AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

class AppRadius {
  AppRadius._();

  static const double card = 12;
  static const double modal = 16;
  static const double pill = 999;
}
```

---

## 4. Cumplimiento Informe 2.1, Menús Contextuales y Hardware

1. **Menús Contextuales (`⋮` y `onLongPressStart` + `HapticFeedback.mediumImpact()`):**
   - **`ProductCard` (`lib/presentation/widgets/product_card.dart`):** Cliente (*Agregar al carrito*, *Guardar/Quitar favoritos*, *Ver detalles*, *Compartir producto*) y Administrador (*Editar producto*, *Actualizar stock*, *Eliminar producto*). Doble toque alterna favoritos.
   - **`OrdersView` (`lib/presentation/views/orders/orders_view.dart`):** *Ver comprobante PDF*, *Compartir comprobante*, y transiciones administrativas (*Marcar en preparación*, *Marcar como listo*, *Marcar como entregado*).
   - **`NotificationsView` (`lib/presentation/views/notifications/notifications_view.dart`):** *Ver pedido asociado*, *Marcar como leída*, *Eliminar notificación*.
2. **Integración de Hardware (`MainActivity.kt` + servicios Dart):**
   - **GPS + Geocodificación (`LocationService`):** Botón *"Usar mi ubicación actual"* en `AuthView`, edición de perfil en `ProfileView` y envío a domicilio en `CartView`. Solicita permiso en tiempo de ejecución (`ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION`) y resuelve dirección legible mediante `Geocoder` (`Locale("es", "EC")`).
   - **Cámara y Galería (`image_picker`):** Foto de perfil en Registro/Perfil y galería de catálogo en `ProductFormSheet` (hoja modal responsiva con `DraggableScrollableSheet` y padding adaptativo a `viewInsets.bottom`).
   - **Biometría (`BiometricService` + `BiometricPrompt`):** Confirmación opcional al realizar compras desde `CartView`, activable desde `ProfileView`.
   - **Facturación PDF (`PdfInvoiceService` + `FileProvider`):** Comprobante descargable y compartible con desglose de Subtotal, IVA 15% y Total.

---

## 5. Flujo de Pedidos, API REST y Notificaciones Push

1. El usuario autenticado confirma la compra en `CartView` ejecutando `PlaceOrderUseCase`, el cual valida stock, descuenta unidades, calcula IVA (`15%`), persiste el pedido en `Registrado` dentro de SQLite (`HtmlStoreDbHelper`) y sincroniza vía `RestApiDatasource` con `backend_api/server.js`.
2. Al crear o avanzar el estado de un pedido (`Registrado` -> `En preparación` -> `Listo` -> `Entregado` mediante `UpdateOrderStatusUseCase`), el repositorio genera una notificación humana (`Pedido ORD-... confirmado`, `En preparación`, `Pedido listo`, `Pedido entregado`), la persiste en SQLite, dispara la notificación del sistema Android vía `NotificationService` y la emite en `FcmService.foregroundNotifications`.
3. `MainShellView` escucha `FcmService.foregroundNotifications` y muestra un `NotificationBanner` flotante durante `3.5 segundos` en primer plano sin bloquear la interacción, además de actualizar el contador del tab **Avisos**.
4. **Nota honesta sobre Firebase en la nube:** El archivo `firestore.rules` y la integración condicional en `android/app/build.gradle.kts` / `backend_api/server.js` están preparados para proyecto Firebase, pero el despliegue en nube queda pendiente de credenciales activas en `firebase-tools` (`google-services.json` excluido de Git mediante `.gitignore`).

---

## 6. Verificación Técnica y Salidas Literales de Terminal

### 6.1 Auditoría de Diseño (`flutter-unslop`)

```text
flutter-unslop  49 Dart files

  Slop score  ░░░░░░░░░░░░░░░░░░░░  0/100  designed

  No tells found.
```

### 6.2 Análisis Estático (`flutter analyze --no-pub`)

```text
Analyzing pry_carrito_android...                                
No issues found! (ran in 5.5s)
```

### 6.3 Pruebas Unitarias y de Widgets (`flutter test --no-pub`)

```text
00:00 +0: loading /home/devcesar/Documents/ProyectosFlutter/pry_carrito_android/test/htmlstore_test.dart
00:00 +0: PasswordHasher genera salt y verifica hashes SHA-256 correctamente
00:00 +1: StoreViewModel y CartViewModel controlan stock máximo y calculan IVA 15%
00:00 +2: PlaceOrderUseCase y UpdateOrderStatusUseCase validan rol admin y flujo de pedido
00:00 +3: ThemeViewModel persiste y restaura ThemeMode
00:00 +4: AppRoutes valida argumentos obligatorios en /product-detail
00:00 +5: ProductCard alterna favoritos al doble toque y abre menú contextual
00:05 +6: All tests passed!
```

### 6.4 Compilación APK Debug (`flutter build apk --debug --no-pub`)

```text
Running Gradle task 'assembleDebug'...                            407.0s
✓ Built build/app/outputs/flutter-apk/app-debug.apk
190374374 build/app/outputs/flutter-apk/app-debug.apk
```
