<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="brand/KaZa-brand-lockup-dark.png">
  <img src="brand/KaZa-brand-lockup-light.png" alt="KaZa — Tu hogar financiero global" width="460">
</picture>

### Tu hogar financiero global

App nativa de **finanzas personales y familiares compartidas** para iOS, escrita en **SwiftUI + SwiftData + Swift Charts**. Multidivisa, local-first, con onboarding, reparto proporcional de gastos, cuentas bancarias y broker, importación CSV, simulador de compras, meta de ahorro y copias de seguridad.

![iOS 17+](https://img.shields.io/badge/iOS-17%2B-0F172A?style=for-the-badge&logo=apple&logoColor=white)
![Swift 5](https://img.shields.io/badge/Swift-5-F05138?style=for-the-badge&logo=swift&logoColor=white)
![SwiftUI](https://img.shields.io/badge/SwiftUI-declarative-06B6D4?style=for-the-badge)
![SwiftData](https://img.shields.io/badge/SwiftData-local--first-10B981?style=for-the-badge)
![Tests](https://img.shields.io/badge/tests-18%20unit%20%2B%204%20UI-F59E0B?style=for-the-badge)

<p>
  <a href="#-qué-es-kaza">Qué es</a> ·
  <a href="#-capturas-de-la-app">Capturas</a> ·
  <a href="#-funcionalidades">Funcionalidades</a> ·
  <a href="#-arquitectura">Arquitectura</a> ·
  <a href="#-datos-de-demostración">Demo</a> ·
  <a href="#-instalación-y-ejecución">Instalación</a> ·
  <a href="#-pruebas">Pruebas</a> ·
  <a href="#-branding">Branding</a> ·
  <a href="#-roadmap">Roadmap</a> ·
  <a href="#-documentación">Docs</a>
</p>

</div>

---

## ¿Qué es KaZa?

**KaZa** reúne en una sola app las cuentas, los gastos, las inversiones y las metas de ahorro de un hogar que vive entre varios países y monedas. Convierte todo a EUR con tasas de cambio en vivo (con respaldo local), calcula el reparto de gastos según los sueldos, actualiza los saldos con cada movimiento y permite planificar compras a plazos viendo su impacto en los próximos 12 meses.

> **Desarrollada por [Retsel](https://github.com/Retselfernandez)** · *Lester Fernandez-Cedeño*

| | |
|---|---|
| **Plataforma** | iOS 17+ (probada en simulador iOS 26.5 e iPhone físico iOS 27.2.1) |
| **Lenguaje** | Swift 5 · SwiftUI · SwiftData · Swift Charts · PDF/CSV propios |
| **Arquitectura** | MVVM con ViewModels `@Observable` + Services + SwiftData |
| **Dependencias externas** | Ninguna (solo frameworks nativos de Apple) |
| **Persistencia** | Local-first en el dispositivo; modelos preparados para CloudKit / `CKShare` |
| **Privacidad** | Sin credenciales bancarias, sin tracking, sin analítica; `PrivacyInfo.xcprivacy` incluido |
| **Idioma** | Interfaz 100 % en español |
| **Apariencia** | Modo claro, oscuro y **Sistema** (sigue al iPhone) |
| **Estado** | **MVP público**: onboarding + demo, saldos coherentes, backup/restore, 18 tests unitarios + 4 UI |

---

## Capturas de la app

<div align="center">
<table>
<tr>
<td align="center"><img src="docs/screenshots/onboarding.png" width="240" alt="Onboarding de KaZa"></td>
<td align="center"><img src="docs/screenshots/dashboard-light.png" width="240" alt="Resumen en modo claro"></td>
<td align="center"><img src="docs/screenshots/dashboard-dark.png" width="240" alt="Resumen en modo oscuro"></td>
</tr>
<tr>
<td align="center"><sub><b>Onboarding</b></sub></td>
<td align="center"><sub><b>Resumen · modo claro</b></sub></td>
<td align="center"><sub><b>Resumen · modo oscuro</b></sub></td>
</tr>
</table>
</div>

El branding interno usa el lockup horizontal de KaZa y cambia automáticamente entre la versión clara y la oscura según el tema activo.

---

## Funcionalidades

<details open>
<summary><strong>0. Primer arranque: onboarding y demo</strong></summary>
<br>

- La app arranca **vacía** y sin datos personales.
- Pantalla de bienvenida con explicación de privacidad local-first.
- **Crear mi hogar**: miembro 1 (nombre e ingreso), miembro 2 opcional, meta de ahorro opcional.
- **Probar con datos de demostración**: hogar ficticio (Alex y Sam) con cuentas, movimientos, broker, gastos y compras de ejemplo con fechas relativas a hoy.
- Si se borran todos los datos desde Ajustes, la app vuelve al onboarding.

</details>

<details>
<summary><strong>1. Resumen financiero global</strong></summary>
<br>

- **Balance consolidado en EUR** de todas las cuentas (ES · CL · VE · US) con conversión de moneda.
- **Activos y deudas** separados del patrimonio neto.
- **Meta de ahorro**: progreso, ahorrado, objetivo y restante.
- **Reparto proporcional** calculado desde los sueldos base (soporta 1 o 2 miembros; si solo hay uno asume 100 %).
- **Tasas de cambio** con actualización en vivo desde `open.er-api.com`, fallback local, badge **Volátil** en `VES` y ajuste manual.
- **Gráfico de flujo mensual** (ingresos vs. gastos) con Swift Charts.

</details>

<details>
<summary><strong>2. Cuentas, movimientos y broker (drill-down)</strong></summary>
<br>

- Filtro por país: **Todos · 🇪🇸 ES · 🇨🇱 CL · 🇻🇪 VE · 🇺🇸 US**.
- **CRUD completo** de cuentas y borrado en cascada de movimientos/posiciones/órdenes/histórico.
- **Coherencia de saldo**: crear, editar, eliminar o importar movimientos actualiza el saldo de la cuenta mediante `LedgerService`. Al importar CSV puedes elegir si actualizar el saldo con el neto importado.
- **Importar extractos CSV / PDF / XLSX** con `fileImporter`/`fileExporter`:
  - **CSV/TSV/TXT**: delimitadores `,` `;` (también tabulador/`|`), comillas, importes localizados y varios formatos de fecha.
  - **PDF**: extracción de texto con PDFKit y OCR de respaldo con Vision para PDFs escaneados; detecta fecha, concepto e importe (incluye heurística importe + saldo).
  - **Excel `.xlsx`**: lector ZIP + deflate con `zlib` nativo y parser XML de hojas/celdas, con fechas seriales de Excel.
  - Vista previa con selección, totales, cuenta destino, **detección de duplicados**, toggle de actualización de saldo y **toque en el importe para invertir su signo**.
- **Detalle bancario/crédito**: selector de mes, ingresos/gastos/flujo neto nativo + EUR, desglose por categoría y lista de movimientos editable.
- **Broker** con sub-pestañas:
  - **Posiciones**: editar precio actual, añadir/eliminar ticker; saldo recalculado como `Σ(acciones × precio) + efectivo` y snapshot del mes actualizado.
  - **Rendimiento**: gráfico de 6 meses con los snapshots reales del usuario (sin histórico inventado) y rentabilidad del periodo.
  - **Órdenes**: registro manual de órdenes con alta y baja (informativo; no modifica posiciones automáticamente).

</details>

<details>
<summary><strong>3. Gastos fijos y variables (plan mensual)</strong></summary>
<br>

- Gastos recurrentes en **EUR · CLP · VES · USD** con filtros por tipo y moneda.
- Totales convertidos a EUR, creación rápida, edición y borrado.
- Son **planificación mensual**: no modifican saldos bancarios (así se indica en la UI).

</details>

<details>
<summary><strong>4. Simulador «Compra a Futuro»</strong></summary>
<br>

- Simula compras: nombre, precio, moneda, destinatario y plazo (1–36 meses).
- Reparto automático de cada cuota según sueldos.
- **Proyección de flujo de caja a 12 meses** con gráfico combinado (flujo neto y cuotas) y tabla mes a mes.
- Las compras simuladas **no** modifican cuentas ni movimientos reales.

</details>

<details>
<summary><strong>5. Ajustes, respaldo, temas y Acerca de</strong></summary>
<br>

- Edición de sueldos base, meta de ahorro y tasas manuales (especialmente `VES`).
- **Copia de seguridad completa** en JSON:
  - Exportar copia (`fileExporter`).
  - Importar copia con resumen y confirmación antes de reemplazar datos.
- **Cargar datos de demostración** y **Borrar todos los datos** con confirmación.
- **Apariencia**: `Sistema` · `Claro` · `Oscuro`.
- **Acerca de KaZa**: icono, descripción, versión, privacidad y **Desarrollada por Retsel**.

</details>

---

## Arquitectura

KaZa sigue una **arquitectura MVVM limpia y local-first**: las Views solo renderizan; los ViewModels `@Observable` orquestan; los Services concentran la lógica; SwiftData es la persistencia.

```mermaid
flowchart TB
    subgraph UI["Presentación · SwiftUI"]
        Root["RootTabView<br/>Onboarding si no hay miembros"]
        Tabs["5 pestañas<br/>Resumen · Cuentas · Gastos · Simulador · Ajustes"]
    end
    subgraph VMs["ViewModel · @Observable + @MainActor"]
        VMsAll["Dashboard · Accounts · BankDetail · Broker · Expenses · Simulator · Settings"]
    end
    subgraph Services["Dominio y Services"]
        FE["FinanceEngine<br/>conversión · reparto · broker · flujos · proyección"]
        Ledger["LedgerService<br/>movimientos ↔ saldo"]
        FX["FXRateService<br/>en vivo + fallback + manual"]
        CSV["CSVService<br/>parser · preview · export"]
        Backup["BackupService<br/>JSON backup/restore"]
        AppData["AppDataService<br/>onboarding · demo · borrado"]
    end
    subgraph Data["Persistencia local-first"]
        SD[("SwiftData<br/>10 modelos @Model")]
        Cloud["Fase 2 · CloudKit / CKShare"]
    end
    Root --> Tabs
    Tabs --> VMsAll
    VMsAll --> FE & Ledger & FX & CSV & Backup & AppData
    VMsAll --> SD
    SD -. "preparado" .-> Cloud
```

### Decisiones técnicas

| Decisión | Por qué |
|---|---|
| **SwiftUI + SwiftData + Swift Charts** | Estado reactivo con `@Query`, persistencia nativa y gráficos sin dependencias. |
| **Local-first, sin backend** | Privacidad: los datos financieros no salen del iPhone. |
| **Onboarding sin datos personales** | La app pública empieza vacía; la demo es ficticia y opcional. |
| **UUID + defaults, sin `unique`** | Compatibilidad con CloudKit/`CKShare` futura. |
| **LedgerService** | Garantiza que el saldo de la cuenta cambie con cada alta/edición/borrado/importación. |
| **Separación plan vs. real** | Gastos recurrentes y Simulador son planificación; Cuentas y movimientos son realidad. |
| **Backup JSON versionado** | Copia completa portable y restaurable sin nube. |
| **Tema dinámico + branding adaptativo** | Colores semánticos y `KaZaBrand` con apariencia clara/oscura. |
| **`PrivacyInfo.xcprivacy`** | Declara `UserDefaults` (`CA92.1`) y “sin datos recogidos / sin tracking”. |

Más detalle en [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) y [`docs/DEVELOPMENT.md`](docs/DEVELOPMENT.md).

---

## Modelo de datos

10 modelos `@Model` en SwiftData (`CasaFin/Models/Models.swift`):

```mermaid
erDiagram
    Member ||--o{ PurchasePlan : "reparto"
    Account ||--o{ BankTransaction : "tiene"
    Account ||--o{ BrokerPosition : "tiene"
    Account ||--o{ BrokerOrder : "registra"
    Account ||--o{ PortfolioSnapshot : "histórico"
    Member { UUID id; String name; Double monthlyIncome; Int sortOrder; String colorHex }
    SavingsGoal { UUID id; String name; Double targetAmount; Double currentAmount }
    CurrencyRate { UUID id; String code; Double rate; Bool isManual; Bool isVolatile }
    Account { UUID id; String name; String countryCode; String typeRaw; String currencyCode; Double balance; Double cashBalance }
    BankTransaction { UUID id; UUID accountID; Date date; String concept; Double amount; String category; Bool isFixed; String note }
    BrokerPosition { UUID id; UUID accountID; String ticker; Double shares; Double averageCost; Double currentPrice }
    BrokerOrder { UUID id; UUID accountID; String ticker; String sideRaw; Double quantity; Double price; String status }
    PortfolioSnapshot { UUID id; UUID accountID; Date date; Double value }
    ExpenseItem { UUID id; String name; Double amount; String currencyCode; Bool isFixed; Bool active }
    PurchasePlan { UUID id; String item; Double price; String currencyCode; String recipient; Int months; Date startDate }
```

---

## Datos de demostración

Solo se cargan si el usuario pulsa **“Probar con datos de demostración”** (o en tests UI con `-resetDemo`). Son **ficticios** y relativos a la fecha actual:

| Grupo | Datos demo |
|---|---|
| **Miembros** | Alex 2.400 € · Sam 1.800 € (57,14 % / 42,86 %) |
| **Meta** | Fondo de emergencia 10.000 € · ahorrado 2.500 € |
| **Tasas fallback** | USD `1.0720` · CLP `1079.67` · VES `1008.65` (VES volátil) |
| **Cuentas** | Cuenta Nórdica (ES, Corriente, EUR) 3.250 € · Andes Bank (CL, Corriente, CLP) 620.000 · Préstamo Andes (CL, Crédito, CLP) −1.250.000 · Banco Orinoco (VE, Corriente, VES) 42.500 · Broker Global (US, Broker, USD) 4.135 USD (efectivo 500 USD) |
| **Movimientos** | 30 movimientos en los últimos 3 meses: nóminas, alquiler 820 €, supermercado 450 €, internet 35 €, transporte 65 €, ocio 90 €, gastos comunes 120.000 CLP, cuota préstamo 95.000 CLP, internet móvil 28.000 VES |
| **Broker** | VOO 4 @ 380/460 · AAPL 5 @ 170/195 · MSFT 2 @ 350/410 → 3.635 USD + 500 efectivo = **4.135 USD** |
| **Histórico demo** | 6 snapshots mensuales (3.320 → 4.135) · 4 órdenes |
| **Gastos** | 8 gastos fijos/variables en EUR, CLP y VES |
| **Compras** | Portátil 1.200 € / 6 meses · Bicicleta 600 € / 4 meses |

---

## Instalación y ejecución

```bash
git clone https://github.com/Retselfernandez/KaZa.git
cd KaZa
xcodegen generate
open CasaFin.xcodeproj
```

```bash
brew install xcodegen   # si no lo tienes
xcodebuild -project CasaFin.xcodeproj -scheme CasaFin \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  build CODE_SIGNING_ALLOWED=NO
```

> **Nombre interno:** el target de Xcode se llama `CasaFin` por razones históricas; el nombre visible de la app es **KaZa** (`CFBundleDisplayName = KaZa`).

### iPhone físico

1. Activar **Modo desarrollador** en el iPhone.
2. Configurar `DEVELOPMENT_TEAM` en `project.yml` o en Xcode › Signing & Capabilities.
3. Compilar con `-allowProvisioningUpdates`, instalar con `xcrun devicectl` y confiar en el perfil en **Ajustes › General › Gestión de dispositivos y VPN**.

### Pruebas

```bash
xcodebuild -project CasaFin.xcodeproj -scheme CasaFin \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  test CODE_SIGNING_ALLOWED=NO
```

| Suite | Cobertura |
|---|---|
| `CasaFinTests` (18) | Demo ficticia, onboarding/borrado, reparto 1–2 miembros, conversión, **saldo ↔ movimientos**, importación con/sin ajuste de saldo, recálculo de broker, FX, CSV `,`/`;` + duplicados + round-trip, **XLSX real con fechas seriales**, **PDF digital + parser de importe/saldo**, **backup/restore completo**, proyección 12 meses |
| `CasaFinUITests` (4) | Drill-down banco + broker (cambio precio 460→515 ⇒ 4.355 USD), Ajustes tema Sistema/Claro/Oscuro + Acerca de con Retsel, **onboarding crear hogar**, **onboarding cargar demo** |

---

## Estructura del repositorio

```text
KaZa/
├── README.md
├── project.yml
├── CasaFin.xcodeproj/
├── CasaFin/
│   ├── CasaFinApp.swift            ← @main + contenedor + hooks debug de tests
│   ├── PrivacyInfo.xcprivacy       ← manifiesto de privacidad Apple
│   ├── Models/Models.swift         ← 10 modelos @Model
│   ├── Services/
│   │   ├── FinanceEngine.swift     ← motor financiero
│   │   ├── LedgerService.swift     ← movimientos ↔ saldo
│   │   ├── FXRateService.swift     ← tasas en vivo + fallback
│   │   ├── CSVService.swift        ← parser CSV/tabla y exportación
│   │   ├── XLSXReader.swift        ← ZIP + zlib + XML nativo para .xlsx
│   │   ├── PDFStatementParser.swift← PDFKit + Vision OCR + heurística de líneas
│   │   ├── StatementImportService.swift ← enrutador CSV/PDF/XLSX
│   │   ├── BackupService.swift     ← backup/restore JSON
│   │   └── AppDataService.swift    ← onboarding, demo, borrado
│   ├── ViewModels/                 ← 7 ViewModels @Observable
│   ├── Views/
│   │   ├── OnboardingView.swift    ← bienvenida + crear hogar/demo
│   │   ├── DashboardView.swift, AccountsView.swift, BankAccountDetailView.swift
│   │   ├── BrokerPortfolioView.swift, ExpensesView.swift, SimulatorView.swift
│   │   ├── SettingsView.swift, AboutView.swift, Components.swift, Theme.swift
│   │   └── ...
│   └── Assets.xcassets/            ← AppIcon, KaZaBrand, KaZaAppIcon, AccentColor
├── CasaFinTests/                   ← 18 tests unitarios
├── CasaFinUITests/                 ← 4 tests UI
├── brand/                          ← icono, lockups claro/oscuro, preview, AppIcon
├── docs/
│   ├── ARCHITECTURE.md · DEVELOPMENT.md · FEATURES.md
│   ├── PRIVACY.md · SUPPORT.md · APP_STORE.md
│   └── screenshots/
└── .github/                        ← plantillas de issues y PR
```

---

## Branding

<div align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="brand/KaZa-brand-lockup-dark.png">
  <img src="brand/KaZa-brand-lockup-light.png" alt="KaZa brand" width="380">
</picture>
<img src="brand/KaZa-app-icon-1024.png" alt="Icono KaZa" width="110">
</div>

| Color | Hex | Uso |
|---|---|---|
| Navy | `#0F172A` | Fondo principal, texto de marca |
| Emerald | `#10B981` | Crecimiento, positivos, acento principal |
| Cyan | `#06B6D4` | Acento global, datos y selección |
| Amber | `#F59E0B` | Alertas, flecha y detalles cálidos |

Archivos listos para producción en [`brand/`](brand/README.md).

---

## Roadmap

- [x] App iOS nativa SwiftUI + SwiftData + Swift Charts
- [x] Onboarding + datos demo ficticios (sin datos personales en producción)
- [x] Multidivisa con tasas en vivo + fallback local + manuales
- [x] Reparto proporcional por sueldo (1 o 2 miembros)
- [x] Cuentas por país con CRUD y drill-down
- [x] **Saldos coherentes** con alta/edición/borrado/importación de movimientos
- [x] Importación/exportación CSV con vista previa y duplicados
- [x] Broker con posiciones, rendimiento real y órdenes manuales
- [x] Simulador de compras con proyección de flujo a 12 meses
- [x] **Copia de seguridad JSON y restauración**
- [x] **PrivacyInfo.xcprivacy**, `ITSAppUsesNonExemptEncryption=NO`, política de privacidad y soporte
- [x] Acerca de, créditos y tema Sistema / Claro / Oscuro
- [x] Branding KaZa integrado (icono y lockups)
- [x] 18 tests unitarios + 4 tests UI
- [x] **Importación CSV, PDF (con OCR de respaldo) y Excel `.xlsx`**
- [ ] Perfiles específicos por banco para PDF/XLSX
- [ ] Sync opcional con CloudKit / `CKShare`
- [ ] Widgets y notificaciones de presupuesto
- [ ] Localización inglés
- [ ] Capturas finales 6.9"/6.5" y envío a App Store Connect / TestFlight

---

## Documentación detallada

- [Arquitectura](docs/ARCHITECTURE.md)
- [Guía de desarrollo](docs/DEVELOPMENT.md)
- [Funcionalidades](docs/FEATURES.md)
- [Política de privacidad](docs/PRIVACY.md)
- [Soporte](docs/SUPPORT.md)
- [Checklist App Store](docs/APP_STORE.md)
- [Branding](brand/README.md)

---

<div align="center">

**KaZa — Tu hogar financiero global**

Desarrollada por **[Retsel](https://github.com/Retselfernandez)** · Hecha con SwiftUI, SwiftData y Swift Charts.

</div>
