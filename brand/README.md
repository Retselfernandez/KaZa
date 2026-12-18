# Branding de KaZa

Marca geométrica que combina **hogar + K + flecha de crecimiento** con una paleta fintech: navy profundo, esmeralda, cian y ámbar.

## Archivos

| Archivo | Uso |
|---|---|
| `KaZa-app-icon-1024.png` | Icono de la app 1024×1024 opaco, full-bleed (sin transparencia) |
| `AppIcon.appiconset/` | Asset catalog listo para Xcode |
| `KaZa-brand-lockup-light.png` | Lockup horizontal transparente para fondos claros |
| `KaZa-brand-lockup-dark.png` | Lockup horizontal transparente para fondos oscuros (texto blanco) |
| `KaZa-brand-preview.png` | Vista previa: icono + lockup claro + lockup oscuro |

## Paleta

| Token | Hex |
|---|---|
| Navy | `#0F172A` |
| Emerald | `#10B981` |
| Cyan | `#06B6D4` |
| Amber | `#F59E0B` |

## Uso en la app

- `Assets.xcassets/AppIcon.appiconset` usa `KaZa-app-icon-1024.png`.
- `Assets.xcassets/KaZaBrand.imageset` contiene las variantes clara y oscura; SwiftUI elige automáticamente según el `colorScheme` activo.
- `Assets.xcassets/KaZaAppIcon.imageset` muestra el icono en `Ajustes` y `Acerca de KaZa`.
- El lockup aparece en la cabecera de **Resumen** y **Ajustes** mediante `KaZaBrandHeader`.

## Origen

- Icono recortado y adaptado a full-bleed 1024 desde la captura original del usuario (tile ~334 px, escalado de alta calidad).
- Lockup horizontal con fondo eliminado y variante oscura generada automáticamente.
