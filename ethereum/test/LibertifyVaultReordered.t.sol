// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {IVault} from "./utils/IVault.sol";
import {VaultTest} from "./utils/VaultTest.sol";
import {LibertifyVaultReordered} from "../src/LibertifyVaultReordered.sol";
import {Router} from "./mocks/Router.sol";
import {MaliciousExecutor} from "./attackers/MaliciousExecutor.sol";

/// El fix alternativo (sin lock, foto consistente antes del swap): el mismo ataque ya no rinde.
/// No revierte, como con el lock: la reentrada ocurre, pero cada depósito calcula sus shares
/// con una foto consistente.
contract LibertifyVaultReorderedTest is VaultTest {
    function deployVault(Router _router) internal override returns (IVault) {
        return IVault(address(new LibertifyVaultReordered(_router)));
    }

    function test_Exploit_DoesNotProfit() public {
        vm.prank(alice);
        vault.deposit{value: 100 ether}(address(honest));

        MaliciousExecutor attacker = new MaliciousExecutor{value: 200 ether}(vault);
        attacker.attack(100 ether, 100 ether);

        // El atacante saca lo mismo que puso, y Alice recupera todo.
        assertEq(address(attacker).balance, 200 ether, "el atacante no gana nada");
        vm.prank(alice);
        assertEq(vault.exit(), 100 ether, "Alice recupera sus 100 ETH");
    }

    /// Con montos al azar: el atacante nunca termina con más de lo que puso 
    function testFuzz_Exploit_NeverProfits(uint256 outerAmount, uint256 innerAmount) public {
        outerAmount = bound(outerAmount, 0.01 ether, 1_000 ether);
        innerAmount = bound(innerAmount, 0.01 ether, 1_000 ether);

        vm.prank(alice);
        vault.deposit{value: 100 ether}(address(honest));

        MaliciousExecutor attacker = new MaliciousExecutor{value: outerAmount + innerAmount}(vault);
        attacker.attack(outerAmount, innerAmount);

        assertLe(address(attacker).balance, outerAmount + innerAmount, "el atacante no gana");
        vm.prank(alice);
        assertGe(vault.exit(), 100 ether, "Alice no pierde");
    }
}
