# Instalar Uso IA en Mac

[In English](install-on-mac.md)

Hace falta macOS 13 (Ventura) o posterior. Es la misma app para chip Apple (M1 en adelante) y para Intel.

1. Bajá `UsoIA-Mac.dmg` de la rama [`resultado-mac`](../../../tree/resultado-mac).
2. Abrilo y arrastrá **Uso IA** a la carpeta **Applications** (Aplicaciones).
3. Abrí **Uso IA** desde Aplicaciones. La primera vez, macOS la va a frenar con un aviso: es lo esperado (abajo está el porqué). Cerrá el aviso sin mandarla a la papelera.
4. Entrá al menú Apple, **Configuración del Sistema**, **Privacidad y seguridad**, y bajá hasta **Seguridad**. Al lado del nombre de Uso IA tocá **Abrir de todos modos** (en algunas Mac dice **Abrir igualmente**), confirmá y poné la contraseña de tu Mac.

El botón está disponible más o menos una hora después de haber intentado abrirla. Si no lo ves, volvé a abrir la app y mirá de nuevo. Se hace una sola vez. Son los [pasos oficiales de Apple](https://support.apple.com/es-lamr/guide/mac-help/mh40616/mac).

**No hace falta desactivar ninguna protección de la Mac ni pegar comandos en la Terminal.** Si una guía te lo pide para esta app, no lo hagas.

## Por qué aparece el aviso

Uso IA no está firmada con una cuenta paga de desarrollador de Apple, así que Apple no la revisó. El aviso dice eso: que no puede verificarla. Abrila solo si la bajaste de este repositorio. El código está completo acá, y al lado del descargable está `sha256.txt`, para comprobar que el archivo es el mismo.

## Conectar la cuenta

El widget le pide el dato a Claude Code, el programa oficial de Anthropic. Si ya lo usás en esa Mac con tu cuenta, no hay que hacer nada. Si no, el botón **Instalar** o **Conectar** abre la Terminal con el programa oficial y el ingreso se hace en la página de Claude. La sesión queda en el Llavero de la Mac, a cargo de Claude Code; el widget no la lee.

GPT aparece si tenés Codex con la sesión abierta. También se prende en Ajustes.

## Usarlo

- **Idioma:** abre en inglés. Para pasarlo a español, clic derecho sobre el widget y **Español**, o en Ajustes (**Settings**).
- **Flotando:** se arrastra con el mouse a cualquier lugar.
- **En la barra de menú:** se elige en Ajustes. Tocando los números se abre el detalle.
- **Menú:** clic derecho sobre el widget o sobre el ícono de arriba.
- **Si no lo encontrás:** volvé a abrir Uso IA desde Aplicaciones.

## Desinstalar

Si activaste **Abrir al iniciar sesión**, apagalo en Ajustes. Después elegí **Salir** en el menú, mandá la app a la papelera y borrá la carpeta `UsoIA` de `~/Library/Application Support`.

## Qué se probó

En Macs de GitHub con macOS 15, 26 y 27 (chip Apple) y con macOS 15 y 26 (Intel), con el Claude Code oficial y **datos inventados**. En la Intel con macOS 26 no se pudieron probar los botones **Conectar** e **Instalar**, por un problema de esa Mac de prueba. Todavía no se probó en una Mac de uso diario con una cuenta real, ni en macOS 13 y 14.
