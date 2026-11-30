// oracle_nft.ak: one-shot minting policy del NFT del oráculo.

// Inspirándonos en la documentación de Aiken ("One-Shot" Minting Policies):
// https://aiken-lang.org/fundamentals/common-design-patterns

//
// Por qué es único: la policy está parametrizada por un OutputReference (`utxo_ref`)
// y solo aprueba en la tx que consume ese UTxO. Un UTxO se gasta una sola vez, así
// que hay una sola tx en la historia de la cadena en la que esta policy puede
// aprobar. Eso limita a UNA tx, no a UNA unidad: por eso además exigimos que la
// cantidad sea 1. Cambiar `utxo_ref` cambia el código, y con él el policy
// id: es otra policy.
//
// La idea es que un operador / admin elige como `utxo_ref` un UTxO que le pertenezca, y en
// esa misma tx manda el NFT a la dirección del oráculo con el primer precio del datum.
//
// Algunas consideraciones: acá no agregamos la capacidad de quemar el token, por una
// cuestión de simplificar el PoC. Aparte hacemos uso del nombre ORACLE (`oracle_nft_name`).
// Y la policy no mira a dónde va el NFT: suponemos que la tx de acuñado (que la arma el
// operador, el único que puede gastar `utxo_ref`) lo manda a la dirección del oráculo.

use aiken/collection/dict
use aiken/collection/list
use cardano/address
use cardano/assets.{PolicyId}
use cardano/transaction.{OutputReference, Transaction}
use fixtures.{nft_policy}
use types.{oracle_nft_name}

pub fn can_mint(
  utxo_ref: OutputReference,
  policy_id: PolicyId,
  self: Transaction,
) -> Bool {
  // Obtenemos un arreglo de duplas con los tokens que se quiere mintear en la transacción
  expect [Pair(asset_name, quantity)] =
    self.mint
      |> assets.tokens(policy_id)
      |> dict.to_pairs()
  // Verificamos que el utxo se consuma (para asegurarnos que no pueda mintearse nuevos tokens dsp)
  // Y además nos aseguramos que solo se mintee 1 NFT
  let is_output_consumed =
    list.any(self.inputs, fn(input) { input.output_reference == utxo_ref })
  is_output_consumed? && (asset_name == oracle_nft_name)? && (quantity == 1)?
}

validator one_shot(utxo_ref: OutputReference) {
  mint(_redeemer: Data, policy_id: PolicyId, self: Transaction) {
    can_mint(utxo_ref, policy_id, self)
  }

  else(_) {
    fail @"unsupported purpose"
  }
}

// ---------------------------------------------------------------------------
// Helpers de test
// ---------------------------------------------------------------------------

// `nft_policy`: el policy id del NFT, inventado (ver lib/fixtures.ak). En la blockchain
// sería el hash del script compilado.

// utxo que tratamos como la "honesta" (en el sentido que es la que va a tener el nft)
const utxo_ref: OutputReference =
  OutputReference {
    transaction_id: #"000000000000000000000000000000000000000000000000000000000000005e",
    output_index: 0,
  }

const other_utxo: OutputReference =
  OutputReference {
    transaction_id: #"0000000000000000000000000000000000000000000000000000000000000bad",
    output_index: 0,
  }

/// La tx de minting, con solo lo que mira la policy:
///   inputs: un único UTxO, el de referencia `spends` (5 ADA de una wallet cualquiera).
///   mint:   `quantity` unidades del token (nft_policy, `name`).
/// El resto sale de `placeholder` (sin outputs, fee 0, etc.): una tx real tendría además
/// un output que recibe el NFT, pero la policy no lo mira.
///
/// Por qué tiene un input: la policy aprueba solo si `utxo_ref` está entre los inputs
/// de la tx (`is_output_consumed`), así que para probarla la tx tiene que gastar algo.
/// `spends` decide qué: `utxo_ref` (el caso legítimo) u otro UTxO (el ataque).
fn mint_tx(
  spends: OutputReference,
  name: ByteArray,
  quantity: Int,
) -> Transaction {
  Transaction {
    ..transaction.placeholder,
    inputs: [
      transaction.Input {
        output_reference: spends,
        // Un Input es la referencia (`output_reference`: tx + índice) MÁS el contenido del
        // UTxO que se gasta (`output`). La policy solo mira la referencia, así que el
        // contenido es inventado: 5 ADA en la dirección de una wallet cualquiera (#"0e0e").
        output: transaction.Output {
          address: address.from_verification_key(#"0e0e"),
          value: assets.from_lovelace(5_000_000),
          datum: transaction.NoDatum,
          reference_script: None,
        },
      },
    ],
    mint: assets.from_asset(nft_policy, name, quantity),
  }
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

test mint_consuming_utxo_ref_is_approved() {
  can_mint(utxo_ref, nft_policy, mint_tx(utxo_ref, oracle_nft_name, 1))
}

/// Acuñar en una tx que no consume `utxo_ref`. Es lo que tendría que hacer cualquiera
/// (el atacante, o el operador después de la primera vez, cuando `utxo_ref` ya está
/// gastado) para conseguir otro token con este policy id.
test mint_without_consuming_utxo_ref_is_rejected() {
  !can_mint(utxo_ref, nft_policy, mint_tx(other_utxo, oracle_nft_name, 1))
}

/// Aun en la tx que consume `utxo_ref`, no se puede acuñar más de uno.
test mint_two_is_rejected() {
  !can_mint(utxo_ref, nft_policy, mint_tx(utxo_ref, oracle_nft_name, 2))
}

test mint_other_name_is_rejected() {
  !can_mint(utxo_ref, nft_policy, mint_tx(utxo_ref, "OTHER", 1))
}

/// Quemar es acuñar cantidad negativa. En la propia tx que consume `utxo_ref` lo
/// frena `quantity == 1`.
test burn_is_rejected() {
  !can_mint(utxo_ref, nft_policy, mint_tx(utxo_ref, oracle_nft_name, -1))
}

/// Quemar más tarde (el caso real: el NFT existe recién después de esa tx) lo frena
/// otra cosa: `utxo_ref` ya está gastado, así que la tx no puede consumirlo.
test burn_later_is_rejected() {
  !can_mint(utxo_ref, nft_policy, mint_tx(other_utxo, oracle_nft_name, -1))
}

/// Dos activos distintos bajo el mismo policy id en la misma tx.
/// Es `fail` pq la policy no devuelve False: el `expect [Pair(...)]` del principio
/// espera exactamente un activo, encuentra dos y el script falla.
test mint_two_names_is_rejected() fail {
  let tx =
    Transaction {
      ..mint_tx(utxo_ref, oracle_nft_name, 1),
      // El campo `mint` es un Value: policy id -> (nombre -> cantidad). Arrancamos con
      // 1 "ORACLE" y `assets.add` le suma 1 "OTHER" bajo la MISMA policy. Entonces
      // `assets.tokens(policy_id)` devuelve dos pares en vez de uno.
      mint: assets.from_asset(nft_policy, oracle_nft_name, 1)
        |> assets.add(nft_policy, "OTHER", 1),
    }
  can_mint(utxo_ref, nft_policy, tx)
}
