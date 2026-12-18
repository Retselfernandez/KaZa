# Soporte de KaZa

**App:** KaZa — Tu hogar financiero global  
**Desarrollada por:** Retsel  
**Contacto:** [github.com/Retselfernandez](https://github.com/Retselfernandez) · fernandez.lester@gmail.com

## Preguntas frecuentes

### ¿Dónde se guardan mis datos?
Solo en tu iPhone (SwiftData local). No hay servidor ni cuenta de usuario. Si borras la app o los datos desde Ajustes, se eliminan del dispositivo. Exporta una copia de seguridad periódicamente desde **Ajustes › Datos y copia de seguridad**.

### ¿KaZa se conecta a mi banco?
No. KaZa no pide credenciales bancarias ni se conecta a bancos. Puedes importar movimientos desde un archivo **CSV/TSV, PDF o Excel (.xlsx)** exportado por tu banco o crearlos manualmente.

### ¿Cómo importo un extracto (CSV, PDF o XLSX)?
1. Abre **Cuentas** y pulsa `⋯` → **Importar movimientos (CSV)**, o entra en una cuenta bancaria y pulsa el icono de importar.
2. Elige el archivo.
3. Revisa la vista previa: filas seleccionadas, duplicados detectados, cuenta destino y si quieres actualizar el saldo de la cuenta. Si un importe tiene el signo equivocado, toca el importe para invertirlo.
4. Confirma la importación.

Formatos admitidos: CSV/TSV (`;`, `,`, tabulador o `|`), PDF digital o escaneado (OCR), y Excel `.xlsx`; importes con coma o punto decimal; fechas `dd/MM/yyyy`, `yyyy-MM-dd` y seriales de Excel.

### ¿Cómo se calcula el reparto de gastos?
Es proporcional a los ingresos configurados en **Ajustes › Sueldos base**:
`parte_A = ingreso_A / (ingreso_A + ingreso_B)`. Si solo hay un miembro, asume el 100 %.

### ¿Por qué cambia el saldo del broker cuando edito un precio?
El saldo de una cuenta broker se calcula automáticamente como `Σ(acciones × precio actual) + efectivo`. Al editar un precio se actualiza el saldo y el snapshot del mes actual.

### ¿Los gastos recurrentes y el simulador modifican mis cuentas?
No. Los **Gastos** son tu plan mensual y el **Simulador** es una proyección de compras a plazos. Los movimientos reales de **Cuentas** sí actualizan el saldo de la cuenta.

### ¿Qué pasa si no hay conexión?
La app funciona sin conexión. Las tasas de cambio usan el último valor guardado o las tasas locales de respaldo (`USD 1,0720`, `CLP 1.079,67`, `VES 1.008,65`). Puedes editarlas manualmente en Ajustes.

### ¿Cómo cambio entre modo claro, oscuro y sistema?
**Ajustes › Apariencia**: Sistema, Claro u Oscuro.

### ¿Cómo restauro una copia de seguridad?
**Ajustes › Datos y copia de seguridad › Importar copia de seguridad** y elige un JSON exportado previamente por KaZa. Se reemplazarán los datos actuales tras confirmar.

### ¿Puedo usar KaZa en varios dispositivos sincronizados?
Todavía no hay sincronización en la nube; el modelo de datos está preparado para CloudKit/`CKShare` en una fase futura.

## Reportar un problema

Abre un issue en el repositorio de GitHub o escribe a fernandez.lester@gmail.com indicando:
- Modelo de iPhone y versión de iOS.
- Versión de KaZa (Ajustes › Acerca de KaZa).
- Pasos para reproducir y captura si aplica.

## Descargo de responsabilidad

KaZa es una herramienta de organización financiera personal. No es un asesor financiero, no ejecuta operaciones reales ni ofrece asesoramiento de inversión. Las tasas de cambio son orientativas.
