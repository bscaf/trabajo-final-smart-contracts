// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Test} from "forge-std/Test.sol";
import {IVault} from "./IVault.sol";
import {Router, HonestExecutor} from "../mocks/Router.sol";

/// Base de los tests de los dos vaults. Cada archivo de test hereda de acá y dice qué vault
/// despliega (`deployVault`). Acá solo está el setup común.
abstract contract VaultTest is Test {
    IVault vault;
    Router router;
    HonestExecutor honest;

    address alice = makeAddr("alice");
    address bob = makeAddr("bob"); // solo lo usan los tests comentados de abajo

    function deployVault(Router _router) internal virtual returns (IVault);

    function setUp() public {
        router = new Router();
        vault = deployVault(router);
        honest = new HonestExecutor();
        vm.deal(alice, 100 ether);
        vm.deal(bob, 100 ether);
    }

    // ---------------------------------------------------------------------------------------
    // Tests minimalistas y pavos, sin atacante: depositar y salir.
    // Comentados para que las salidas no tengan ruido (el enunciado pide el test que demuestra
    // el bug, no estos): sirvieron para verificar el modelo. Igual que en cardano/.
    // ---------------------------------------------------------------------------------------

    // function test_FirstDepositGetsOneSharePerWei() public {
    //     vm.prank(alice);
    //     uint256 shares = vault.deposit{value: 100 ether}(address(honest));
    //
    //     assertEq(shares, 100 ether);
    //     assertEq(vault.totalSupply(), 100 ether);
    //     assertEq(address(vault).balance, 100 ether);
    // }
    //
    // function test_SecondDepositGetsProportionalShares() public {
    //     vm.prank(alice);
    //     vault.deposit{value: 100 ether}(address(honest));
    //     vm.prank(bob);
    //     uint256 shares = vault.deposit{value: 50 ether}(address(honest));
    //
    //     // Bob agrega el 50 % de lo que había: recibe el 50 % de las shares que había.
    //     assertEq(shares, 50 ether);
    // }
    //
    // function test_ExitReturnsDeposits() public {
    //     vm.prank(alice);
    //     vault.deposit{value: 100 ether}(address(honest));
    //     vm.prank(bob);
    //     vault.deposit{value: 50 ether}(address(honest));
    //
    //     vm.prank(bob);
    //     assertEq(vault.exit(), 50 ether);
    //     vm.prank(alice);
    //     assertEq(vault.exit(), 100 ether);
    //
    //     assertEq(alice.balance, 100 ether);
    //     assertEq(bob.balance, 100 ether);
    //     assertEq(address(vault).balance, 0);
    // }
    //
    // function test_RevertsWithoutValue() public {
    //     vm.prank(alice);
    //     // El selector de un error depende solo de su firma: es el mismo en los dos vaults.
    //     vm.expectRevert(LibertifyVault.ZeroDeposit.selector);
    //     vault.deposit(address(honest));
    // }
}
