// Tipos compartidos por la venta vulnerable y la arreglada.

/// Datum del UTxO de la venta: a quién hay que pagarle.
pub type Sale {
  seller: ByteArray,
}

/// Datum (inline) del UTxO del oráculo: cuánto vale un token, en lovelace.
pub type Price {
  lovelace_per_token: Int,
}

/// Nombre del NFT que identifica al UTxO legítimo del oráculo. Lo que lo hace único
/// no es el nombre (cualquier policy puede usarlo) sino la dupla del policy id de `oracle_nft`,
/// y el nombre
pub const oracle_nft_name: ByteArray = "ORACLE"

/// El token que se vende (valores arbitrarios).
pub const token_policy: ByteArray = #"70c0"

pub const token_name: ByteArray = "TKN"
