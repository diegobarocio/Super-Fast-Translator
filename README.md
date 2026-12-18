# Super Fast Translator

Traductor flotante para macOS. Abre una barra de Liquid Glass junto al puntero, traduce una palabra o frase y haz clic en el resultado para copiarlo. La barra se cierra para que puedas seguir escribiendo.

## Instalar desde Terminal

Requiere macOS 26 o posterior. El ZIP universal incluye Apple Silicon e Intel. La descarga y el uso son gratuitos.

```sh
release='https://github.com/diegobarocio/Super-Fast-Translator/releases/download/v0.1.0'
curl -fLO "$release/Super-Fast-Translator-macOS.zip" &&
curl -fLO "$release/Super-Fast-Translator-macOS.zip.sha256" &&
shasum -a 256 -c Super-Fast-Translator-macOS.zip.sha256 &&
ditto -x -k Super-Fast-Translator-macOS.zip . &&
open 'Super Fast Translator.app'
```

La distribución se firma localmente (ad hoc) y se ofrece sin notarización. Según cómo la descargues y la configuración de tu Mac, Gatekeeper puede mostrar una advertencia. También puedes compilarla localmente siguiendo las instrucciones de abajo. [Cómo verifica apps macOS](https://support.apple.com/es-mx/102445)

## Usar la app

Al abrirla, aparece un ícono en la barra de menú.

1. Presiona `⌘⌥T` o elige **Traducir** desde el menú de Super Fast Translator.
2. Haz clic en los códigos de idioma para seleccionar el origen y el destino. La flecha intercambia los idiomas. El menú incluye **Español (México)**.
3. Si macOS necesita el modelo del par seleccionado, elige **Instalar o verificar idiomas**. Una vez descargado, el motor traduce en el equipo.

### Cambiar el atajo

Abre el ícono de Super Fast Translator y entra en **Configuración…**. Haz clic en el atajo actual y presiona una combinación con `⌘`, `⌥` o `⌃`. Puedes sumar `⇧`. Si macOS rechaza la combinación, se conserva el atajo anterior. **Restaurar predeterminado** vuelve a `⌘⌥T` si está disponible.

### Privacidad

La app usa el [motor de traducción local de Apple](https://developer.apple.com/documentation/translation/translationsession). Algunas variantes comparten el modelo general. Con Apple Intelligence disponible, la app puede mostrar una alternativa regional. **Usar contexto del campo activo** es opcional y requiere permiso de Accesibilidad. Lee un fragmento pequeño alrededor del cursor cuando la app activa lo expone y lo procesa localmente. El contexto no se guarda.

## Compilar y contribuir

Para compilar desde Terminal necesitas Xcode 26.4 o posterior. El proyecto usa Swift Package Manager y los frameworks de macOS.

```sh
git clone https://github.com/diegobarocio/Super-Fast-Translator.git
cd Super-Fast-Translator
bash build-app.sh &&
open 'dist/Super Fast Translator.app'
```

Ejecuta `swift test` para correr las pruebas. Para incluir las que usan los modelos de traducción de tu Mac, instala español e inglés y ejecuta `SFT_TEST_INSTALLED_LANGUAGES=1 swift test`.

Puedes reportar errores y sugerencias en [Issues](https://github.com/diegobarocio/Super-Fast-Translator/issues). Incluye tu versión de macOS y los pasos para reproducir el problema. Las contribuciones se reciben mediante pull requests. El código se distribuye bajo la [licencia MIT](LICENSE).

## Crear una versión

`bash package-release.sh` genera un ZIP universal en `dist/` con su SHA-256. GitHub Actions compila y prueba los cambios. Un tag `vX.Y.Z` prepara un Release en borrador con estos archivos para revisión.

Antes de publicar, revisa el ZIP y su SHA-256 e indica el estado de la firma en las notas de la versión.

## English quick start

Super Fast Translator is a free, open-source translation palette for macOS 26 or later. Use the Terminal commands under **Instalar desde Terminal** to download it or under **Compilar y contribuir** to build it locally. Press `⌘⌥T` to open the palette and click a translation to copy it. You can change the shortcut under **Configuración…** in the menu bar.
