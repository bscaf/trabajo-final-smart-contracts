// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {IRouter} from "../../src/LibertifyVault.sol";

/// Simplificación con el protocolo que el router espera un contrato ejecutor implemente
/// En el contexto de la PoC solo nos importa la interacción externa, que es lo que dejamos
interface IExecutor {
    function callBytes(address msgSender, bytes calldata data) external payable;
}

/// Imitación mínima del router de 1inch V4 (en el original, `AGGREGATION_ROUTER_V4`).
/// Conserva lo único que importa para el bug: el router no mueve los fondos él mismo.
/// Le pasa el control al ejecutor que eligió el que pidió el swap, sea quien sea.
contract Router is IRouter {
    function swap(address executor) external {
        IExecutor(executor).callBytes(msg.sender, "");
    }
}

/// El ejecutor de un usuario honesto: hace el "swap" (acá, nada) y devuelve el control.
contract EjecutorHonesto is IExecutor {
    function callBytes(address, bytes calldata) external payable {}
}
