# Guía de Conexión con Firebase (Auth, Firestore y FCM)

Durante la generación del proyecto no existía una sesión autenticada de Firebase CLI (`firebase login` / `FIREBASE_TOKEN`) ni un servidor MCP de Firebase activo en el entorno, por lo que no se generó un `google-services.json` ficticio.

El proyecto ya incluye:
- Reglas de seguridad listas en `firestore.rules` (RBAC por roles `customer`/`admin`, validación de esquemas y bloqueo por defecto).
- `firebase.json` configurado.
- `android/app/build.gradle.kts` preparado para detectar automáticamente `android/app/google-services.json` en cuanto exista.
- `backend_api/server.js` listo para reenviar mensajes reales mediante **FCM HTTP v1** al definir `FIREBASE_PROJECT_ID` y `FCM_ACCESS_TOKEN`.

## Pasos para enlazar tu proyecto Firebase real (1 minuto)

1. Inicia sesión en Firebase CLI desde tu terminal:
   ```bash
   npx -y firebase-tools@latest login
   ```
2. Selecciona o crea tu proyecto Firebase y despliega las reglas de Firestore:
   ```bash
   cd /home/devcesar/Documents/ProyectosFlutter/pry_carrito_android
   npx -y firebase-tools@latest use --add
   npx -y firebase-tools@latest deploy --only firestore:rules
   ```
3. Descarga `google-services.json` con `firebase-tools` (o `flutterfire configure`):
   ```bash
   npx -y firebase-tools@latest apps:sdkconfig ANDROID <TU_ANDROID_APP_ID> -o android/app/google-services.json
   ```
4. Agrega las dependencias de FlutterFire cuando tengas conectividad directa a `pub.dev`:
   ```bash
   flutter pub add firebase_core firebase_auth cloud_firestore firebase_messaging
   ```
5. Recompila el APK/AAB: Gradle aplicará automáticamente `com.google.gms.google-services` al detectar `android/app/google-services.json`.
