// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

// =============================================================================================
// LibertifyVaultFixed: LibertifyVault con un lock de reentrancy en `deposit` y en `exit`.
// El lock vive en transient storage para evitar costo de storage: se borra solo al terminar la transacción y
// cada acceso cuesta 100 de gas: +345 en `deposit` y +276 en `exit` (outputs/gas-report.txt).

//
// Implementación base: `ReentrancyGuardTransient` de OpenZeppelin Contracts v5.4.0
//   https://github.com/OpenZeppelin/openzeppelin-contracts/blob/v5.4.0/contracts/utils/ReentrancyGuardTransient.sol
// Se usa el mismo slot y la misma lógica. La diferencia es que OpenZeppelin accede al slot a
// través de su librería `TransientSlot`, y acá se escribe `tload`/`tstore` directo.

// Por qué un lock y no CEI: Tenemos entendido que en el contrato original el resultado de las shares dependen de
// `returnAmount`, lo que devuelve la llamada externa. Por eso decidimos usar un lock directamente: impide que alguien entre entre la foto de
// `nav` y la lectura de `totalSupply`.
//
// El único cambio respecto de LibertifyVault es el modificador `nonReentrant`.
//
// Lo que el lock no nos protege: las vistas. Durante el swap, el saldo del vault ya no incluye el
// depósito pero `totalSupply` todavía no cambió, así que el valor de una share se ve más bajo
// de lo que es. Un protocolo externo que lo lea en ese momento (read-only reentrancy) ve un
// precio falso. Acá no hay ninguna vista de precio, pero un vault real la tendría.
// =============================================================================================

import {IRouter} from "./LibertifyVault.sol";

contract LibertifyVaultFixed {
    IRouter public immutable router;

    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;

    //
    // El transient storage es un espacio aparte del storage común, organizado igual: 2^256
    // slots de 32 bytes, todos en 0 al empezar cada transacción.
    // Solidity 0.8.26 todavía no tiene variables `transient`, así que no asigna el slot solo: lo
    // elegimos nosotros y lo usamos con `tload`/`tstore`.
    // Nota: esto es medio jugado. En assembly el compilador no chequea nada (ni el slot ni que el
    // lock se libere), y él mismo avisa que el transient storage mal usado rompe la
    // composabilidad (warning 2394, outputs/build-warnings.txt).

    // Por qué un hash y no el slot 0: si dos partes del código (este contrato, uno que herede de
    // él, una librería) usaran el mismo slot para cosas distintas, se pisarían entre sí. Un slot
    // derivado de un nombre único hace que esa colisión sea prácticamente imposible.
    // convención de ERC-7201 ("namespaced storage"), la misma que usa OpenZeppelin:
    //   keccak256(abi.encode(uint256(keccak256("openzeppelin.storage.ReentrancyGuard")) - 1)) & ~bytes32(uint256(0xff))

    // Acá usamos solo un slot con un único propósito así que slot 0 también andaría; usamos el de
    // OpenZeppelin para que siga la implementación de referencia, no vayamos a obviar algún problema de seguridad
    // Ya de por sí estamos medio al borde jugando con assembly jeje
    bytes32 private constant LOCK_SLOT = 0x9b779b17422d0df92223018b32b4d1fa46e071723d6817e2486d003becc55f00;

    error ZeroDeposit();
    error TransferFailed();
    error ReentrantCall(); // FIX

    /// FIX: si alguien vuelve a entrar mientras `deposit` o `exit` están en curso, revierte..
    modifier nonReentrant() {
        uint256 locked;
        assembly {
            locked := tload(LOCK_SLOT) // 1. ¿hay una llamada en curso? (0 = no)
        }
        if (locked != 0) revert ReentrantCall();
        assembly {
            tstore(LOCK_SLOT, 1) // 2. marca "en curso": desde acá, cualquier reentrada revierte
        }
        _;
        assembly {
            // 3. libera el lock. El transient se borra solo al terminar la transacción, pero hay
            //    que liberarlo igual: si no, una segunda llamada legítima dentro de la MISMA
            //    transacción (por ejemplo, un contrato que deposita dos veces seguidas) revertiría.
            tstore(LOCK_SLOT, 0)
        }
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
