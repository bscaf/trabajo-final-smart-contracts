// Tipos compartidos por la venta vulnerable y la arreglada.

/// Datum del UTxO de la venta: a quién hay que pagarle.
pub type Venta {
  vendedor: ByteArray,
}

/// Datum (inline) del UTxO del oráculo: cuánto vale un token, en lovelace.
pub type Precio {
  lovelace_por_token: Int,
}

/// Nombre del NFT que identifica al UTxO legítimo del oráculo. Lo que lo hace único
/// no es el nombre (cualquier policy puede usarlo) sino el policy id de `oraculo_nft`.
pub const nft_oraculo: ByteArray = "ORACULO"
