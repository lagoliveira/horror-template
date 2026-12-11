# Feature 01 — Menu de Opções e Preferências (S1-08)

> **Data:** 2026-12-09
> **Responsável:** UI Programmer + Godot Specialist (execução no agente principal)
> **Status:** Concluído e validado

## 1. Objetivo

Substituir o placeholder de opções por um painel funcional, com preferências
persistentes entre sessões e aplicação imediata em áudio e câmera.

## 2. Escopo entregue

| Preferência | Faixa | Onde é aplicada |
|---|---|---|
| Volume geral (`Master`) | 0–100% | `AudioServer` |
| Música | 0–100% | bus `Music` |
| Efeitos | 0–100% | bus `SFX` |
| Interface | 0–100% | bus `UI` |
| Ambiência | 0–100% | bus `Ambience` |
| Sensibilidade do look | 25–300% | câmera (mouse e analógico) |
| Inverter eixo Y | ligado/desligado | câmera |
| Campo de visão | 60–100° | câmera |

Extras: botão **Restaurar padrões**, gravação automática ao fechar/sair e o
mesmo painel no menu principal e na pausa.

## 3. Arquitetura

- **`SettingsManager`** (autoload): estado + `ConfigFile` em
  `user://settings.cfg`; volumes são multiplicadores lineares sobre o layout;
  0% usa mute real.
- **`scenes/ui/options_menu.tscn` + `scripts/ui/options_menu.gd`**: painel
  reutilizável; controles construídos em runtime; `open()`/`close()` e sinal
  `closed`; `process_mode = ALWAYS`.
- **`camera_component.gd`**: resolve o manager uma vez em `on_initialized()` e lê
  sensibilidade, inversão e FOV por frame. O zoom acompanha o FOV base.
- **`main_menu.gd` / `pause_menu.gd`**: publicam a intenção de abrir e restauram
  o foco ao fechar.
- **ADR-0008** registra a decisão e a exceção justificada ao ADR-0003.

## 4. Persistência e segurança

- Arquivo ausente/corrompido mantém os padrões.
- Valores são saneados nos limites ao carregar e ao definir.
- Bus inexistente é ignorado sem erro.
- O teste salva e restaura o snapshot do jogador para não contaminar sessões.

## 5. Testes

Novo `tests/settings_smoke.gd`, integrado ao `tools/validate.sh`:

- Limites de sensibilidade e FOV; sinal `changed`.
- Volume 50% = -6 dB sobre o layout; 0% = mute; restauração reativa o bus.
- Persistência: grava, altera memória e recarrega do arquivo.
- Reset de padrões.
- Cena de opções: 8 controles, abre/fecha e emite `closed`.

`tests/ui_smoke.gd` também abre/fecha o painel no menu e na pausa antes de
continuar o fluxo, garantindo que a integração não prende o jogo.

## 6. Resultados

| Verificação | Resultado |
|---|---|
| `tools/validate.sh` | OK — 7 etapas, sem `ERROR`/`WARNING` |
| `settings_smoke.gd` | OK |
| `ui_smoke.gd` (menu/pausa + opções) | OK |
| `runner.gd` | 99 passaram, 0 falharam |
| `perf_check.sh --headless` | 14 OK |
| `perf_check.sh --windowed` | 23 OK |
| `tools/export_release.sh` | OK — boot + release smoke |

## 7. Arquivos

**Novos:**
- `scripts/autoload/settings_manager.gd`
- `scripts/ui/options_menu.gd`
- `scenes/ui/options_menu.tscn`
- `tests/settings_smoke.gd`
- `docs/architecture/adr-0008-preferencias-e-opcoes.md`
- `production/reports/feature-01-options.md` (este arquivo)

**Alterados:**
- `project.godot` (autoload `SettingsManager`)
- `scenes/ui/main_menu.tscn`, `scenes/ui/pause_menu.tscn`
- `scripts/ui/main_menu.gd`, `scripts/ui/pause_menu.gd`
- `scripts/components/camera/camera_component.gd`
- `tests/ui_smoke.gd`, `tests/README.md`, `tools/validate.sh`
- `README.md`, `docs/architecture/adr-0003-fronteiras-dos-autoloads.md`
- `production/sprints/sprint-01.md`
