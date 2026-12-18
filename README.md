# FD Clean — iOS (iPhone 11 / iOS 16+)

Aplicación nativa **100% local y sin conexión a internet** en **Swift + SwiftUI + PhotoKit**, optimizada para **iPhone 11** (A13 Bionic, pantalla 6.1", 4 GB RAM).

## Características
- **Privacidad total:** sin tráfico de red (`isNetworkAccessAllowed = false` en PhotoKit; no descarga nada de iCloud ni envía fotos a servidores).
- **4 motores de detección local sobre miniaturas:**
  1. **Fotos borrosas / movidas:** varianza del Laplaciano 3×3 en escala de grises acelerada por CoreGraphics.
  2. **Duplicados / ráfagas:** dHash perceptual de 64 bits con agrupación exacta y selección automática de **"Mejor toma"** (no seleccionada) + preselección de copias.
  3. **Capturas y memes viejos:** detección nativa de capturas (`PHAssetMediaSubtype.photoScreenshot`) y álbum de **WhatsApp** con antigüedad configurable (30 días por defecto).
  4. **Fotos oscuras o quemadas:** detección de brillo promedio extremo y saturación de sombras/altas luces.
- **Eliminación segura (Eliminado recientemente):** utiliza `PHAssetChangeRequest.deleteAssets` tras confirmación en la app y confirmación del sistema iOS, moviendo las fotos al álbum **Eliminado recientemente** (30 días de respaldo).
- **Modo Revisión Rápida (deslizar)**, **visor a pantalla completa con zoom**, **tema oscuro grafito** e **icono oficial FD Clean** listo en `Assets.xcassets`.

---

## Cómo instalar en tu iPhone 11

> **Nota:** Apple solo permite compilar binarios `.ipa` desde macOS (Xcode). Puedes elegir cualquiera de estas dos opciones:

### Opción A — Si tienes Mac (Xcode)
1. Abre `FDClean.xcodeproj` en **Xcode 15 o superior**.
2. Selecciona el target **FDClean** → pestaña **Signing & Capabilities** → elige tu Apple ID en **Team** (si lo necesitas, cambia el Bundle Identifier a uno único como `com.tuNombre.fdclean`).
3. Conecta tu **iPhone 11** por cable USB, desbloquéalo y pulsa **Run (⌘R)**.

### Opción B — Sin Mac (desde Windows + iPhone 11 gratis con GitHub Actions)
1. Sube la carpeta `fd-clean-ios` a un repositorio privado en GitHub.
2. En la pestaña **Actions**, ejecuta el workflow **Build FD Clean iOS (.ipa for iPhone 11)** (compila y corre las pruebas en un Mac de GitHub automáticamente).
3. Descarga el artefacto **`FDClean-iOS.ipa`** en tu PC con Windows.
4. Instala `FDClean-iOS.ipa` en tu iPhone 11 usando **Sideloadly** o **AltStore** (firmando con tu Apple ID gratuito).
