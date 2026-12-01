// fixtures.ak: helpers de test compartidos por sale_vulnerable y sale_fixed.
//
// Están acá y no en cada validator para que los dos archivos no repitan todo el setup innecesariamente

use aiken/fuzz
use cardano/address
use cardano/assets.{PolicyId}
use cardano/transaction.{
  InlineDatum, Input, NoDatum, Output, OutputReference, Transaction,
}
use types.{Price, Sale, oracle_nft_name, token_name, token_policy}

// Todo esto arbitrario: en la cadena serían hashes de 28 bytes (o de 32, los de tx).

/// Hash del script del oráculo.
pub const oracle_hash: ByteArray = #"0a0a"

pub const sale_hash: ByteArray = #"5e11"

pub const seller: ByteArray = #"5e5e"

pub const buyer: ByteArray = #"c0c0"

/// Policy id del NFT (el de oracle_nft.one_shot). En la cadena no lo elige nadie: es
/// el hash del script compilado. Como `one_shot` tiene un parámetro, antes de
/// desplegarla hay que fijarle un `utxo_ref` concreto (`aiken blueprint apply`); eso da
/// un script concreto, y su hash es el policy id. Al correr la policy, el ledger le
/// pasa ese hash como `policy_id`. En los tests usamos un valor inventado, como los
/// demás hashes.
pub const nft_policy: PolicyId = #"0f0f"

/// Una policy cualquiera del atacante, que acuña su propio "ORACLE".
pub const attacker_policy: PolicyId = #"bad0"

/// Cantidad de tokens que se vende.
pub const quantity: Int = 100

/// El precio "honesto" del oráculo por token. En lovelaces.
pub const real_price: Int = 10_000_000

/// El precio que planta el atacante: 1 lovelace por token.
pub const fake_price: Int = 1

pub const min_ada: Int = 2_000_000

pub const tx_id: ByteArray =
  #"0000000000000000000000000000000000000000000000000000000000000000"

/// Id de la tx que armó el operador al publicar el precio.
pub const operator_tx: ByteArray =
  #"0000000000000000000000000000000000000000000000000000000000000001"

/// Id de la tx que armó el atacante para plantar su UTxO.
pub const attacker_tx: ByteArray =
  #"0000000000000000000000000000000000000000000000000000000000000bad"

pub fn sale_ref() -> OutputReference {
  OutputReference { transaction_id: tx_id, output_index: 0 }
}

/// El UTxO de la venta: 100 TKN (más 2 ADA de min-ADA) en la dirección del script.
pub fn sale_input() -> Input {
  Input {
    output_reference: sale_ref(),
    output: Output {
      address: address.from_script(sale_hash),
      value: assets.from_lovelace(min_ada)
        |> assets.add(token_policy, token_name, quantity),
      datum: InlineDatum(Sale { seller }),
      reference_script: None,
    },
  }
}

/// Un UTxO en la dirección del oráculo con el precio dado, creado por la tx
/// `created_in`. `seal` es la policy del "ORACLE" que lleva (None: ninguno).
///
/// Lo único que distingue al del operador de uno plantado es la tx que lo creó y el
/// sello. El validator vulnerable no mira ninguna de las dos (la tx tampoco podría:
/// no sabe cuál es "la del operador"); el arreglado mira el sello.
pub fn oracle_input(
  created_in: ByteArray,
  price: Int,
  seal: Option<PolicyId>,
) -> Input {
  let value =
    when seal is {
      Some(p) ->
        assets.from_lovelace(min_ada) |> assets.add(p, oracle_nft_name, 1)
      None -> assets.from_lovelace(min_ada)
    }
  Input {
    output_reference: OutputReference {
      transaction_id: created_in,
      output_index: 0,
    },
    output: Output {
      address: address.from_script(oracle_hash),
      value,
      datum: InlineDatum(Price { lovelace_per_token: price }),
      reference_script: None,
    },
  }
}

/// El oráculo legítimo: el del operador, con el NFT verdadero.
pub fn real_oracle() -> Input {
  oracle_input(operator_tx, real_price, Some(nft_policy))
}

pub fn payment(to: ByteArray, lovelace: Int) -> Output {
  Output {
    address: address.from_verification_key(to),
    value: assets.from_lovelace(lovelace),
    datum: NoDatum,
    reference_script: None,
  }
}

/// Lo que recibe el comprador: los 100 TKN de la venta (con su min-ADA).
pub fn tokens_to_buyer() -> Output {
  Output {
    address: address.from_verification_key(buyer),
    value: assets.from_lovelace(min_ada)
      |> assets.add(token_policy, token_name, quantity),
    datum: NoDatum,
    reference_script: None,
  }
}

/// La tx de compra: gasta la venta, lee `refs`, le paga `amount` al vendedor y le manda
/// los tokens al comprador. Solo tiene lo que mira el validator (o lo que hace falta
/// para que el ejemplo tenga sentido): faltan el input con el que el comprador paga y
/// el fee, así que en ADA no está balanceada.
pub fn buy_tx(refs: List<Input>, amount: Int) -> Transaction {
  Transaction {
    ..transaction.placeholder,
    inputs: [sale_input()],
    reference_inputs: refs,
    outputs: [payment(seller, amount), tokens_to_buyer()],
    extra_signatories: [buyer],
  }
}

// ---------------------------------------------------------------------------
// Para el property test
// ---------------------------------------------------------------------------

/// (precio falso, sello del plantado). El sello es None o un policy id de 28 bytes,
/// como uno real; nunca coincide con el del NFT verdadero.
pub fn attack() -> Fuzzer<(Int, Option<ByteArray>)> {
  fuzz.both(
    fuzz.int_between(0, real_price - 1),
    fuzz.option(fuzz.bytearray_fixed(28)),
  )
}

/// Lo que paga el atacante: lo que pide el precio falso, con el piso del min-ADA.
pub fn attacker_payment(price: Int) -> Int {
  if quantity * price > min_ada {
    quantity * price
  } else {
    min_ada
  }
}
