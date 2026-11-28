# Trabajo final: E6 Reentrancy + C1 Missing UTxO authentication

Intro a la Programación y Análisis de Smart Contracts, DC UBA, 2º cuatrimestre 2026.

- **E6 · Reentrancy** (Ethereum): un vault simplificado a partir del caso real de Libertify (2023).
- **C1 · Missing UTxO authentication** (Cardano): un validator que confía en un UTxO de oráculo
  sin verificar su origen.

El informe está en `docs/informe.md`.

## Correrlo

Con la imagen del curso (`curso-sc`), desde la raíz de este repo:

```bash
podman run -it --rm -u root -v "$PWD":/curso:z curso-sc:amd64

cd /curso/ethereum && forge test -vv
cd /curso/cardano  && aiken check
```

Las salidas de `ethereum/salidas/` se regeneran con `cd /curso/ethereum && bash salidas/generar.sh`.
Cada archivo empieza con el comando exacto que lo produjo.

## Estructura

| Carpeta | Qué hay |
|---|---|
| `ethereum/src/` | Los contratos: la versión vulnerable y la arreglada |
| `ethereum/test/` | Los PoCs y los contratos atacantes |
| `ethereum/salidas/` | Salidas reales de Slither y de `forge test --gas-report` |
| `cardano/validators/` | Los validators y la minting policy, con sus tests |
| `cardano/salidas/` | Salidas reales de `aiken check` (ExUnits, property tests) |
| `referencia/` | Código de terceros usado como fuente (no se compila) |
| `docs/` | Informe y presentación |
