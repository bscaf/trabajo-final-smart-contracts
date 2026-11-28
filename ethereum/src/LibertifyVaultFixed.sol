// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

// =============================================================================================
// LibertifyVaultFixed: LibertifyVault con un lock de reentrancy en `deposit` y en `exit`.
//
// Por qué un lock y no CEI (que fue el fix del taller de la Clase 7): las shares dependen de
// `returnAmount`, lo que dio el swap, y eso se sabe recién DESPUÉS de la llamada externa. No se
// pueden calcular antes. El lock no reordena nada: impide que alguien entre entre la foto de
// `nav` y la lectura de `totalSupply`.
//
// El único cambio respecto de LibertifyVault es el modificador `nonReentrant`.
// =============================================================================================

import {IRouter} from "./LibertifyVault.sol";

contract LibertifyVaultFixed {
    IRouter public immutable router;

    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;

    bool private locked; // FIX

    error ZeroDeposit();
    error TransferFailed();
    error ReentrantCall(); // FIX

    /// FIX: si alguien vuelve a entrar mientras `deposit` o `exit` están en curso, revierte.
    modifier nonReentrant() {
        if (locked) revert ReentrantCall();
        locked = true;
        _;
        locked = false;
    }

    constructor(IRouter _router) {
        router = _router;
    }

    function deposit(address executor) external payable nonReentrant returns (uint256 shares) {
        if (msg.value == 0) revert ZeroDeposit();

        uint256 nav = address(this).balance - msg.value;

        uint256 returnAmount = router.swap{value: msg.value}(executor); // ya no se puede volver a entrar

        uint256 supply = totalSupply;
        shares = (supply == 0) ? returnAmount : supply * returnAmount / nav;

        totalSupply = supply + shares;
        balanceOf[msg.sender] += shares;
    }

    function exit() external nonReentrant returns (uint256 amount) {
        uint256 shares = balanceOf[msg.sender];
        amount = shares * address(this).balance / totalSupply;

        balanceOf[msg.sender] = 0;
        totalSupply -= shares;

        (bool ok,) = msg.sender.call{value: amount}("");
        if (!ok) revert TransferFailed();
    }

    receive() external payable {}
}
