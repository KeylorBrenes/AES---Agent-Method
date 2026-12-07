#!/usr/bin/env bash
# 2.6.0: the feature map, controls by layer, rules that make mistakes impossible, property-based tests.
set -uo pipefail
wt=$1
cd "$wt" || exit 0
if [[ ! -f docs/feature-map.md && -f docs/aes/templates/feature-map.md ]]; then
  # In the project's language (AES_LANG, given by aes-update.sh): the map is the project's document.
  if [[ ${AES_LANG:-en} == es ]]; then
    cat > docs/feature-map.md <<'MD'
# Mapa de funcionalidades — [nombre del proyecto]

Lo que el usuario puede hacer en el producto, **como el usuario lo llama** (AES 03 §6). Es el vocabulario común de los agentes y del humano: una historia, una prueba manual o un reporte de defecto dice «la pantalla de inicio de sesión» o «el filtro de tareas», y este mapa dice dónde vive y qué lo protege. El orquestador lo crea en la incepción y lo actualiza en cada cierre, a partir de los criterios del elemento.

| Funcionalidad (palabras del usuario) | Dónde (pantalla, ruta, comando) | Entregada por | Regresión (etiquetas o verificaciones) | Notas |
|---|---|---|---|---|
| [p. ej. Iniciar sesión con usuario y contraseña] | [`/login`, `POST /api/sessions`] | [US-002] | [`@US-002`, `specs/US-002/AC-03.verify`] | [p. ej. bloqueo de N s tras 5 fallos] |

## Reglas
- Una fila por cada cosa que el usuario puede hacer, no por componente ni por endpoint.
- Una funcionalidad que un elemento cambia conserva su fila: se actualiza «Dónde», se agrega el elemento a «Entregada por» y se mantiene su regresión.
- Una funcionalidad eliminada sale del mapa en el mismo cierre que la elimina.
- QA y el verificador parten de aquí para saber qué toca un elemento y qué podría romper.
MD
  else
    cp docs/aes/templates/feature-map.md docs/feature-map.md
  fi
  echo "ok|docs/feature-map.md created from the template (03 §6)"
  echo "todo|fill the feature map with the features already delivered (the user's words, where, regression)|the orchestrator, in this PR or the next close"
fi
if [[ -f docs/agent-failure-log.md ]]; then
  bash .claude/scripts/aes-note.sh stats 2>/dev/null || true
fi
echo "todo|turn the level-1 principles that can be rules into the stack's linters (boundaries between layers, banned APIs), and choose the property-based testing tool (10 §7, 05 §3.1)|a CH with the aes-stack skill's recipes"
exit 0
