// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

// =============================================================================================
// LibertifyVault: versión mínima y VULNERABLE de LibertiVault (Polygon, julio de 2023).
// Simplificaciones:
//   - ETH en vez de dos tokens ERC-20. En el original, la llamada externa es un swap; acá no
//     mueve fondos: solo marca el momento en que el control sale del vault.
//   - `nav` es un contador (`totalAssets`) que se actualiza al final de `deposit`. En el
//     original es el valor de los saldos según Chainlink, y lo depositado entra durante el
//     swap. En los dos casos, cuando se vuelve a entrar, lo que deposita la llamada de afuera
//     todavía no está contado.
//   - No hay fees, owner, lista de sanciones, límites ni proxies.
// =============================================================================================

/// El router externo (1inch en el original). Tiene dirección fija, pero llama a quien le digan.
interface IRouter {
    function swap(address executor) external;
}

contract LibertifyVault {
    IRouter public immutable router;

    uint256 public totalAssets; // ETH acreditado: el `nav` del original
    uint256 public totalSupply; // shares emitidas
    mapping(address => uint256) public balanceOf;

    error ZeroDeposit();
    error TransferFailed();

    constructor(IRouter _router) {
        router = _router;
    }

    function deposit(address executor) external payable returns (uint256 shares) {
        if (msg.value == 0) revert ZeroDeposit();

        uint256 nav = totalAssets; // (1) foto ANTES de la llamada externa

        router.swap(executor); // (2) LLAMADA EXTERNA: el control sale del vault

        uint256 supply = totalSupply; // (3) se lee DESPUÉS: si alguien entró, ya cambió
        shares = (supply == 0) ? msg.value : supply * msg.value / nav;

        totalSupply = supply + shares;
        balanceOf[msg.sender] += shares;
        totalAssets += msg.value;
    }

    /// Quema todas las shares del que llama y le paga su parte del vault.
    function exit() external returns (uint256 amount) {
        uint256 shares = balanceOf[msg.sender];
        amount = shares * totalAssets / totalSupply;

        balanceOf[msg.sender] = 0;
        totalSupply -= shares;
        totalAssets -= amount;

        (bool ok,) = msg.sender.call{value: amount}("");
        if (!ok) revert TransferFailed();
    }
}
