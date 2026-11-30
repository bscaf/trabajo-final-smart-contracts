// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {IRouter} from "../../src/LibertifyVault.sol";

/// Lo que el router le pide al ejecutor. Misma firma que `IAggregationExecutor.callBytes` de 1inch V4.
interface IExecutor {
    function callBytes(address msgSender, bytes calldata data) external payable;
}

/// Imitación mínima del router de 1inch V4 (en el original, `AGGREGATION_ROUTER_V4`).
/// 1. Recibe los fondos a cambiar y se los entrega al ejecutor que eligió el usuario, junto con
///    el control (en 1inch: `srcReceiver` y `caller`).
/// 2. El ejecutor le devuelve el resultado del swap.
/// 3. El router se lo manda al que pidió el swap (`dstReceiver`) y le informa cuánto fue.
contract Router is IRouter {
    error TransferFailed();

    function swap(address executor) external payable returns (uint256 returnAmount) {
        uint256 balanceBefore = address(this).balance - msg.value;
        IExecutor(executor).callBytes{value: msg.value}(msg.sender, ""); // (1) fondos + control
        returnAmount = address(this).balance - balanceBefore; // (2) lo que devolvió el ejecutor
        (bool ok,) = msg.sender.call{value: returnAmount}(""); // (3) al vault
        if (!ok) revert TransferFailed();
        return returnAmount;
    }

    /// Recibe el resultado del swap que le manda el ejecutor.
    receive() external payable {}
}

/// El ejecutor de un usuario honesto: un swap 1:1, devuelve lo mismo que recibió.
contract HonestExecutor is IExecutor {
    function callBytes(address, bytes calldata) external payable {
        (bool ok,) = msg.sender.call{value: msg.value}("");
        require(ok);
    }
}
