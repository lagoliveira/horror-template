# Horror Template

Plantilla de proyecto para **terror atmosférico en primera persona** en **Godot 4.8**, con arquitectura basada en componentes y máquina de estados jerárquica (LimboAI).

> **Esta es una plantilla de desarrollo, no un juego terminado.** La demo usa
> geometría graybox y audio placeholder CC0. La arquitectura, la UI, la
> accesibilidad, la localización, las pruebas y el pipeline de exportación están
> implementados y validados; el contenido es tuyo para reemplazar.

**Idiomas:** [English](README.md) · [Português (BR)](README.pt-BR.md) · Español

---

## Qué incluye

- **Personaje por componentes**: cámara, movimiento, interacción, objetos, linterna, audio e input aislados.
- **HSM determinista** (LimboAI 1.8.1) controlada por `CharacterBase`.
- **Autoloads**: `EventBus`, `ItemManager`, `GameManager`, `SoundManager`, `SettingsManager`.
- **Resources de datos**: `CharacterDefinition`, `MovementData`, `SectorData`, `ItemDefinition`, `LoreEntry`.
- **Disparadores de entorno**: `DeathTrigger`, `EndingTrigger`, `SectorGate`, `PickupItem`.
- **Flujo de UI completo**: menú, HUD, pausa, lector de lore, game over y endings.
- **Sectores** con `LevelManager`, carga asíncrona y puntos de aparición.
- **Accesibilidad**: escala de texto 100–150%, reasignación de teclado/mando, reducción de movimiento, subtítulos de lore, subtítulos de sonidos no verbales y vibración opcional.
- **Localización**: `pt_BR` (fuente/fallback), `en` y `es` en `translations/strings.csv`, con cambio en runtime.
- **Demo de dos sectores**: 2 objetos, 2 entradas de lore, puerta, muerte y ending.
- **Suite headless** y gate `tools/validate.sh` (falla con cualquier `ERROR`/`WARNING`).
- **Pipeline de exportación Linux/X11** con staging limpio que elimina herramientas de desarrollo.

## Requisitos

- **Godot 4.8-stable** (Forward+, Jolt Physics).
- **Linux, Windows o macOS** para abrir y ejecutar el proyecto.
- La GDExtension **LimboAI 1.8.1** ya está en `addons/limboai`.
- Solo el preset de exportación **Linux/X11** viene configurado. Para Windows/macOS hay que crear el preset e instalar las plantillas de Godot.

## Primeros pasos

1. Descarga y extrae el zip.
2. En Godot 4.8, elige **Import**, selecciona `project.godot` y pulsa **Import & Edit**.
3. Pulsa **F5** (o el botón Play).

La primera apertura importa los assets y puede tardar un poco. Si el proyecto pide
una escena principal, usa `res://scenes/ui/main_menu.tscn`.

## Controles

| Acción | Teclado / Ratón | Mando |
|---|---|---|
| Moverse | `W` `A` `S` `D` | Stick izquierdo |
| Mirar | Ratón | Stick derecho |
| Correr | `Shift` | Gatillo derecho |
| Interactuar | `E` | `X` / Cuadrado |
| Linterna | `F` | `Y` / Triángulo |
| Estado | `T` | `B` / Círculo |
| Zoom | Botón derecho | Botón superior derecho |
| Pausa | `Esc` | `Start` |

Todas las acciones principales se pueden reasignar en **Opciones → Controles**.
`E` y el botón de interacción del mando también confirman el control enfocado en
los menús.

## Estructura del proyecto

```
project.godot
export_presets.cfg          # preset Linux/X11
addons/limboai/             # HSM y behavior trees (MIT)
assets/                     # Arte placeholder y audio CC0
docs/                       # Guías y ADRs
resources/                  # Datos de personaje, objeto, lore y sector
scenes/                     # Player, sectores, juego y UI
scripts/                    # Componentes, autoloads, UI y entorno
tests/                      # Runner headless y smoke tests
tools/                      # Validación, exportación, rendimiento y generadores de audio
```

La guía completa de desarrollo está en
[`README-completo.pt-BR.md`](README-completo.pt-BR.md) (en portugués).

## Validación

```bash
# Gate completo: importación, boot, runner y smoke tests (falla con ERROR/WARNING)
GODOT_BIN=/ruta/a/godot tools/validate.sh
```

## Exportación

```bash
GODOT_BIN=/ruta/a/godot tools/export_release.sh
```

El script monta un staging limpio, elimina el addon de desarrollo y valida el
binario exportado. Salida en `build/linux/`.

Para Windows o macOS, añade el preset en **Proyecto → Exportar**, instala las
plantillas de Godot 4.8 y exporta normalmente. El proyecto funciona en los tres
sistemas; solo la lista de presets viene con Linux por defecto.

## Localización

`translations/strings.csv` es la fuente de verdad. Las columnas son los locales;
todo `text` y prompt de interacción en las escenas usa una clave. Para añadir un
idioma o editar un texto, sigue `docs/guides/localizacao.md` y reimporta los
recursos de traducción.

## Accesibilidad

- Escala de texto de 100% a 150%, guardada en `user://settings.cfg`.
- Reasignación de teclado y mando de las acciones principales.
- La reducción de movimiento desactiva el bob y el shake de la cámara.
- Los subtítulos de narración de lore y los de sonidos no verbales son opciones separadas.
- Vibración opcional; sin mando conectado, no hace nada.

## Licencia y créditos

- **Código:** MIT — ver [`LICENSE`](LICENSE).
- **Audio placeholder:** CC0 1.0 — ver [`assets/audio/CREDITS.md`](assets/audio/CREDITS.md).
- **LimboAI:** MIT — ver [`addons/limboai/LICENSE.md`](addons/limboai/LICENSE.md).
- **Godot Engine:** MIT.

Reemplaza los placeholders por tus assets y conserva los avisos de terceros al
distribuir un juego derivado.

## Limitaciones conocidas

- Arte graybox, audio CC0 sintetizado y narrativa de demostración; no es contenido final.
- Sin combate, enemigos, HP, daño ni respawn por diseño.
- Solo el preset de exportación Linux/X11 está configurado.
- El momento firma y los sectores de la demo son contenido de ejemplo, para
  reemplazar o eliminar al derivar tu proyecto.

## Feedback

Usa los comentarios de la página de itch.io o el issue tracker del repositorio.
Los reportes con versión de Godot, sistema y salida de `tools/validate.sh` ayudan
más.
