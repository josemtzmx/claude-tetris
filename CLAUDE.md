# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Proyecto

Tetris en JavaScript vanilla con Canvas 2D. Sin dependencias, `package.json`, build, linter ni tests: se edita y se recarga el navegador.

```bash
open index.html                # directo (macOS)
python3 -m http.server 8000    # o servidor local en http://localhost:8000
```

Los textos de la interfaz (salvo las etiquetas del panel: SCORE, LINES…) y el README están en español; los identificadores y comentarios de `game.js`, en inglés.

## Arquitectura

Toda la lógica está en `game.js`, un script clásico (no módulo) con el estado en variables `let` globales que `init()` reinicia por completo. Cualquier estado nuevo debe inicializarse ahí, porque el botón de reinicio solo llama a `init()`.

- **Un mismo índice 1–7 identifica la pieza en todas partes**: posición en `PIECES`, valor de las celdas dentro de cada matriz, posición en `COLORS` y valor guardado en `board` (`0` = vacía). Añadir o reordenar piezas exige mantenerlos alineados y ajustar el `7` literal de `randomPiece()`.
- **Dos vías modifican la partida**: la gravedad en `loop()` y el handler de `keydown`. Ambas validan con `collide()` y fijan la pieza con `lockPiece()` → `merge()` → `clearLines()` → `spawn()`; `spawn()` llama a `endGame()` si la pieza nueva ya colisiona. Por tanto, `endGame()` puede ejecutarse dentro de un frame de `loop()`, que después programa el siguiente.
- **Ciclo de animación**: `animId` guarda el frame pendiente; pausa, fin y reinicio lo cancelan. Al reanudar hay que restablecer `lastTime` para que el tiempo en pausa no cuente como caída.
- **Renderizado**: `draw()` redibuja el tablero entero en cada frame. La vista previa (`drawNext()`) solo se redibuja en `spawn()`, y los marcadores del DOM solo con `updateHUD()`, que hay que llamar tras cambiar puntuación, líneas o nivel.
- **Overlay compartido**: PAUSA y GAME OVER usan el mismo `#overlay`, cambiando los textos y la clase `hidden`.

## Valores acoplados

- `COLS`, `ROWS` y `BLOCK` deben coincidir con `width`/`height` de `<canvas id="board">` en `index.html` (`COLS × BLOCK` por `ROWS × BLOCK`).
- `#next-canvas` (120 × 120) equivale a 4 × 4 celdas de `NB = 30`, definido en `drawNext()`.
- La velocidad inicial (`1000`) está tanto en `init()` como en la fórmula de `clearLines()`.
- Los controles están documentados en el panel de `index.html` y en el README; actualiza ambos si cambian las teclas.

## Automatización en GitHub

Ambos workflows usan el secreto `CLAUDE_CODE_OAUTH_TOKEN`. El flujo es: issue → diagnóstico → comentario con `@claude` → rama → PR.

- `issue-triage.yml`: al crear o editar una issue de un colaborador, Claude la analiza con herramientas de solo lectura y devuelve JSON. `.github/scripts/publicar-diagnostico.sh` asigna las labels y crea o actualiza un único comentario. Su primera línea oculta registra las labels que puso el bot, para no retirar las manuales.
- `claude.yml`: programa la solución cuando un comentario o una revisión menciona `@claude`. Crear una issue con `@claude` no lo activa.

Al implementar una issue, toma como punto de partida su comentario "Diagnóstico", comprueba en el código lo que afirma e incluye `Closes #N` en la descripción del PR.

Las labels permitidas están en el `--json-schema` de `issue-triage.yml`; las de prioridad (`prioridad: alta|media|baja`) las compone el script. Deben existir en el repositorio.
