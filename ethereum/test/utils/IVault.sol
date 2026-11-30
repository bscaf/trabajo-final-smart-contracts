// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

/// Lo que los tests y el atacante usan de los dos vaults. LibertifyVault y LibertifyVaultFixed
/// tienen la misma ABI, así que cualquiera de los dos se puede usar a través de esta interfaz
/// (sin tocar los contratos de src/ para que la implementen).
interface IVault {
    function deposit(address executor) external payable returns (uint256 shares);
    function exit() external returns (uint256 amount);
    function totalSupply() external view returns (uint256);
    function balanceOf(address who) external view returns (uint256);
}
