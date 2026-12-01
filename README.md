# Trabajo final: E6 Reentrancy + C1 Missing UTxO authentication

Intro a la Programación y Análisis de Smart Contracts, DC UBA, 2º cuatrimestre 2026.

- **E6 · Reentrancy** (Ethereum): un vault simplificado a partir del caso real de Libertify (2023).
- **C1 · Missing UTxO authentication** (Cardano): una venta de tokens a precio de oráculo que
  acepta cualquier UTxO en la dirección del oráculo, sin verificar quién lo creó. El fix exige el
  NFT del oráculo, acuñado por una one-shot policy.

## Correrlo

Con la imagen del curso (`curso-sc`), desde la raíz de este repo:

```bash
podman run -it --rm -u root -v "$PWD":/curso:z curso-sc:amd64

cd /curso/ethereum && forge test -vv
cd /curso/cardano  && aiken check
```

Las salidas se regeneran con `cd /curso/ethereum && bash outputs/generate.sh` y
`cd /curso/cardano && bash outputs/generate.sh`. Cada archivo empieza con el comando exacto que
lo produjo.

## Estructura

| Carpeta | Qué hay |
|---|---|
| `ethereum/src/` | Los contratos: la versión vulnerable, la arreglada (con lock) y una alternativa sin lock que solo se usa para discutir Slither |
| `ethereum/test/` | Los PoCs (también con fuzz), los contratos atacantes y el setup común (`utils/`) |
| `ethereum/outputs/` | Salidas reales de `forge test`, Slither y `forge test --gas-report` |
| `cardano/validators/` | La venta vulnerable y la arreglada, y la minting policy del NFT, con sus tests |
| `cardano/lib/` | Los tipos compartidos (datums) y `fixtures.ak`, los UTxOs y las tx de los tests |
| `cardano/outputs/` | Salidas reales de `aiken check` (ExUnits, property tests); `counterexample.sh` muestra el contraejemplo del vulnerable |
| `informe/` | El informe en LaTeX (`make`); las figuras TikZ están en `fig-*.tex` |
| `presentacion/` | Slides en Beamer (`make`) y `guion.md` (tiempos y qué correr en vivo) |
