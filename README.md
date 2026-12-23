# Uso IA

Widget personal para Windows 10 y 11 que muestra cuánto queda de la suscripción de Claude (sesión de 5 horas y semana) y, si se quiere, del plan de ChatGPT según Codex. Flota en el rincón que elijas o se apoya sobre la barra de tareas. Viene en inglés y se puede pasar a español desde el menú (clic derecho) o desde los ajustes.

Proyecto personal, sin relación con Anthropic ni con OpenAI.

## De dónde sale el dato

| Barra | Quién lo informa | Cómo |
|---|---|---|
| Claude | El Claude Code oficial | `claude -p "/usage" --output-format stream-json`, campo [`usage_report`](https://code.claude.com/docs/en/agent-sdk/typescript#sdkusagereport) |
| GPT | El Codex oficial | `codex app-server`, método [`account/rateLimits/read`](https://github.com/openai/codex/blob/main/codex-rs/app-server/README.md) |

Son consultas locales de uso: no mandan mensajes al modelo ni gastan tokens.

## Seguridad

- El widget **no pide, no lee, no guarda y no transmite** claves ni tokens. La sesión la maneja cada programa oficial, y el ingreso se hace en la página del proveedor.
- En `%APPDATA%\UsoIA` guarda preferencias, los últimos porcentajes con su hora y un registro de cambios de estado.
- Del archivo de estado de Claude Code (`.claude.json`, que no es el de credenciales) lee un solo número: la hora del último dato, para no mostrar uno viejo como nuevo.
- Sin telemetría propia. A Claude Code lo llama con su telemetría apagada.

## Carpetas

- `src/UsoIA/Core`: lectura e interpretación de datos (sin dependencias).
- `src/UsoIA/UI`: ventana, barra, ajustes, ícono.
- `tests/CoreTests`: pruebas. `dotnet run --project tests/CoreTests`
- `installer`: instalador (Inno Setup), por usuario y sin administrador.
- `tools`: servidor de prueba con datos inventados y recorrido con capturas en Windows.
- `.github/workflows/construir.yml`: compila, instala y prueba en una máquina Windows. El instalador queda en la rama `resultado-windows-2025`.

Compilar: `dotnet build src/UsoIA/UsoIA.csproj -c Release`. Corre sobre .NET Framework 4.8, que ya viene con Windows.
