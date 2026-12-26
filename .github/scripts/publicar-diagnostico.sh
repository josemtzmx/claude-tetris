#!/usr/bin/env bash
# Publica el diagnóstico de una issue (un único comentario, que se actualiza) y sus labels.
# Variables: DIAGNOSTICO (JSON del análisis), GH_REPO, ISSUE_NUMBER y GH_TOKEN.
set -euo pipefail

MARCA='<!-- issue-triage '
API="repos/$GH_REPO/issues/$ISSUE_NUMBER"

if ! jq -e 'type == "object" and (.labels | length > 0) and .prioridad and .resumen' \
    <<<"${DIAGNOSTICO:-}" >/dev/null 2>&1; then
  echo "::error::Claude no devolvió un diagnóstico válido; la issue no se ha modificado."
  exit 1
fi

# Comentario anterior del bot, si existe
anterior=$(gh api --paginate "$API/comments?per_page=100" | jq -s --arg m "$MARCA" '
  add // [] | map(select(.user.login == "github-actions[bot]" and (.body | startswith($m)))) | first // {}')
comentario_id=$(jq -r '.id // empty' <<<"$anterior")

# La primera línea del comentario guarda las labels que puso el bot. Las demás son manuales.
propias_antes=$(jq -c --arg m "$MARCA" '
  (.body // "") | split("\n")[0] // "" | rtrimstr("\r") | ltrimstr($m) | rtrimstr(" -->")
  | (fromjson? // [])' <<<"$anterior")
actuales=$(gh api "$API" | jq -c '[.labels[].name]')
nuevas=$(jq -c '(.labels + ["prioridad: " + .prioridad]) | unique' <<<"$DIAGNOSTICO")
propias=$(jq -nc --argjson n "$nuevas" --argjson a "$actuales" --argjson p "$propias_antes" \
  '$n - ($a - $p)')

cuerpo=$(jq -r --arg m "$MARCA" --arg propias "$propias" '
  def lista(marca): map(marca + .) | join("\n");
  [
    $m + $propias + " -->",
    "## Diagnóstico",
    .resumen,
    "**Prioridad:** " + .prioridad,
    (if (.duplicado_de // 0) > 0 then "**Posible duplicado de:** #\(.duplicado_de)" else empty end),
    "### Causa probable",
    .causa_probable,
    (if (.archivos_afectados | length) > 0 then
      "### Archivos afectados", (.archivos_afectados | map("- `\(.ruta)`: \(.motivo)") | join("\n"))
    else empty end),
    (if (.solucion_propuesta | length) > 0 then
      "### Solución propuesta", (.solucion_propuesta | lista("1. "))
    else empty end),
    (if (.criterios_aceptacion | length) > 0 then
      "### Criterios de aceptación", (.criterios_aceptacion | lista("- [ ] "))
    else empty end),
    (if (.preguntas_pendientes | length) > 0 then
      "### Preguntas pendientes", (.preguntas_pendientes | lista("- "))
    else empty end),
    "---",
    "Análisis automático; se actualiza al editar la issue. Para programar la solución, comenta `@claude implementa la solución`."
  ] | join("\n\n")' <<<"$DIAGNOSTICO")

if [[ -n "$comentario_id" ]]; then
  jq -n --arg body "$cuerpo" '{body: $body}' |
    gh api -X PATCH "repos/$GH_REPO/issues/comments/$comentario_id" --input - >/dev/null
else
  jq -n --arg body "$cuerpo" '{body: $body}' |
    gh api -X POST "$API/comments" --input - >/dev/null
fi

jq -n --argjson labels "$nuevas" '{labels: $labels}' |
  gh api -X POST "$API/labels" --input - >/dev/null

# Retira solo labels que puso el bot y que ya no corresponden
jq -nr --argjson p "$propias_antes" --argjson n "$nuevas" --argjson a "$actuales" \
  '($p - $n)[] | select(IN($a[])) | @uri' |
  while IFS= read -r label; do
    gh api -X DELETE "$API/labels/$label" </dev/null >/dev/null
  done

echo "Diagnóstico publicado en la issue #$ISSUE_NUMBER con labels: $nuevas"
