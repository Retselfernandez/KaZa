# Arquitectura de KaZa

> Documento técnico de la app iOS **KaZa** (target Xcode `CasaFin`).

## 1. Visión general

KaZa es una app **local-first** para finanzas personales y familiares. Sin backend, sin credenciales bancarias y con persistencia en **SwiftData**. Sigue una separación **MVVM**:

| Capa | Responsabilidad | Archivos |
|---|---|---|
| **App / composición** | Contenedor SwiftData, hooks debug de tests | `CasaFinApp.swift` |
| **Navigation root** | Muestra onboarding si no hay miembros; si hay, TabView de 5 pestañas | `Views/RootTabView.swift` |
| **Views (SwiftUI)** | Render, navegación, sheets | `Views/*.swift` |
| **ViewModels (`@Observable`)** | Estado de pantalla, filtros, acciones | `ViewModels/*.swift` |
| **Services** | Dominio puro y adaptadores | `Services/*.swift` |
| **Modelos (`@Model`)** | Esquema SwiftData | `Models/Models.swift` |
| **Branding / Assets** | AppIcon, lockups, colores dinámicos | `Assets.xcassets`, `Views/Theme.swift` |

```mermaid
flowchart LR
    A["SwiftUI View"] --> B["ViewModel @Observable"]
    B --> C["FinanceEngine · LedgerService · CSVService · FXRateService · BackupService · AppDataService"]
    B --> D[("SwiftData ModelContext")]
    D --> A
    C --> D
```

## 2. Arranque y datos

- `CasaFinApp.init()` crea el `ModelContainer` con 10 modelos; no inserta datos personales.
- `RootTabView` usa `@Query<Member>`: si está vacío muestra `OnboardingView`; si hay miembros muestra las pestañas.
- En `DEBUG`, `-resetDemo` / `-resetEmpty` permiten a los tests UI partir de un estado conocido.
- `AppDataService` contiene:
  - `createHousehold(...)`: onboarding (miembros, meta opcional, tasas por defecto).
  - `loadDemo(context:)`: hogar ficticio (Alex/Sam) con fechas relativas a hoy.
  - `deleteAll(context:)`: borrado completo; devuelve la app al onboarding.
  - `ensureDefaultRates(context:)`.

### CloudKit-ready

Los modelos usan UUID propios, valores por defecto y relaciones por `accountID` (sin `@Attribute(.unique)`), lo que facilita una futura capa CloudKit/`CKShare`.

## 3. Coherencia de saldos: `LedgerService`

| Operación | Efecto en saldo |
|---|---|
| Alta de movimiento (`signedAmount`) | `account.balance += signedAmount` |
| Edición | `account.balance += (nuevo − anterior)` |
| Borrado | `account.balance -= transaction.amount` |
| Importación CSV | Suma neta solo si `adjustBalance == true` |

`BankTransactionEditorView`, `BankAccountDetailViewModel` y `AccountsViewModel` delegan en `LedgerService`.

## 4. Servicios

### `FinanceEngine`
- `salarySplit`: proporcional a ingresos; 1 miembro → `(1, 0)`; ambos 0 → `(0.5, 0.5)`.
- `convert`: EUR base (`amount / rate(from)`, `* rate(to)`).
- `accountNativeValue`: broker = `Σ(shares × currentPrice) + cashBalance`.
- `recalculateBroker`: actualiza saldo y snapshot del mes.
- `monthlyFlows`: agrupa movimientos por mes en EUR.
- `projection`: 12 meses de cuotas y flujo neto.

### `FXRateService`
- `open.er-api.com/v6/latest/EUR` con `async/await`.
- Fallback local `USD 1.0720`, `CLP 1079.67`, `VES 1008.65`.
- Respeta tasas con `isManual == true`; `VES` es volátil.

### `CSVService`
- Parser propio (delimitadores `, ; \t |`, comillas, saltos en comillas).
- Detección de cabecera, fechas e importes localizados.
- Deduplicación por `transactionKey`.
- `CSVDocument: FileDocument` para exportar.

### `StatementImportService` + `XLSXReader` + `PDFStatementParser`
- `StatementImportService.drafts(from:existingKeys:)` enruta por extensión/contenido:
  - CSV/TSV/TXT → `CSVService.parseTransactions(text:)`.
  - XLSX → `XLSXReader.rows(from:)` (ZIP EOCD/central directory + inflate con `zlib` + `XMLParser` de sharedStrings y worksheets) → `CSVService.parseTransactions(rows:)`.
  - PDF → `PDFStatementParser.drafts(data:)`: PDFKit para texto, Vision OCR si la página no tiene texto; regex de fecha/importe y heurística importe+saldo; categoría automática.
- La vista previa permite invertir el signo del importe tocándolo.

### `BackupService`
- `BackupPayload` JSON versionado (`schemaVersion = 1`) con DTOs de todos los modelos.
- `makeBackup(context:)` → `BackupDocument` + nombre `KaZa-backup-YYYY-MM-dd.json`.
- `decode(data:)` valida versión/miembros y produce resumen.
- `restore(payload:context:)` reemplaza todos los datos.
- `BackupDocument: FileDocument`.

### `AppDataService`
Onboarding, demo ficticia, tasas por defecto y borrado total. Sin datos personales en código.

## 5. ViewModels

| ViewModel | Responsabilidad |
|---|---|
| `DashboardViewModel` | Resumen, refresco de tasas |
| `AccountsViewModel` | Filtro país, CRUD, import CSV global con toggle de saldo, exportaciones |
| `BankAccountDetailViewModel` | Mes, totales, categorías, import/export, borrado vía `LedgerService` |
| `BrokerPortfolioViewModel` | Sub-pestañas, editar precio, añadir/eliminar ticker, CRUD de órdenes manuales |
| `ExpensesViewModel` | Filtros tipo/moneda, totales, CRUD |
| `SimulatorViewModel` | Compras simuladas y proyección |
| `SettingsViewModel` | Tasas, backup/restore, demo, borrado total |

## 6. Temas y branding

- `Theme.swift`: colores dinámicos (`UIColor { traits in ... }`) para claro/oscuro.
- `ThemeMode`: `system` (Sistema) → `preferredColorScheme(nil)`, `light`, `dark`.
- `KaZaBrand.imageset`: versión clara + versión oscura con apariencia `dark`.
- `KaZaAppIcon.imageset`: icono en Acerca de y Ajustes.
- `KaZaBrandHeader`: usado en onboarding, Resumen y Ajustes.

## 7. Privacidad

- `PrivacyInfo.xcprivacy`: `NSPrivacyTracking = false`, sin datos recogidos, `UserDefaults` con motivo `CA92.1`.
- `ITSAppUsesNonExemptEncryption = NO`.
- Documentos: `docs/PRIVACY.md`, `docs/SUPPORT.md`, `docs/APP_STORE.md`.

## 8. Pruebas y verificación

- 18 tests unitarios (`CasaFinTests`) y 4 tests UI (`CasaFinUITests`).
- Verificación visual en simulador modo claro/oscuro; compilación firmada para dispositivo y auditoría de privacidad.

## 9. Limitaciones conocidas / siguientes fases

- Perfiles específicos por banco para PDF/XLSX (la importación genérica CSV/PDF/XLSX ya está disponible).
- Sincronización CloudKit/`CKShare`.
- Bloqueo biométrico opcional.
- Localización inglesa.
