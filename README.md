# MacShot

**Capturá, anotá y pegá desde la barra de menú de tu Mac.**

Elegí una región o una pantalla completa, marcá lo importante y cerrá el editor. La imagen queda lista para pegar con ⌘V.

**v1.0.0 · 28 de diciembre de 2026 · macOS 15.2 o posterior**

[English](#english) · [Editor](#editor) · [Preferencias](#preferencias--settings) · [Captura de región](#captura-de-región--region-capture) · [Barra de menú](#barra-de-menú--menu-bar)

## Funciones

- Capturas Retina con varios monitores. La pantalla completa sigue al puntero.
- Recortes, flechas, texto con negrita, sombra y emojis, y fotos superpuestas con transparencia.
- Atajos globales configurables, acciones para Siri y apertura opcional al iniciar sesión.
- Cinco sonidos con vista previa y opción de silencio.
- Interfaz en español e inglés, con apariencia clara u oscura y Liquid Glass a partir de macOS 26.
- Edición local, sin cuentas, historial de capturas ni telemetría.

## Requisitos

Mac con Apple Silicon y macOS 15.2 o posterior. Para capturar, autorizá MacShot en **Ajustes del Sistema → Privacidad y seguridad → Grabación de pantalla y audio del sistema**. Si macOS lo pide, cerrá y volvé a abrir la misma copia.

## Empezar

Abrí `MacShot.app` y buscá la cámara en la barra de menú. Podés compilarla desde el código fuente con los pasos de [Desarrollo](#desarrollo).

| Acción | Atajo inicial |
| --- | --- |
| Capturar una región | ⌃⇧4 |
| Capturar pantalla completa | ⌃⇧3 |
| Capturar con temporizador | ⌃⇧S, luego 1–9 o 0 |
| Cancelar una selección | Esc |
| Abrir Preferencias | ⌘, |
| Pegar una foto en el editor | ⌘V |
| Deshacer / rehacer | ⌘Z / ⇧⌘Z |
| Eliminar la anotación seleccionada | Delete |
| Guardar un PNG sin cerrar | ⌘S |
| Cerrar y copiar | ⌘W o Listo |

El cierre copia la captura editada al portapapeles y reemplaza su contenido. Para conservar un archivo, usá ⌘S. MacShot crea `~/Desktop/shortcuts/` al guardar o abrir la carpeta por primera vez y usa un nombre único para cada PNG. Elegí otra ubicación en **Preferencias → General**.

### Capturar un menú con temporizador

Si ya usás el atajo de región, pulsá un número cuando aparezca el selector, antes de arrastrar. Por ejemplo, si asignaste **⌘S** a región, soltá **⌘S** y pulsá **5**. Sin número, el arrastre sigue capturando una región.

Pulsá **⌃⇧S**, soltá las teclas y pulsá **5** para tener cinco segundos. Abrí el menú que querés capturar y dejá el puntero en ese monitor. MacShot captura la pantalla completa al terminar la cuenta atrás y después abre el editor. Usá **Recortar** para quedarte solo con el menú.

También podés elegir **Capturar con temporizador** en la barra de menú. Elegí de 1 a 9 segundos o pulsá 0 para 10. Esc cierra el selector. Para cancelar la cuenta atrás, repetí el atajo o elegí **Cancelar temporizador**. Podés cambiar el atajo en **Preferencias → Atajos**. Asignarle ⌘S reemplaza Guardar en otras apps.

### Homebrew

Una vez publicados el ZIP firmado y el cask en el tap de DevnisG, se podrá instalar con estos comandos.

~~~sh
brew tap devnisg/tap
brew install --cask devnisg/tap/macshot
~~~

El cask se genera junto con el ZIP de distribución y usa su SHA-256.

## Editar una captura

- **Flecha**. Arrastrá para dibujarla. Movela desde el trazo o arrastrá cualquiera de sus dos extremos para cambiar longitud y dirección. La barra ajusta el color y el grosor.
- **Texto**. Hacé clic, escribí y pulsá Intro. Para corregirlo, hacé doble clic sobre el texto. Arrastrá el cuerpo para moverlo y la esquina inferior derecha para cambiar el tamaño. Podés ajustar color, negrita y sombra o abrir el selector de emojis.
- **Foto**. Elegí una imagen o pegala con ⌘V fuera de un campo de texto. Arrastrá la esquina para cambiar su tamaño sin deformarla.
- **Recortar**. Arrastrá sobre el área que querés conservar. Esc cancela antes de soltar. ⌘Z recupera el recorte anterior con sus anotaciones.

Usá **Seleccionar** para volver a cualquier anotación. Podés seguir editando después de guardar mientras la ventana esté abierta. El PNG y el portapapeles contienen una imagen plana.

## Preferencias

En **General**, elegí el idioma y activá o silenciá **Sonido de captura**. Probá Sutil, Burbuja, Cristal, Campana o Suave con el botón del altavoz. El sonido se reproduce una vez al completar cada captura.

En **Atajos**, pulsá la combinación que querés cambiar. Una letra conserva los modificadores actuales. Para reemplazarlos, ingresá la combinación completa o ajustá los botones y pulsá **Aplicar**. Usá al menos Control, Opción o Comando. Esc cancela y la flecha circular restaura el valor inicial. Si asignás ⌘S a una captura, dentro del editor sigue guardando el PNG.

## Siri y Atajos

Probá «Siri, captura la pantalla con MacShot» o «Siri, captura una región con MacShot». Para usar frases más cortas, entrá en **Preferencias → Siri → Abrir Atajos** y creá un atajo por acción si todavía no existe.

| Nombre para decirle a Siri | Acción de MacShot |
| --- | --- |
| Captura la pantalla | Capturar pantalla completa |
| Captura una región | Capturar una región |

Probá cada acción con ▶ en Atajos. Para una región, terminá la selección con el puntero. El idioma de Siri y los nombres de las acciones del sistema dependen de macOS.

## Desarrollo

Abrí `MacShot.xcodeproj` con Xcode 26 o posterior y su SDK de macOS. Ejecutá desde la raíz del repositorio.

~~~sh
bash scripts/test-configuration.sh
bash scripts/package-release.sh --local
bash scripts/package-release.sh --test-cask
bash scripts/audit-secrets.sh
~~~

La compilación local usa Apple Development y deja `dist/MacShot.app`. Podés especificar la identidad con `MACSHOT_SIGN_IDENTITY`. Las dos últimas pruebas requieren Homebrew y Gitleaks respectivamente. La app funciona sin esas herramientas.

Para distribuir, configurá `MACSHOT_SIGNING_IDENTITY` con la identidad Developer ID Application y `MACSHOT_NOTARY_PROFILE` con el perfil de notarización del Llavero. Ejecutá `bash scripts/package-release.sh "$HOME/MacShot-1.0.0"` con una carpeta de destino nueva fuera del repositorio. El script envía la app a Apple para notarizarla y verifica el resultado.

Publicá el ZIP y su archivo `.sha256` en la versión `v1.0.0` de `DevnisG/MacShot`. Copiá el `Casks/macshot.rb` generado al tap `DevnisG/homebrew-tap`.

## Licencia y autoría

[MIT](LICENSE) © 2026 Denis Gontero · [GitHub: DevnisG](https://github.com/DevnisG). El ícono de GitHub conserva la [licencia de Octicons](MacShot/Resources/Octicons-LICENSE.txt).

---

## English

**Capture, annotate and paste from the Mac menu bar.**

Select a region or an entire display, mark up the screenshot and close the editor. Press ⌘V to paste the result.

**v1.0.0 · December 28, 2026 · macOS 15.2 or later**

[Español](#macshot) · [Editor](#editor) · [Settings](#preferencias--settings) · [Region capture](#captura-de-región--region-capture) · [Menu bar](#barra-de-menú--menu-bar)

### Features

- Retina screenshots across multiple displays. Full screen captures the display under the pointer.
- Cropping, editable arrows, styled text, emoji and image overlays with transparency.
- Custom global keyboard shortcuts, Siri actions and optional launch at login.
- Five sounds with previews and a mute switch.
- English and Spanish, light and dark appearances, and Liquid Glass on macOS 26 or later.
- Local editing without accounts, screenshot history or analytics.

### Requirements

Apple Silicon Mac running macOS 15.2 or later. Allow MacShot under **System Settings → Privacy & Security → Screen & System Audio Recording**. Quit and reopen the same app if prompted.

### Getting started

Open `MacShot.app` and look for the camera in the menu bar. See [Development](#development) to build from source.

| Action | Default |
| --- | --- |
| Capture a region | ⌃⇧4 |
| Capture full screen | ⌃⇧3 |
| Timed screenshot | ⌃⇧S, then 1–9 or 0 |
| Cancel a selection | Esc |
| Open Settings | ⌘, |
| Paste a photo in the editor | ⌘V |
| Undo / redo | ⌘Z / ⇧⌘Z |
| Remove selected annotation | Delete |
| Save a PNG and keep editing | ⌘S |
| Close and copy | ⌘W or Done |

Closing the editor replaces the clipboard contents with the edited screenshot. Press ⌘S to keep a file. MacShot creates `~/Desktop/shortcuts/` on first save or when opening the folder and picks a unique filename for each PNG. Change the location in **Settings → General**.

### Capture a menu with the timer

If you already use the region shortcut, press a number when the selection overlay appears, before dragging. For example, if you mapped **⌘S** to region capture, release **⌘S** and press **5**. Dragging without a number still captures a region.

Press **⌃⇧S**, release the keys, then press **5** for five seconds. Open the menu you want to capture and leave the pointer on that display. When the countdown ends, MacShot captures the full display before opening the editor. Use **Crop** to keep just the menu.

You can also choose **Timed screenshot** from the menu bar. Choose 1–9 seconds or press 0 for 10. Esc dismisses the picker. To stop the countdown, repeat the shortcut or choose **Cancel timer**. Customize the shortcut in **Settings → Shortcuts**. Assigning ⌘S takes over Save in other apps.

### Install with Homebrew

Once the signed ZIP and the cask are published, install from DevnisG’s tap.

~~~sh
brew tap devnisg/tap
brew install --cask devnisg/tap/macshot
~~~

Packaging generates the cask with the SHA-256 of the final distribution ZIP.

### Editing a screenshot

- **Arrow**. Drag to draw. Move the shaft or drag either endpoint to change length and direction. Use the toolbar to change color and thickness.
- **Text**. Click, type and press Return. Double-click to edit the wording. Drag to move or pull the bottom-right corner to resize. Change color, bold or shadow, or open the emoji picker.
- **Photo**. Choose an image or press ⌘V outside a text field. Drag the corner to resize proportionally.
- **Crop**. Drag over the area to keep. Press Esc before releasing to cancel or ⌘Z to restore the previous image and annotations.

Use **Select** to revisit any annotation. Saving keeps the editor available for further changes. Both PNG and clipboard exports are flattened.

### Settings

Under **General**, choose your language and turn **Capture sound** on or off. Use the speaker button to preview Subtle, Bubble, Glass, Bell or Soft. A successful capture plays the selected sound once.

Under **Shortcuts**, click a key combination. Press a single letter to keep the current modifiers, or enter a full combination and click **Apply**. Include Control, Option or Command. Esc cancels. The circular arrow restores the default. If you assign ⌘S to a capture, it still saves the PNG while the editor is active.

### Siri and Shortcuts

Try “Siri, capture the screen with MacShot” or “Siri, capture a region with MacShot.” For shorter phrases, go to **Settings → Siri → Open Shortcuts** and add one shortcut for each missing action.

| Shortcut name to say to Siri | MacShot action |
| --- | --- |
| Capture the screen | Capture full screen |
| Capture a region | Capture a region |

Test each shortcut with ▶. Finish a region selection with the pointer. macOS controls the language of Siri and system actions.

### Development

Open `MacShot.xcodeproj` in Xcode 26 or later with the macOS SDK. Run these commands from the project root.

~~~sh
bash scripts/test-configuration.sh
bash scripts/package-release.sh --local
bash scripts/package-release.sh --test-cask
bash scripts/audit-secrets.sh
~~~

The local build uses Apple Development and produces `dist/MacShot.app`. Set `MACSHOT_SIGN_IDENTITY` to choose a certificate. The last two checks require Homebrew and Gitleaks respectively. Neither is a runtime dependency.

For distribution, set `MACSHOT_SIGNING_IDENTITY` to your Developer ID Application identity and `MACSHOT_NOTARY_PROFILE` to the Keychain profile for notarization. Run `bash scripts/package-release.sh "$HOME/MacShot-1.0.0"` with a new destination outside the repository. The script submits the app to Apple for notarization and verifies the result.

Publish the ZIP and its `.sha256` file in the `v1.0.0` release of `DevnisG/MacShot`. Copy the generated `Casks/macshot.rb` to the `DevnisG/homebrew-tap` tap.

### License and author

[MIT](LICENSE) © 2026 Denis Gontero · [GitHub: DevnisG](https://github.com/DevnisG). The GitHub mark retains the [Octicons license](MacShot/Resources/Octicons-LICENSE.txt).

---

### Editor

![Texto y flecha editable sobre el puente Golden Gate / Text and an editable arrow over the Golden Gate Bridge](github/imgs/home.jpeg)

### Preferencias / Settings

![Acerca de MacShot / About MacShot](github/imgs/settings.jpeg)

### Captura de región / Region capture

![Selección de una región del escritorio / Selecting a desktop region](github/imgs/capture.jpeg)

### Barra de menú / Menu bar

![Menú de MacShot con los atajos de captura / MacShot menu with capture shortcuts](github/imgs/menubar.png)
