// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

// =============================================================================================
// LibertifyVaultReordered: el fix alternativo que ni elegimos. Más que nada se agregá por el output 
// de slither
//
// Es LibertifyVault, con dos cambios en `deposit`:
//   1. `totalSupply` se lee antes del swap, así que las dos lecturas son consistentes ahora

// Lo interesante: Slither marca este contrato con `reentrancy-eth` (High), porque ahora hay una
// variable de estado (`totalSupply`) leída antes de la llamada y escrita después. Sobre el
// vulnerable  solo marca `reentrancy-benign` (Low).
// =============================================================================================

import {IRouter} from "./IRouter.sol";

contract LibertifyVaultReordered {
    IRouter public immutable router;

    uint256 public totalSupply; // shares emitidas
    mapping(address => uint256) public balanceOf;

    error ZeroDeposit();
    error TransferFailed();

    constructor(IRouter _router) {
        router = _router;
    }

    function deposit(address executor) external payable returns (uint256 shares) {
        if (msg.value == 0) revert ZeroDeposit();

        uint256 nav = address(this).balance - msg.value; // (1) foto antes de  este depósito
        uint256 supply = totalSupply; // CAMBIO: leemos antes de la llamada externa

        uint256 returnAmount = router.swap{value: msg.value}(executor); // (2) LLAMADA EXTERNA

        shares = (supply == 0) ? returnAmount : supply * returnAmount / nav;

        totalSupply += shares; // CAMBIO: vuelve a leer totalSupply al escribir
        balanceOf[msg.sender] += shares;
    }

    /// Quema todas las shares del que llama y le paga su parte del vault.
    function exit() external returns (uint256 amount) {
        uint256 shares = balanceOf[msg.sender];
        amount = shares * address(this).balance / totalSupply;

        balanceOf[msg.sender] = 0;
        totalSupply -= shares;

        (bool ok,) = msg.sender.call{value: amount}("");
        if (!ok) revert TransferFailed();
    }

    /// Recibe el resultado del swap, que se lo manda el router.
    receive() external payable {}
}
