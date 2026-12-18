# Guía de desarrollo de KaZa

## Entorno

- macOS con Xcode 26.6 (Xcode 26+)
- Swift 5 (`SWIFT_VERSION: "5.0"`)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`
- Simulador de iPhone (probado con iPhone 17 Pro, iOS 26.5)
- Opcional: iPhone físico con Modo desarrollador y equipo de firma configurado

## Comandos principales

```bash
xcodegen generate
open CasaFin.xcodeproj

xcodebuild -project CasaFin.xcodeproj -scheme CasaFin \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  build CODE_SIGNING_ALLOWED=NO

xcodebuild -project CasaFin.xcodeproj -scheme CasaFin \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  test CODE_SIGNING_ALLOWED=NO
```

## Estado de datos en desarrollo y tests

- La app **no carga datos automáticamente** en arranque normal: muestra onboarding.
- En `DEBUG` existen dos hooks por argumentos de lanzamiento:
  - `-resetEmpty`: borra todo (útil para probar onboarding).
  - `-resetDemo`: borra y carga los datos ficticios de demostración (Alex/Sam).
- Los tests UI lanzan la app con esos argumentos.
- En Release estos hooks no se compilan (`#if DEBUG`).

## Añadir o cambiar un modelo SwiftData

1. Añadir `@Model final class X` en `Models/Models.swift` con `var id: UUID = UUID()` y valores por defecto (CloudKit-friendly).
2. Registrarlo en el `Schema` de `CasaFinApp.swift`, en `AppDataService.deleteAll` y `AppDatabaseService` correspondiente.
3. Añadirlo a `BackupPayload` / DTOs de `BackupService`.
4. Actualizar `CasaFinTests.makeContext()` y el seed demo si aplica.
5. `xcodegen generate`.

## Convenciones

- Código en inglés; UI en español.
- Views sin lógica de negocio; ViewModels `@MainActor @Observable` con `@State`.
- Colores semánticos (`Color.appBackground`, `.ink`, `.muted`, `.line`, `.accentGreen`…); nunca colores fijos de superficie.
- Movimientos → siempre a través de `LedgerService` para mantener el saldo.
- Formato de importes/fechas con utilidades de `Views/Theme.swift`.

## Backup / restore

- `BackupService.makeBackup(context:)` serializa todos los modelos a JSON versionado (`schemaVersion = 1`).
- `BackupService.decode(data:)` valida versión y miembros.
- `BackupService.restore(payload:context:)` borra todo y reconstruye.
- Test: `testBackupRoundTripRestoresAllData`.

## Privacidad y App Store

- `CasaFin/PrivacyInfo.xcprivacy`: sin tracking, sin datos recogidos, `UserDefaults` motivo `CA92.1`.
- `project.yml`: `INFOPLIST_KEY_ITSAppUsesNonExemptEncryption: NO`.
- Documentos: `docs/PRIVACY.md`, `docs/SUPPORT.md`, `docs/APP_STORE.md`.

## Ejecutar en iPhone físico

1. `xcrun devicectl list devices` para obtener el UDID.
2. Configurar `DEVELOPMENT_TEAM` en `project.yml`.
3. `xcodebuild ... -destination 'platform=iOS,id=<UDID>' -allowProvisioningUpdates build`.
4. Instalar con `xcrun devicectl device install app` y confiar en el perfil en Ajustes › General › Gestión de dispositivos y VPN.

## Problemas frecuentes

| Síntoma | Solución |
|---|---|
| `xcodegen: command not found` | `brew install xcodegen` |
| No compila para dispositivo | Configurar `DEVELOPMENT_TEAM` y usar `-allowProvisioningUpdates` |
| Tests UI con estado previo | Los tests usan `-resetDemo`/`-resetEmpty`; si hace falta, desinstalar la app del simulador |
| La app muestra onboarding en simulador | Es el comportamiento esperado; pulsa “Probar con datos de demostración” o lanza con `-resetDemo` |
