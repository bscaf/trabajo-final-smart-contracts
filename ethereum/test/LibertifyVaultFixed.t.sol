// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {IVault} from "./utils/IVault.sol";
import {VaultTest} from "./utils/VaultTest.sol";
import {LibertifyVaultFixed} from "../src/LibertifyVaultFixed.sol";
import {Router} from "./mocks/Router.sol";
import {MaliciousExecutor} from "./attackers/MaliciousExecutor.sol";

/// Deposita dos veces en la misma llamada (y por lo tanto en la misma transacción).
contract DoubleDepositor {
    function depositTwice(IVault vault, address executor) external payable {
        vault.deposit{value: msg.value / 2}(executor);
        vault.deposit{value: msg.value / 2}(executor);
    }
}

/// El vault con el fix: el PoC dado vuelta y lo que el lock no tiene que romper (punto 5 del
/// enunciado: ¿el fix prohíbe algún uso legítimo?).
contract LibertifyVaultFixedTest is VaultTest {
    function deployVault(Router _router) internal override returns (IVault) {
        return IVault(address(new LibertifyVaultFixed(_router)));
    }

    /// Misma idea que el test que demostraba la vulnerabilidad, pero ahora apuntando al contrato fixeado.
    function test_Exploit_FailsAgainstFix() public {
        vm.prank(alice);
        vault.deposit{value: 100 ether}(address(honest));

        MaliciousExecutor attacker = new MaliciousExecutor{value: 200 ether}(vault);

        // El depósito de adentro choca con el lock, y el revert sube hasta `attack`.
        vm.expectRevert(LibertifyVaultFixed.ReentrantCall.selector);
        attacker.attack(100 ether, 100 ether);

        // El ataque no le dejó nada al atacante...
        assertEq(address(attacker).balance, 200 ether, "el atacante no gana nada");
        // ...y el vault sigue funcionando: Alice recupera todo lo que puso.
        vm.prank(alice);
        assertEq(vault.exit(), 100 ether, "Alice recupera sus 100 ETH");
    }

    /// El mismo ataque con montos al azar: siempre revierte.
    function testFuzz_Exploit_AlwaysReverts(uint256 outerAmount, uint256 innerAmount) public {
        outerAmount = bound(outerAmount, 0.01 ether, 1_000 ether);
        innerAmount = bound(innerAmount, 0.01 ether, 1_000 ether);

        vm.prank(alice);
        vault.deposit{value: 100 ether}(address(honest));

        MaliciousExecutor attacker = new MaliciousExecutor{value: outerAmount + innerAmount}(vault);
        vm.expectRevert(LibertifyVaultFixed.ReentrantCall.selector);
        attacker.attack(outerAmount, innerAmount);

        assertEq(address(attacker).balance, outerAmount + innerAmount, "el atacante no gana nada");
    }

    /// El lock se libera al terminar cada llamada: dos depósitos seguidos en la misma tx
    /// funcionan (no es una reentrada: el primero ya terminó cuando empieza el segundo).
    /// Si el modificador no hiciera `tstore(LOCK_SLOT, 0)`, el segundo revertiría.
    function test_TwoDepositsInSameTxWork() public {
        DoubleDepositor depositor = new DoubleDepositor();
        depositor.depositTwice{value: 100 ether}(vault, address(honest));

        assertEq(vault.balanceOf(address(depositor)), 100 ether);
        assertEq(address(vault).balance, 100 ether);
    }
}
