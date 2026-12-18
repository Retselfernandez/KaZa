# Checklist de publicación en App Store — KaZa MVP

## 1. Cuenta y configuración previa

- [ ] Apple Developer Program activo y acuerdos firmados (99 $/año).
- [ ] Decidir el **bundle ID definitivo** antes de crear la app en App Store Connect (actual `es.lester.casafin`; alternativa recomendada de marca: `com.retselfernandez.kaza`).
- [ ] Configurar `DEVELOPMENT_TEAM` en `project.yml` o en Xcode › Signing & Capabilities.
- [ ] Crear la app en App Store Connect con el bundle ID elegido.

## 2. Ficha de App Store Connect

**Nombre:** KaZa  
**Subtítulo:** Finanzas familiares multidivisa  
**Categoría principal:** Finance (Finanzas)  
**Categoría secundaria:** Productivity (Productividad)  
**Precio:** Gratis  
**Edad:** 4+  
**Idioma principal:** Español (España)

### Descripción sugerida

> KaZa es tu hogar financiero global: reúne cuentas, gastos, inversiones y metas de ahorro en una sola app, en varias monedas y con reparto proporcional de gastos según los ingresos de cada persona.
>
> • Cuentas bancarias, crédito y broker en ES, CL, VE y US, con conversión a EUR.
> • Importa y exporta movimientos CSV con vista previa y detección de duplicados.
> • Reparto automático de gastos compartidos según los sueldos.
> • Simulador de compras a plazos con proyección de flujo a 12 meses.
> • Tasas de cambio en vivo con respaldo local y ajuste manual.
> • Modo claro, oscuro y Sistema.
> • Local-first: tus datos se guardan en tu iPhone; no pedimos credenciales bancarias.
>
> Desarrollada por Retsel.

**Palabras clave:** finanzas, familia, presupuesto, gastos, ahorro, cuentas, multidivisa, broker, inversión

**URL de soporte:** publicar `docs/SUPPORT.md` (o página web)  
**URL de política de privacidad:** publicar `docs/PRIVACY.md` (o página web)  
**URL de marketing (opcional):** README público o página del proyecto

## 3. Privacidad y cumplimiento

- [ ] Publicar la política de privacidad en una URL accesible sin login (GitHub Pages, web propia, etc.).
- [ ] Publicar la página de soporte en una URL accesible.
- [ ] App Privacy en App Store Connect:
  - **Data Not Collected** si no se añade analítica ni crash reporting de terceros.
  - Sin seguimiento (tracking = No).
- [ ] `PrivacyInfo.xcprivacy` incluido en el bundle (UserDefaults `CA92.1`; sin datos recogidos; sin tracking). Verificado en `CasaFin.app/PrivacyInfo.xcprivacy`.
- [ ] `ITSAppUsesNonExemptEncryption = NO` en Info.plist (solo HTTPS estándar). Verificado en build.
- [ ] Revisar que el repo público no contenga credenciales, equipo de desarrollo ni datos personales (ver `docs/APP_STORE.md#8-historial-de-git`).
- [ ] Aviso en la ficha/descripción: herramienta de organización; no es asesoramiento financiero ni ejecuta operaciones.

## 4. Material creativo

- [ ] Icono 1024×1024 opaco sin alpha (`CasaFin/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`). ✅
- [ ] Capturas obligatorias iPhone 6.9" (por ejemplo 1320×2868) y 6.5":
  - Resumen (claro y oscuro)
  - Onboarding
  - Cuentas / detalle bancario
  - Broker / rendimiento
  - Simulador
  - Ajustes / Acerca de KaZa
- [ ] (Opcional) vídeo preview de 15–30 s.
- [ ] Notas de versión (`1.0.0 — MVP inicial…`).

## 5. Build y TestFlight

1. En Xcode: esquema **CasaFin**, destino *Any iOS Device (arm64)*, configuración **Release**.
2. Product › Archive.
3. Distribute App › App Store Connect › Upload.
4. Esperar procesamiento y añadir el build a **TestFlight**.
5. Probar con 5–10 personas:
   - Onboarding con hogar nuevo.
   - Onboarding con demo.
   - Alta/edición de cuenta y movimiento (comprobar que cambia el saldo).
   - Importar CSV (actualizar saldo sí/no).
   - Broker: añadir ticker, cambiar precio, añadir/eliminar orden, rendimiento.
   - Backup: exportar JSON, borrar todo, importar JSON.
   - Tema Sistema/Claro/Oscuro, modo avión para FX.
6. Corregir feedback y enviar a revisión.

## 6. Notas para App Review

- No hay login ni cuenta de prueba (todo es local).
- La app no se conecta a bancos; solo importa CSV/TSV elegidos por el usuario.
- El servicio de tasas es `open.er-api.com`; sin conexión usa tasas locales.
- Incluir explicación de que los datos de demostración son ficticios y opcionales.

## 7. Pendiente recomendado antes de submit (no bloquea compilar)

- [ ] Perfiles específicos por banco para PDF/XLSX (la importación genérica CSV/PDF/XLSX ya está implementada).
- [ ] Sincronización iCloud/CloudKit opcional.
- [ ] Bloqueo con Face ID (opcional).
- [ ] Capturas finales y textos legales publicados con URL real.

## 8. Historial de git

La primera versión del repositorio privado contenía datos semilla personales. Antes de hacer el repositorio público:

- [ ] Confirmar que la rama `main` actual ya no contiene esos datos (se sustituyeron por onboarding + demo ficticia).
- [ ] Reescribir el historial (orphan branch / squash) o crear un repositorio limpio nuevo para evitar que los commits antiguos sigan siendo accesibles.
- [ ] Eliminar releases/tags antiguos que apunten a commits con datos personales.
