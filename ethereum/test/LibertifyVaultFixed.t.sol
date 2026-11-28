// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Test} from "forge-std/Test.sol";
import {LibertifyVault} from "../src/LibertifyVault.sol";
import {LibertifyVaultFixed} from "../src/LibertifyVaultFixed.sol";
import {Router, EjecutorHonesto} from "./mocks/Router.sol";
import {EjecutorMalicioso} from "./attackers/EjecutorMalicioso.sol";

/// Misma idea que el test que demostraba la vulnerabilididad, pero ahora apuntando al contrato  fixeado
contract LibertifyVaultFixedTest is Test {
    function test_Exploit_FallaContraElFix() public {
        Router router = new Router();
        LibertifyVaultFixed vault = new LibertifyVaultFixed(router);
        EjecutorHonesto honesto = new EjecutorHonesto();
        address alice = makeAddr("alice");
        vm.deal(alice, 100 ether);

        vm.prank(alice);
        vault.deposit{value: 100 ether}(address(honesto));

        // El atacante es el mismo contrato. Tiene la misma ABI (`deposit`, `exit`), por eso el cast.
        EjecutorMalicioso atacante = new EjecutorMalicioso{value: 200 ether}(LibertifyVault(payable(address(vault))));

        // El depósito de adentro choca con el lock, y el revert sube hasta `atacar`.
        vm.expectRevert(LibertifyVaultFixed.ReentrantCall.selector);
        atacante.atacar(100 ether, 100 ether);

        // El ataque no le dejó nada al atacante...
        assertEq(address(atacante).balance, 200 ether, "el atacante no gana nada");
        // ...y el vault sigue funcionando: Alice recupera todo lo que puso.
        vm.prank(alice);
        assertEq(vault.exit(), 100 ether, "Alice recupera sus 100 ETH");
    }
}
