// oraculo_nft.ak: one-shot minting policy del NFT del oráculo.
//
// Un token nativo se identifica por (policy id, nombre), y el policy id es el hash
// del script de esta policy. Cualquiera puede escribir otra policy que acuñe un
// "ORACULO", pero va a tener otro hash, así que es otro token. Con ESTE policy id
// solo se acuña si este script aprueba.
//
// Por qué es único: la policy está parametrizada por un OutputReference (la
// "semilla") y solo aprueba en la tx que gasta ese UTxO. Un UTxO se gasta una sola
// vez, así que hay una sola tx en la historia de la cadena en la que esta policy
// puede aprobar, y en ella exige acuñar exactamente 1. Cambiar la semilla cambia
// el código, y con él el policy id: es otra policy.
//
// El operador elige como semilla un UTxO propio, y en esa misma tx manda el NFT a
// la dirección del oráculo junto con el primer precio.
//
// No permite quemar: quemar también pasa por esta policy, y la semilla ya no existe.

use aiken/collection/dict
use aiken/collection/list
use cardano/address
use cardano/assets.{PolicyId}
use cardano/transaction.{OutputReference, Transaction}
use tipos.{nft_oraculo}

pub fn puede_acunar(
  semilla: OutputReference,
  policy_id: PolicyId,
  tx: Transaction,
) -> Bool {
  let gasta_semilla =
    list.any(tx.inputs, fn(i) { i.output_reference == semilla })
  // Todo lo que la tx acuña o quema con ESTE policy id.
  when tx.mint |> assets.tokens(policy_id) |> dict.to_pairs is {
    [Pair(nombre, cantidad)] ->
      gasta_semilla && nombre == nft_oraculo && cantidad == 1
    _ -> False
  }
}

validator oraculo_nft(semilla: OutputReference) {
  mint(_redeemer: Data, policy_id: PolicyId, self: Transaction) {
    puede_acunar(semilla, policy_id, self)
  }

  else(_) {
    fail
  }
}

// ---------------------------------------------------------------------------
// Helpers de test
// ---------------------------------------------------------------------------

/// En la cadena sería el hash de este script con la semilla aplicada.
const nft_policy: PolicyId = #"0f0f"

const semilla: OutputReference =
  OutputReference {
    transaction_id: #"000000000000000000000000000000000000000000000000000000000000005e",
    output_index: 0,
  }

const otro_utxo: OutputReference =
  OutputReference {
    transaction_id: #"0000000000000000000000000000000000000000000000000000000000000bad",
    output_index: 0,
  }

/// Una tx que gasta `gasta` y acuña `cantidad` tokens `nombre` de nft_policy.
fn tx_mint(
  gasta: OutputReference,
  nombre: ByteArray,
  cantidad: Int,
) -> Transaction {
  Transaction {
    ..transaction.placeholder,
    inputs: [
      transaction.Input {
        output_reference: gasta,
        output: transaction.Output {
          address: address.from_verification_key(#"0e0e"),
          value: assets.from_lovelace(5_000_000),
          datum: transaction.NoDatum,
          reference_script: None,
        },
      },
    ],
    mint: assets.from_asset(nft_policy, nombre, cantidad),
  }
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

test acunar_gastando_la_semilla_se_aprueba() {
  puede_acunar(semilla, nft_policy, tx_mint(semilla, nft_oraculo, 1))
}

/// El ataque: acuñar un segundo NFT con el mismo policy id, en otra tx.
test acunar_sin_la_semilla_se_rechaza() {
  !puede_acunar(semilla, nft_policy, tx_mint(otro_utxo, nft_oraculo, 1))
}

/// Aun en la tx de la semilla, no se puede acuñar más de uno.
test acunar_dos_se_rechaza() {
  !puede_acunar(semilla, nft_policy, tx_mint(semilla, nft_oraculo, 2))
}

test acunar_otro_nombre_se_rechaza() {
  !puede_acunar(semilla, nft_policy, tx_mint(semilla, "OTRO", 1))
}

test quemar_se_rechaza() {
  !puede_acunar(semilla, nft_policy, tx_mint(otro_utxo, nft_oraculo, -1))
}
