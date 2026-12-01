// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

// =============================================================================================
// LibertifyVault: versión mínima y VULNERABLE de LibertiVault (Polygon, julio de 2023).
//
// Se conserva el orden de los pasos de `deposit`, que es donde está el bug:
//   1. Saca la foto del valor del vault (`nav`), sin contar lo que se está depositando.
//   2. Hace el swap a través de un router de dirección fija. El router le pasa los fondos y el
//      control a un "ejecutor" que elige el que deposita, y le informa al vault cuánto volvió.
//   3. Recién DESPUÉS lee `totalSupply` y calcula las shares con lo que dio el swap.
//
// Como en el original, el valor del depósito se conoce recién en el paso 2: las shares NO se
// pueden calcular antes de la llamada externa (no se puede aplicar CEI).

// Simplificaciones:
//   - ETH en vez de dos tokens ERC-20. Nos pareció que no iba al caso
//   - Debido a esto, no necesitamos un oráculo para conocer el net asset value (nav): `nav` ahora es el saldo de ETH del vault.

// =============================================================================================

import {IRouter} from "./IRouter.sol";

contract LibertifyVault {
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

        uint256 nav = address(this).balance - msg.value; // (1) foto ANTES, sin este depósito (como en Libertify: es lo correcto, el bug es cuándo se lee totalSupply)

        // Simplificamos un poco la llamada, originalmente es el calldata y lo decodifica el router
        uint256 returnAmount = router.swap{value: msg.value}(executor); // (2) LLAMADA EXTERNA

        uint256 supply = totalSupply; // (3) se lee DESPUÉS: si alguien entró, ya cambió
        shares = (supply == 0) ? returnAmount : supply * returnAmount / nav;

        totalSupply = supply + shares;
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
