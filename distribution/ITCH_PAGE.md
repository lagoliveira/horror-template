# Horror Template — Godot 4.8 First-Person Horror Starter

**A component-driven starter for atmospheric first-person horror in Godot 4.8.**
Exploration, items, lore, sectors, endings and a full UI flow — no combat, no HP,
no jump-scare framework. Built to be forked, not played as a finished game.

> **This is a development template.** The bundled demo uses graybox art and CC0
> placeholder audio. The architecture, UI, accessibility, localization, tests
> and export pipeline are implemented and validated; the content is yours to
> replace.

---

## What is inside

- **Component-based player**: camera, movement, interaction, items, flashlight, audio and input as isolated, testable components.
- **Deterministic hierarchical state machine** powered by LimboAI 1.8.1.
- **Game autoloads** for events, items, session state, audio and settings.
- **Data-driven content**: character, movement, sector, item and lore resources.
- **Environment triggers**: sector gates, pickups, narrative death and endings.
- **Complete UI flow**: main menu, HUD, pause, lore reader, game over and ending screens.
- **Two-sector demo** with a "signature moment" reaction (door, light, ambience and a two-beat sound cue).
- **Accessibility**: text scale, keyboard/gamepad remapping, reduced motion, lore subtitles, non-verbal sound captions and optional gamepad haptics.
- **Localization**: Portuguese (BR), English and Spanish, switchable at runtime.
- **Headless tests and CI**: a single gate fails on any `ERROR` or `WARNING`.
- **Linux/X11 export pipeline** with a clean staging that strips development tools.

## Requirements

- **Godot 4.8-stable** (Forward+, Jolt Physics).
- **Linux, Windows or macOS** to open the project.
- LimboAI 1.8.1 is bundled; no extra download.
- Only the **Linux/X11 export preset** is included. Windows and macOS exports need their own preset and Godot export templates.

## How to use

1. Download the zip and extract it.
2. Open Godot 4.8 → **Import** → select `project.godot` → **Import & Edit**.
3. Press **F5** to play the demo.
4. Read `README.md` for the structure and the full guide in `docs/`.

The first open imports assets and may take a moment.

## Controls

`WASD` move · mouse look · `Shift` run · `E` interact · `F` flashlight · `T`
status · right mouse zoom · `Esc` pause. Gamepad supported, with remapping in
the options menu.

## What it is not

- Not a finished game, art pack or audio pack.
- No combat, enemies, HP, damage or respawn by design.
- Not a plug-and-play commercial template: expect to replace demo content,
  rebalance the mix and add your own sectors.

## License

- **Code:** MIT.
- **Placeholder audio:** CC0 1.0.
- **LimboAI:** MIT (license included).
- **Godot Engine:** MIT.

## Feedback

Questions, bugs and derivation notes are welcome in the comments. Include your
Godot version, OS and the output of `tools/validate.sh` when reporting a
problem.

---

## Português (BR)

**Template de horror atmosférico em primeira pessoa para Godot 4.8.**
Exploração, itens, lore, setores, endings e fluxo completo de UI — sem combate,
sem HP e sem framework de susto. Feito para derivar, não para jogar como jogo
finalizado.

> **Este é um template de desenvolvimento.** A demo usa graybox e áudio
> placeholder CC0. Arquitetura, UI, acessibilidade, localização, testes e
> pipeline de export estão implementados e validados; o conteúdo é seu para
> substituir.

**Inclui:** personagem por componentes, HSM determinística com LimboAI 1.8.1,
autoloads de jogo, resources de dados, gatilhos de ambiente, UI completa, demo de
dois setores com momento assinatura, acessibilidade (escala de texto,
remapeamento, redução de movimento, legendas de lore e de sons, vibração
opcional), localização pt-BR/en/es, testes headless e pipeline de export
Linux/X11.

**Requisitos:** Godot 4.8-stable; Linux, Windows ou macOS. Só o preset Linux/X11
vem configurado.

**Como usar:** baixe o zip, extraia, abra `project.godot` no Godot 4.8 e pressione
F5. O guia completo está em `README-completo.pt-BR.md` e em `docs/`.

**Licença:** código MIT; áudio placeholder CC0 1.0; LimboAI MIT.

---

## Español

**Plantilla de terror atmosférico en primera persona para Godot 4.8.**
Exploración, objetos, lore, sectores, endings y flujo completo de UI — sin
combate, sin HP y sin framework de sustos. Pensada para derivar, no para jugar
como juego terminado.

> **Esta es una plantilla de desarrollo.** La demo usa graybox y audio
> placeholder CC0. La arquitectura, la UI, la accesibilidad, la localización, las
> pruebas y el pipeline de exportación están implementados y validados; el
> contenido es tuyo para reemplazar.

**Incluye:** personaje por componentes, HSM determinista con LimboAI 1.8.1,
autoloads de juego, resources de datos, disparadores de entorno, UI completa,
demo de dos sectores con momento firma, accesibilidad (escala de texto,
reasignación, reducción de movimiento, subtítulos de lore y de sonidos,
vibración opcional), localización pt-BR/en/es, pruebas headless y pipeline de
exportación Linux/X11.

**Requisitos:** Godot 4.8-stable; Linux, Windows o macOS. Solo el preset
Linux/X11 viene configurado.

**Cómo usar:** descarga el zip, extráelo, abre `project.godot` en Godot 4.8 y
pulsa F5. La guía completa está en `README-completo.pt-BR.md` y en `docs/`.

**Licencia:** código MIT; audio placeholder CC0 1.0; LimboAI MIT.
