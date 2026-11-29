// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Test} from "forge-std/Test.sol";
import {LibertifyVault} from "../src/LibertifyVault.sol";
import {LibertifyVaultFixed} from "../src/LibertifyVaultFixed.sol";
import {Router, HonestExecutor} from "./mocks/Router.sol";
import {MaliciousExecutor} from "./attackers/MaliciousExecutor.sol";

/// Misma idea que el test que demostraba la vulnerabilididad, pero ahora apuntando al contrato  fixeado
contract LibertifyVaultFixedTest is Test {
    function test_Exploit_FailsAgainstFix() public {
        Router router = new Router();
        LibertifyVaultFixed vault = new LibertifyVaultFixed(router);
        HonestExecutor honest = new HonestExecutor();
        address alice = makeAddr("alice");
        vm.deal(alice, 100 ether);

        vm.prank(alice);
        vault.deposit{value: 100 ether}(address(honest));

        // El atacante es el mismo contrato. Tiene la misma ABI (`deposit`, `exit`), por eso el cast.
        MaliciousExecutor attacker = new MaliciousExecutor{value: 200 ether}(LibertifyVault(payable(address(vault))));

        // El depósito de adentro choca con el lock, y el revert sube hasta `attack`.
        vm.expectRevert(LibertifyVaultFixed.ReentrantCall.selector);
        attacker.attack(100 ether, 100 ether);

        // El ataque no le dejó nada al atacante...
        assertEq(address(attacker).balance, 200 ether, "el attacker no gana nada");
        // ...y el vault sigue funcionando: Alice recupera todo lo que puso.
        vm.prank(alice);
        assertEq(vault.exit(), 100 ether, "Alice recovered sus 100 ETH");
    }
}
