// Tipos compartidos por la venta vulnerable y la arreglada.

/// Datum del UTxO de la venta: a quién hay que pagarle.
pub type Venta {
  vendedor: ByteArray,
}

/// Datum (inline) del UTxO del oráculo: cuánto vale un token, en lovelace.
pub type Precio {
  lovelace_por_token: Int,
}
