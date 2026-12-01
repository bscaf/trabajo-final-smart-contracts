#!/usr/bin/env bash
# Corre la propiedad de sale_vulnerable SIN la marca `fail`, para ver el contraejemplo.
#
# En el repo la propiedad está marcada `fail` (pasa si TODOS los casos fallan, o sea, si el
# ataque se aprueba siempre), para que `aiken check` quede en verde. Este script la corre sin
# la marca sobre una copia temporal de cardano/: el repo no se toca.
#
# Se corre DENTRO de la imagen del curso (es el comando de la demo del property test):
#   cd /curso/cardano && bash outputs/counterexample.sh
# generate.sh lo usa para producir outputs/prop-vulnerable.txt.
set -u
cd "$(dirname "$0")/.."

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
cp -r . "$TMP/cardano"

FILE="$TMP/cardano/validators/sale_vulnerable.ak"
sed -i 's/(a via attack()) fail {/(a via attack()) {/' "$FILE"
if grep -q '(a via attack()) fail {' "$FILE" || ! grep -q '(a via attack()) {' "$FILE"; then
    echo "No se pudo quitar la marca \`fail\`: ¿cambió la firma del test?" >&2
    exit 2
fi

echo "# Copia temporal de cardano/, con la marca \`fail\` quitada:"
echo "#   sed -i 's/(a via attack()) fail {/(a via attack()) {/' validators/sale_vulnerable.ak"
echo
echo "\$ aiken check -m \"sale_vulnerable.{prop_}\" --seed=42"
echo
cd "$TMP/cardano" && aiken check -m "sale_vulnerable.{prop_}" --seed=42
