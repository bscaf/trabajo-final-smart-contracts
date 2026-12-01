# Guion de la presentación (~10 min)

Antes de empezar, con dos ventanas abiertas (el PDF y una terminal):

```bash
podman run -it --rm -u root -v "$PWD":/curso:z curso-sc:amd64   # desde la raíz del repo
cd /curso/ethereum && forge build      # precalienta: así la demo no espera a compilar
cd /curso/cardano && aiken check       # ídem
```

Cada slide con un recuadro amarillo corta a la terminal con ese comando: los de `forge` y
`slither` se corren en `/curso/ethereum`, los de `aiken` en `/curso/cardano`.

## E6 · Reentrancy (5 min)

| # | Slide | Tiempo | Qué decir |
|---|---|---|---|
| 2 | Qué es | 0:40 | Llamar = ceder el control. Clásico: `withdraw`. Lo nuestro es una variante: mezclar un dato de antes con uno de después. |
| 3 | Libertify | 0:50 | Vault de shares. El swap pasa por 1inch, que llama a un executor que elige el usuario. Las tres líneas: foto de `nav`, llamada, lectura de `totalSupply`. Números del PoC. |
| 4 | Audit | 0:15 | Chiste rápido: re-audit de Hacken del vault con fecha 6/7, ataque el 11/7. (Si preguntan: la timeline del audit dice 01/03 – 14/07, o sea que siguió hasta tres días después del ataque.) |
| 5 | Figura | 0:50 | Recorrer las flechas de arriba abajo. Lo importante: el de adentro corre completo en la franja roja; el de afuera divide una supply nueva por una nav vieja. |
| 6 | Test + **demo** | 0:50 | En la traza, mostrar el `deposit` anidado dentro de `swap`. El test pasa: el atacante pone 200 y se lleva 225. |
| 7 | Fix + **demo** | 0:40 | CEI no se puede (las shares dependen de `returnAmount`). Lock en transient: +345 gas. Revierte con `ReentrantCall`. Qué prohíbe. |
| 8 | Slither (demo solo si sobra tiempo) | 0:40 | "Detecta otra cosa": `reentrancy-benign`, Low, y sigue igual con el fix. Por qué no dispara `reentrancy-eth`: `nav` sale del saldo, no de una variable de estado. Y al revés: la versión reordenada (lee `supply` antes del swap, no es explotable) sí dispara `reentrancy-eth` (High). Si preguntan por el fuzz (`testFuzz_Exploit_AlwaysProfits`): repite nuestro ataque con 256 montos al azar; muestra que no es un caso afortunado, pero no descubre nada (varía los montos, no el ataque). |
| 9 | Cardano | 0:30 | No hay ejecución intercalada: el validator ve la tx ya armada. |

## C1 · Missing UTxO authentication (5 min)

| # | Slide | Tiempo | Qué decir |
|---|---|---|---|
| 10 | Qué es | 0:50 | Cualquiera crea UTxOs donde quiera; quien arma la tx elige cuáles. El script controla quién saca, no quién pone. |
| 11 | Figura | 0:50 | Tres tx crean UTxOs, ninguna ejecuta scripts. Solo corre el validator de la venta. El plantado es indistinguible por dirección. 2 ADA por 1.000 ADA. |
| 12 | Test + **demo** | 0:40 | Forma Clase 9: la tx es un dato; que el test pase es la prueba. El `!with_real` muestra que lo único que cambia es el precio. |
| 13 | Fix + **demo** | 0:50 | El NFT: el policy id es el hash del script, un "ORACLE" ajeno es otro token. One-shot: una sola tx en la historia. En la terminal: el trace "ningún reference input tiene el NFT del oráculo" y el costo (+24 % mem). |
| 14 | Property + **demo** | 0:40 | Primer comando: los dos dan PASS. El vulnerable pasa porque está marcado `fail` (los 100 casos aprobaron el ataque); el fixed, porque los 100 lo rechazan. Segundo comando: `counterexample.sh` corre la propiedad del vulnerable sin `fail` sobre una copia (el repo no se toca) y aparece `FAIL` con el contraejemplo `(0, None)`. El fuzzer encuentra el contraejemplo, no la pregunta. |
| 15 | Ethereum | 0:30 | El storage solo lo escribe su contrato. El mismo error de fondo: confiar en una fuente que elige quien llama. |
| 16 | Resumen | 0:20 | Una línea por fila. |

## Si algo falla en vivo

Las mismas salidas están en `ethereum/outputs/` y `cardano/outputs/`: `poc-vulnerable.txt`,
`poc-fixed.txt`, `slither-*.txt`, `aiken-check.txt`, `cost.txt`, `prop-*.txt`.
