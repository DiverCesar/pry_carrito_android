# Guía de Conexión Real con Firebase (Auth, Firestore y FCM)

Durante el desarrollo automatizado en este entorno:
- `npx -y firebase-tools@latest projects:list` devolvió `"Failed to authenticate, have you run firebase login?"` (sin `FIREBASE_TOKEN` ni servidor MCP de Firebase adjunto).
- `pub.dev` presentó bloqueo en el proxy de entorno para descargar `firebase_core`, `firebase_auth`, `cloud_firestore` y `firebase_messaging`.

Por seguridad de compilación, [build.gradle.kts](android/app/build.gradle.kts) aplica `com.google.gms.google-services` automáticamente **en cuanto exista** `android/app/google-services.json`, y [settings.gradle.kts](android/settings.gradle.kts) ya declara `id("com.google.gms.google-services") version "4.4.2" apply false`.

---

## Comandos exactos para ejecutar en tu terminal local de Fedora

```bash
cd /home/devcesar/Documents/ProyectosFlutter/pry_carrito_android

# 1. Inicia sesión con tu cuenta Google de Firebase
npx -y firebase-tools@latest login

# 2. Crea o selecciona tu proyecto (ej. htmlstore-espe-movil) y despliega reglas
npx -y firebase-tools@latest projects:create htmlstore-espe-movil --display-name "HTMLStore ESPE"
npx -y firebase-tools@latest use htmlstore-espe-movil
npx -y firebase-tools@latest deploy --only firestore:rules

# 3. Registra la app Android con el applicationId exacto y descarga google-services.json
npx -y firebase-tools@latest apps:create ANDROID "HTMLStore Android" --package-name com.htmlstore.pry_carrito_android
npx -y firebase-tools@latest apps:sdkconfig ANDROID -o android/app/google-services.json

# 4. Instala los paquetes oficiales de FlutterFire en pubspec.yaml
flutter pub add firebase_core firebase_auth cloud_firestore firebase_messaging

# 5. Recompila el APK (Gradle aplicará com.google.gms.google-services automáticamente)
flutter build apk --debug
```
