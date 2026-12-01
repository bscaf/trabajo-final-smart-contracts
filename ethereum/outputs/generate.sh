#!/usr/bin/env bash
# Regenera las salidas de esta carpeta. Cada archivo empieza con el comando que lo produjo.
#
# Se corre DENTRO de la imagen del curso, desde la raíz del repo:
#   podman run -it --rm -u root -v "$PWD":/curso:z curso-sc:amd64
#   cd /curso/ethereum && bash outputs/generate.sh
set -u
cd "$(dirname "$0")/.."

run() {
    local out="outputs/$1"; shift
    { echo "\$ $*"; echo; "$@" 2>&1; } > "$out"
    echo "-> $out"
}

run forge-test.txt         forge test -vv
run poc-vulnerable.txt     forge test --match-path test/LibertifyVault.t.sol --match-test test_Exploit -vvvv
run poc-fixed.txt          forge test --match-path test/LibertifyVaultFixed.t.sol --match-test test_Exploit -vvvv
run slither-vulnerable.txt slither src/LibertifyVault.sol
run slither-fixed.txt      slither src/LibertifyVaultFixed.sol
# El fix alternativo sin lock (no es el elegido): para la discusión de Slither del informe.
run slither-reordered.txt  slither src/LibertifyVaultReordered.sol
# Severidad (Impact) de cada detector: la salida de arriba no la imprime.
# (Con un pipe, `run` no puede mostrar el comando con sus comillas: se escribe a mano.)
DETECTORS='Check|reentrancy|incorrect-equality|low-level-calls'
{ echo "\$ slither --list-detectors | grep -E '$DETECTORS'"; echo; slither --list-detectors 2>&1 | grep -E "$DETECTORS"; } > outputs/slither-detectors.txt
echo "-> outputs/slither-detectors.txt"
run gas-report.txt         forge test --gas-report
# Warnings del compilador sobre transient storage (código 2394). Foundry lo ignora por
# defecto; --ignored-error-codes reemplaza esa lista (dejamos solo 1878, licencia) para
# que se vea. --force recompila todo.
run build-warnings.txt     forge build --force --ignored-error-codes 1878
