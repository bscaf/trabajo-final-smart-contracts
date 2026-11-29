// sale_fixed.ak: versión fixeada de la sale_vulnerable.ak

// La diferencia es que ahora el validator solo acepta un reference input que, además de
// estar en la dirección del oráculo, tenga el NFT del oráculo 

// Como en el vulnerable, se asume que la tx gasta un solo UTxO de la venta, para evitar consideraciones
// respecto de double satisfaction

use aiken/collection/list
use aiken/fuzz
use cardano/address.{Script, VerificationKey}
use cardano/assets.{PolicyId}
use cardano/transaction.{
  InlineDatum, Input, Output, OutputReference, Transaction, find_input,
}
use types.{Price, Sale, oracle_nft_name}

pub const token_policy: ByteArray = #"70c0"

pub const token_name: ByteArray = "TKN"

/// FIX: el primer reference input en la dirección del oráculo QUE TENGA EL NFT.
pub fn oracle_price(
  oracle: ByteArray,
  nft_policy: PolicyId,
  refs: List<Input>,
) -> Int {
  expect Some(ref) =
    list.find(
      refs,
      fn(i) {
        let at_oracle_address =
          i.output.address.payment_credential == Script(oracle)
        let has_nft =
          assets.quantity_of(i.output.value, nft_policy, oracle_nft_name) == 1
        at_oracle_address? && has_nft?
      },
    )
  expect InlineDatum(data) = ref.output.datum
  expect price: Price = data
  price.lovelace_per_token
}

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
// Helpers de test (los mismos que en el vulnerable, más el NFT)
// ---------------------------------------------------------------------------

const oracle_hash: ByteArray = #"0a0a"

const sale_hash: ByteArray = #"5e11"

const seller: ByteArray = #"5e5e"

const buyer: ByteArray = #"c0c0"

/// Policy id del NFT (el de oracle_nft.one_shot). En la cadena no lo elige nadie: es el hash del script compilado.
/// Como `one_shot` tiene un parámetro, antes de desplegarla hay que fijarle un
/// `utxo_ref` concreto (`aiken blueprint apply`); eso da un script concreto, y su hash
/// es el policy id. Al correr la policy, el ledger le pasa ese hash como `policy_id`.
/// En los tests no lo calculamos: usamos un valor inventado, como los demás hashes.
const nft_policy: PolicyId = #"0f0f"

/// Una policy cualquiera del atacante, que acuña su propio "ORACLE".
const attacker_policy: PolicyId = #"bad0"

const quantity: Int = 100

const real_price: Int = 10_000_000

const fake_price: Int = 1

const min_ada: Int = 2_000_000

const tx_id: ByteArray =
  #"0000000000000000000000000000000000000000000000000000000000000000"

const operator_tx: ByteArray =
  #"0000000000000000000000000000000000000000000000000000000000000001"

const attacker_tx: ByteArray =
  #"0000000000000000000000000000000000000000000000000000000000000bad"

fn sale_ref() -> OutputReference {
  OutputReference { transaction_id: tx_id, output_index: 0 }
}

fn sale_input() -> Input {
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

/// Un UTxO en la dirección del oráculo. `seal` es la policy del "ORACLE" que
/// lleva (None: ninguno).
fn oracle_input(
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
fn real_oracle() -> Input {
  oracle_input(operator_tx, real_price, Some(nft_policy))
}

fn payment(a: ByteArray, lovelace: Int) -> Output {
  Output {
    address: address.from_verification_key(a),
    value: assets.from_lovelace(lovelace),
    datum: transaction.NoDatum,
    reference_script: None,
  }
}

fn buy_tx(refs: List<Input>, amount: Int) -> Transaction {
  Transaction {
    ..transaction.placeholder,
    inputs: [sale_input()],
    reference_inputs: refs,
    outputs: [payment(seller, amount), payment(buyer, min_ada)],
    extra_signatories: [buyer],
  }
}

fn buy(tx: Transaction) -> Bool {
  can_buy(oracle_hash, nft_policy, Sale { seller }, sale_ref(), tx)
}

// ---------------------------------------------------------------------------
// Tests: comportamiento legítimo (los mismos que en el vulnerable)
// ---------------------------------------------------------------------------
// Comentados para que las salidas de aiken check no tengan ruido: sirvieron para
// verificar el modelo. La compra legítima la sigue cubriendo cost_legit_buy.

// test buy_at_real_price_is_approved() {
//   buy(buy_tx([real_oracle()], quantity * real_price))
// }

// test underpaying_is_rejected() {
//   !buy(buy_tx([real_oracle()], quantity * real_price - 1))
// }

// ---------------------------------------------------------------------------
// PoC dado vuelta
// ---------------------------------------------------------------------------
// En Cardano, "rechazar" una tx es que el script falle. Acá el `expect Some` de
// oracle_price no encuentra ningún UTxO con el NFT y falla, por eso estos
// tests se marcan `fail`: pasan si la evaluación falla.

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
// Propiedad: para CUALQUIER precio falso menor al real y CUALQUIER sello falso
// (ningún token, o un "ORACLE" de otra policy), un UTxO plantado en la dirección
// del oráculo no fija el precio: pagando lo que pide el precio falso, la compra se
// rechaza. El oráculo real también está en los reference inputs, después del
// plantado, para que la tx no falle simplemente por no encontrar precio.

/// (precio falso, sello del plantado). El sello es None o un policy id de 28 bytes,
/// como uno real; nunca coincide con el del NFT verdadero.
fn attack() -> Fuzzer<(Int, Option<ByteArray>)> {
  fuzz.both(
    fuzz.int_between(0, real_price - 1),
    fuzz.option(fuzz.bytearray_fixed(28)),
  )
}

/// Lo que paga el atacante: lo que pide el precio falso, con el piso del min-ADA.
fn attacker_payment(price: Int) -> Int {
  if quantity * price > min_ada {
    quantity * price
  } else {
    min_ada
  }
}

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
