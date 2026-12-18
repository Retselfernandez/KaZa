# Funcionalidades de KaZa

Recorrido funcional detallado por cada flujo de la app.

## 0. Primer arranque (onboarding)

- La app pública arranca **sin datos** y muestra `OnboardingView`.
- Explica qué hace la app y la privacidad local-first.
- **Crear mi hogar** abre un formulario:
  - Miembro 1 (nombre e ingreso mensual obligatorios).
  - Miembro 2 opcional.
  - Meta de ahorro opcional (nombre, objetivo y ahorrado).
  - Al guardar se crean los miembros, la meta si procede y las tasas de cambio por defecto. No se crean cuentas ni movimientos.
- **Probar con datos de demostración** carga un hogar ficticio (Alex y Sam) con cuentas, movimientos, broker, gastos y compras relativos a la fecha actual.
- Si se borran todos los datos desde Ajustes, la app vuelve al onboarding.

## 1. Resumen

- Card de **Balance consolidado (EUR)** con activos y deudas.
- Card de **Meta de ahorro** con barra de progreso y restante.
- Card de **Reparto proporcional**:
  - `parte_A = ingreso_A / (ingreso_A + ingreso_B)`; con un solo miembro, 100 %.
  - Muestra porcentaje, ingreso y parte del plan de gastos de cada persona.
- Card de **Tasas de cambio**:
  - USD, CLP, VES (badge Volátil en VES).
  - Botón **Actualizar tasas en vivo** (`open.er-api.com`), fallback local y aviso de origen.
- **Gráfico de flujo mensual** con barras agrupadas de ingresos y gastos en EUR.
- Cabecera con el lockup horizontal de KaZa adaptado al tema claro/oscuro.

## 2. Cuentas

### Lista y filtros
- Filtros por país: Todos, ES, CL, VE, US.
- Cada tarjeta muestra bandera, nombre, tipo, país, saldo nativo y equivalente EUR.
- Menú por cuenta: Editar / Eliminar (con confirmación y borrado en cascada).

### CRUD de cuentas
- Nombre, país, tipo (Corriente, Tarjeta/Crédito, Broker/Inversión, Ahorro), moneda (EUR, USD, CLP, VES) y saldo (o efectivo si es broker).

### Coherencia de saldos
- Al **crear** un movimiento: `saldo += importe`.
- Al **editar** un movimiento: `saldo += (importe_nuevo − importe_anterior)`.
- Al **eliminar** un movimiento: `saldo −= importe`.
- Todo lo anterior se gestiona en `LedgerService`.

### Importar extractos (CSV / PDF / XLSX) y exportar CSV
- Menú `⋯`: Importar movimientos (CSV, PDF, XLSX), Exportar cuentas CSV, Exportar movimientos CSV.
- **CSV/TSV/TXT**: parser propio con `; , tab |`, comillas e importes localizados.
- **PDF**: PDFKit extrae texto; si la página es imagen se aplica OCR con Vision. Heurística de líneas con fecha + concepto + importe (y saldo final si existe).
- **XLSX**: lector ZIP + deflate (`zlib`) y XML de hojas/celdas; soporta cadenas compartidas, inline strings y fechas seriales de Excel.
- `CSVImportPreviewSheet` muestra:
  - Cuenta destino (si se importa desde la lista global).
  - Archivo, totales de gastos/ingresos y número seleccionado.
  - Aviso de duplicados detectados (desmarcados automáticamente).
  - Toggle **Actualizar saldo de la cuenta**: suma el neto importado al saldo actual; desactívalo si el saldo ya incluye esos movimientos.
  - Lista de borradores con checkbox, categoría detectada y **botón en el importe para invertir el signo** (gasto ↔ ingreso).
- Soporta delimitadores `;`, `,`, tabulador y `|`; comillas; importes `1.234,56`, `-45,90`, `(12,50)`; fechas `dd/MM/yyyy`, `yyyy-MM-dd`, ISO 8601 y seriales de Excel.

### Detalle de cuenta bancaria / crédito
- Selector de mes con menú.
- Flujo neto en moneda nativa + equivalente EUR.
- Ingresos y gastos.
- Desglose por categoría con barras y porcentajes.
- Movimientos editables con hoja de edición (gasto/ingreso, concepto, importe, fecha, categoría, fijo, nota) y borrado con confirmación.

### Detalle de broker
- Cabecera: valor total calculado = posiciones + efectivo, invertido, efectivo y ganancia.
- **Posiciones**: editar precio (con impacto y recálculo de saldo y snapshot del mes), añadir ticker y eliminar ticker.
- **Rendimiento**: gráfico de área/línea con los snapshots reales del usuario, rentabilidad del periodo e histórico. Si hay menos de 2 snapshots muestra estado vacío.
- **Órdenes**: registro manual con alta y baja. No modifica posiciones ni saldos automáticamente (se indica en la UI).

## 3. Gastos

- Plan mensual de gastos fijos y variables en EUR, USD, CLP o VES.
- Filtros por tipo y moneda; totales convertidos a EUR.
- Crear, editar y eliminar.
- **No modifican saldos bancarios** (así se indica en la tarjeta resumen).

## 4. Simulador «Compra a Futuro»

- Alta de compras simuladas: nombre, precio, moneda, destinatario, meses (1–36).
- Reparto automático según sueldos con barra y desglose.
- Proyección de flujo de caja a 12 meses con gráfico combinado (barras de flujo neto + línea de cuotas) y tabla mes a mes.
- Las compras simuladas **no** modifican cuentas ni movimientos reales.

## 5. Ajustes

- **Sueldos base** editables y reparto recalculado.
- **Meta de ahorro** editable.
- **Tasas de cambio**: en vivo, fallback, manuales (especialmente VES).
- **Apariencia**: Sistema / Claro / Oscuro.
- **Acerca de KaZa**: icono, descripción, versión, privacidad y “Desarrollada por Retsel”.
- **Datos y copia de seguridad**:
  - Exportar copia JSON completa.
  - Importar copia JSON con resumen y confirmación (reemplaza todos los datos).
  - Cargar datos de demostración.
  - Borrar todos los datos (vuelve al onboarding).

## 6. Formato CSV esperado

Cabecera aconsejada (el orden puede variar; se detecta por nombre):

```csv
Fecha;Concepto;Importe;Categoria;Fijo;Nota
2026-12-04;Supermercado;-45,90;;0;
2026-12-05;Nómina;2400,00;;0;
```

- Positivo = ingreso; negativo = gasto.
- Cabeceras en español o inglés (`date`, `description`, `amount`).
- Sin cabecera: se asume 0=fecha, 1=concepto, 2=importe.
- Si falta categoría se asigna por palabras clave; si falta `Fijo` se marca variable.
