#!/usr/bin/env bash
# Regenera las salidas de esta carpeta. Cada archivo empieza con el comando que lo produjo.
#
# Se corre DENTRO de la imagen del curso, desde la raíz del repo:
#   podman run -it --rm -u root -v "$PWD":/curso:z curso-sc:amd64
#   cd /curso/cardano && bash outputs/generate.sh
#
# `aiken check` imprime la tabla legible solo si stdout es una terminal; redirigido a un
# archivo imprime JSON (y si no compila, no muestra el error). Por eso cada comando
# corre dentro de `script`, que le da una terminal, y después se le sacan los colores.
# Los property tests usan una semilla fija para que la salida sea reproducible.
set -u
cd "$(dirname "$0")/.."

SEED=42

# Imprime "$ comando", una línea en blanco y la salida del comando (en una terminal).
tty_run() {
    echo "\$ $*"; echo
    script -qec "$*" /dev/null 2>&1 | sed 's/\x1b\[[0-9;]*m//g; s/\r//g'
}

run() {
    local out="outputs/$1"; shift
    tty_run "$@" > "$out"
    echo "-> $out"
}

run aiken-check.txt aiken check --seed=$SEED

# Costo del fix: la misma tx legítima (un `const`) en los dos validators. Sin traces
# (--trace-level silent), como se compila para la cadena: los `?` y los mensajes de
# `expect` también consumen ExUnits.
run cost.txt aiken check -m cost_ --trace-level silent

# Punto 6, "antes": la misma propiedad contra el vulnerable, SIN la marca `fail`, para
# ver el contraejemplo. Se corre sobre una copia temporal; el repo no se toca.
TMP=$(mktemp -d)
cp -r . "$TMP/cardano"
sed -i 's/(a via attack()) fail {/(a via attack()) {/' "$TMP/cardano/validators/sale_vulnerable.ak"
{
    echo "# Corrido sobre una copia temporal de cardano/, con la marca \`fail\` quitada:"
    echo "#   sed -i 's/(a via attack()) fail {/(a via attack()) {/' validators/sale_vulnerable.ak"
    echo
    (cd "$TMP/cardano" && tty_run aiken check -m "sale_vulnerable.{prop_}" --seed=$SEED)
} > outputs/prop-vulnerable.txt
echo "-> outputs/prop-vulnerable.txt"
rm -rf "$TMP"

# Punto 6, "después": la propiedad contra el fixed.
run prop-fixed.txt aiken check -m "sale_fixed.{prop_}" --seed=$SEED
