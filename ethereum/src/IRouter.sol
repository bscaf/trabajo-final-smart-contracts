// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

/// El router externo (1inch en el original). Tiene dirección fija, pero le pasa los fondos y el
/// control a quien le digan, y devuelve cuánto le mandó de vuelta al vault.
///
/// Está en un archivo aparte para que cada vault lo importe sin importar al otro vault
interface IRouter {
    function swap(address executor) external payable returns (uint256 returnAmount);
}
