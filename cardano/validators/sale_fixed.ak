// sale_fixed.ak: versión fixeada de sale_vulnerable.ak.
//
// La diferencia es que ahora el validator solo acepta un reference input que, además de
// estar en la dirección del oráculo, tenga el NFT del oráculo.
//
// Como en el vulnerable, se asume que la tx gasta un solo UTxO de la venta, para evitar
// consideraciones respecto de double satisfaction.

use aiken/collection/list
use cardano/address.{Script, VerificationKey}
use cardano/assets.{PolicyId}
use cardano/transaction.{
  InlineDatum, Input, Output, OutputReference, Transaction, find_input,
}
use fixtures.{
  attack, attacker_payment, attacker_policy, attacker_tx, buy_tx, fake_price,
  min_ada, nft_policy, oracle_hash, oracle_input, quantity, real_oracle,
  real_price, sale_ref, seller,
}
use types.{Price, Sale, oracle_nft_name, token_name, token_policy}

/// FIX: el primer reference input en la dirección del oráculo QUE TENGA EL NFT.
pub fn oracle_price(
  oracle: ByteArray,
  nft_policy: PolicyId,
  refs: List<Input>,
) -> Int {
  let is_oracle =
    fn(i: Input) {
      // El chequeo de dirección viene del vulnerable y es redundante: quien tuviera el NFT
      // podría ponerlo en esta dirección con el datum que quiera. Lo que autentica es el NFT.
      let at_oracle_address =
        i.output.address.payment_credential == Script(oracle)
      let has_nft =
        assets.quantity_of(i.output.value, nft_policy, oracle_nft_name) == 1
      at_oracle_address && has_nft
    }
  when list.find(refs, is_oracle) is {
    Some(ref) -> {
      expect InlineDatum(data) = ref.output.datum
      expect price: Price = data
      price.lovelace_per_token
    }
    None -> fail @"ningún reference input tiene el NFT del oráculo"
  }
}

/// Lovelace que la tx le paga al vendedor, sumando todos los outputs
pub fn paid_to(seller: ByteArray, outputs: List<Output>) -> Int {
  list.foldl(
    outputs,
    0,
    fn(o, total) {
      if o.address.payment_credential == VerificationKey(seller) {
        total + assets.lovelace_of(o.value)
      } else {
        total
      }
    },
  )
}

pub fn can_buy(
  oracle: ByteArray,
  nft_policy: PolicyId,
  sale: Sale,
  utxo: OutputReference,
  tx: Transaction,
) -> Bool {
  expect Some(input) = find_input(tx.inputs, utxo)
  let quantity =
    assets.quantity_of(input.output.value, token_policy, token_name)
  let price = oracle_price(oracle, nft_policy, tx.reference_inputs)
  (paid_to(sale.seller, tx.outputs) >= quantity * price)?
}

/// `oracle`: hash del script donde vive el UTxO del precio.
/// `nft_policy`: policy id de oracle_nft.one_shot (con `utxo_ref` ya aplicado).
validator sale_fixed(oracle: ByteArray, nft_policy: PolicyId) {
  spend(
    datum: Option<Sale>,
    _redeemer: Data,
    utxo: OutputReference,
    self: Transaction,
  ) {
    expect Some(sale) = datum
    can_buy(oracle, nft_policy, sale, utxo, self)
  }

  else(_) {
    fail
  }
}

// ---------------------------------------------------------------------------
// Tests (los UTxOs y las tx salen de lib/fixtures.ak)
// ---------------------------------------------------------------------------

fn buy(tx: Transaction) -> Bool {
  can_buy(oracle_hash, nft_policy, Sale { seller }, sale_ref(), tx)
}

// Comportamiento legítimo (los mismos que en el vulnerable). Comentados para que las
// salidas de aiken check no tengan ruido: sirvieron para verificar el modelo. La
// compra legítima la sigue cubriendo cost_legit_buy.

// test buy_at_real_price_is_approved() {
//   buy(buy_tx([real_oracle()], quantity * real_price))
// }

// test underpaying_is_rejected() {
//   !buy(buy_tx([real_oracle()], quantity * real_price - 1))
// }

// ---------------------------------------------------------------------------
// PoC dado vuelta
// ---------------------------------------------------------------------------
// En Cardano, "rechazar" una tx es que el script falle. Acá oracle_price no encuentra
// ningún UTxO con el NFT y falla (el trace dice "ningún reference input tiene el NFT
// del oráculo"), por eso estos tests se marcan `fail`: pasan si la evaluación falla.

/// El mismo ataque del vulnerable: UTxO plantado sin NFT, pago de 2 ADA.
test poc_planted_oracle_is_rejected() fail {
  buy(buy_tx([oracle_input(attacker_tx, fake_price, None)], min_ada))
}

/// Variante: el atacante acuña su propio "ORACLE" con otra policy.
test poc_nft_from_other_policy_is_rejected() fail {
  buy(
    buy_tx(
      [oracle_input(attacker_tx, fake_price, Some(attacker_policy))],
      min_ada,
    ),
  )
}

/// Variante: pone el plantado PRIMERO y el real después. El validator saltea el
/// plantado, lee el precio real, y 2 ADA no alcanzan.
test poc_planted_next_to_real_reads_real() {
  let refs = [oracle_input(attacker_tx, fake_price, None), real_oracle()]
  !buy(buy_tx(refs, min_ada)) && buy(buy_tx(refs, quantity * real_price))
}

// ---------------------------------------------------------------------------
// Property test (punto 6)
// ---------------------------------------------------------------------------
// La misma propiedad que en el vulnerable (ver el comentario de allá).

/// Contra este validator la propiedad vale: tiene que pasar [after 100 tests].
test prop_planted_oracle_does_not_set_price(a via attack()) {
  let (price, seal) = a
  let refs = [oracle_input(attacker_tx, price, seal), real_oracle()]
  !buy(buy_tx(refs, attacker_payment(price)))
}

// ---------------------------------------------------------------------------
// Costo del validator (para comparar con sale_vulnerable)
// ---------------------------------------------------------------------------
// La tx es un `const`: Aiken la evalúa al compilar, así que el test mide solo
// can_buy, no la construcción de la tx. Es la misma tx que en sale_vulnerable.
const legit_tx: Transaction = buy_tx([real_oracle()], quantity * real_price)

test cost_legit_buy() {
  buy(legit_tx)
}
