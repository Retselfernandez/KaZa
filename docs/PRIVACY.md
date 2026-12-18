# Política de privacidad de KaZa

**Última actualización:** 18 de diciembre de 2026  
**Desarrollada por:** Retsel (Lester Fernandez-Cedeño)  
**Contacto:** [github.com/Retselfernandez](https://github.com/Retselfernandez)

## 1. Resumen

KaZa es una app de finanzas personales y familiares **local-first**. Toda la información que introduces (miembros, sueldos, cuentas, movimientos, inversiones, gastos, compras y metas) se guarda **únicamente en tu dispositivo** usando SwiftData (SQLite local).

- **No** creamos cuentas de usuario ni pedimos inicio de sesión.
- **No** pedimos credenciales ni acceso a tus bancos.
- **No** subimos tus datos financieros a servidores propios.
- **No** incluimos analítica, publicidad ni rastreadores de terceros.
- **No** vendemos ni compartimos datos personales.

## 2. Datos que se guardan en tu dispositivo

- Nombres e ingresos mensuales de los miembros del hogar.
- Cuentas, saldos, monedas, países, movimientos, categorías y notas.
- Posiciones de broker, precios, órdenes e histórico de valoración.
- Gastos recurrentes, compras simuladas y metas de ahorro.
- Preferencias locales (por ejemplo, el tema claro/oscuro).

Estos datos permanecen en tu iPhone y solo salen de él si tú decides exportar una copia de seguridad o un CSV mediante las funciones del sistema (Compartir/Archivos).

## 3. Conexiones de red

KaZa realiza una única petición de red opcional:

- **Tasas de cambio:** consulta `https://open.er-api.com/v6/latest/EUR` para obtener tasas de referencia USD, CLP y VES. La petición no incluye datos personales ni financieros; como cualquier petición HTTPS, el proveedor puede recibir tu dirección IP y datos técnicos básicos de la conexión.
- Si no hay conexión o el servicio falla, la app usa tasas locales de respaldo y las tasas manuales configuradas por el usuario.

No se envían movimientos, saldos, nombres, correos ni identificadores a ese servicio ni a ningún otro.

## 4. Copias de seguridad y exportaciones

Las copias de seguridad JSON, los CSV y la lectura de extractos PDF/XLSX se generan localmente y se guardan donde tú elijas (Archivos, iCloud Drive, etc.). Tú eres responsable de su custodia y de las copias que compartas.

## 5. Permisos

- La app no solicita acceso a contactos, ubicación, cámara, micrófono ni fotos.
- El selector de archivos del sistema solo accede a los archivos que tú eliges para importar o exportar.

## 6. Menores

KaZa no está dirigida a menores de 13 años y no recoge datos de nadie de forma remota.

## 7. Cambios en esta política

Si en el futuro se añade sincronización en la nube (por ejemplo, CloudKit) u otra función que envíe datos fuera del dispositivo, esta política se actualizará antes de habilitar dicha función y se indicará en la app y en la ficha de App Store.

## 8. Contacto

Para cualquier consulta sobre privacidad: [github.com/Retselfernandez](https://github.com/Retselfernandez) · fernandez.lester@gmail.com
