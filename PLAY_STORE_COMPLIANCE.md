# Auditoría de Cumplimiento Google Play (`app-store-compliance`)

Este proyecto incorpora controles alineados con las guías de revisión de Google Play Console:

## 1. Identidad del Paquete y Build
- [x] **`applicationId` único:** `com.htmlstore.pry_carrito_android` (se eliminó `com.example.*`, causa de rechazo inmediato en Play Console).
- [x] **SDK Objetivo y Compilación:** `compileSdk = 36`, `targetSdk = 35`, `minSdk = 24`.
- [x] **Ofuscación y Reducción Release:** `isMinifyEnabled = true`, `isShrinkResources = true` y `proguard-rules.pro` configurados.
- [x] **Firma Release desacoplada:** Soporte para `android/key.properties` mediante plantilla `android/key.properties.example` (sin llaves ni contraseñas en el repositorio).

## 2. Permisos y Privacidad (`AndroidManifest.xml`)
- [x] **Permisos mínimos necesarios:** `INTERNET`, `VIBRATE`, `POST_NOTIFICATIONS`, `USE_BIOMETRIC`, `CAMERA`.
- [x] **Hardware opcional (`required="false"`):** `camera`, `gyroscope`, `accelerometer` y `fingerprint` marcados como no obligatorios para no excluir dispositivos válidos en Play Store.
- [x] **Sin permisos de almacenamiento intrusivos:** No se solicita `MANAGE_EXTERNAL_STORAGE` ni `READ_EXTERNAL_STORAGE`; el selector de imágenes usa Android Photo Picker y almacenamiento privado de la app (`FileProvider`).
- [x] **`android:allowBackup="false"`:** Evita copias de seguridad no cifradas de la base SQLite local.
- [x] **Seguridad de Red (`network_security_config.xml`):** HTTPS obligatorio por defecto (`cleartextTrafficPermitted="false"`), permitiendo HTTP únicamente hacia `localhost`, `127.0.0.1` y `10.0.2.2` para pruebas locales.

## 3. Políticas de Datos de Usuario (Data Safety & Account Deletion)
- [x] **Eliminación de cuenta dentro de la app:** Disponible en *Perfil -> Eliminar mi cuenta y datos*, borrando perfil, pedidos y notificaciones locales.
- [x] **Divulgación de privacidad visible:** Modal explicativo en *Perfil -> Privacidad y Seguridad de Datos* detallando el uso de cámara, biometría, sensores y notificaciones.
- [x] **Acceso para revisores de Google Play:** Cuentas de prueba funcionales sin depender de hardware biométrico obligatorio:
  - Cliente: `cliente@htmlstore.ec` / `Cliente#2026`
  - Admin: `admin@htmlstore.ec` / `Admin#2026`

## 4. Pendientes antes de subir `.aab` a Producción
1. Generar tu keystore privado con `keytool` y crear `android/key.properties` desde `android/key.properties.example`.
2. Conectar tu proyecto Firebase real siguiendo [FIREBASE_CONNECT.md](FIREBASE_CONNECT.md) si publicarás sincronización en la nube.
3. Publicar una URL HTTPS de Política de Privacidad en Google Play Console y completar el cuestionario *Data Safety* y *Content Rating*.
4. Compilar el App Bundle firmado con:
   ```bash
   flutter build appbundle --release
   ```
