# Ciervo Club — Kids/Pass (pagos y NFC)

Esto **no** es el lanzamiento de Ubitt. Son cambios de **Ciervo Club** (wallet / familia).

## 1. Kids / Pass: sin transferencias P2P

La cuenta Kids/Pass no transfiere saldo (usuario, ID Ciervo, teléfono, QR personal, NFC entre personas, otra Kids/Pass, retiro).

Sí puede: pedir recarga al tutor, pedir que el tutor pague un comercio, pagar comercios autorizados con saldo, ver saldo e historial.

API: preview/transfer → `errorCode: TRANSFERS_NOT_ALLOWED`. Motor de pagos: Kids no usa `mode=1`.

## 2. Recarga y pago: no saltar a tarjeta de respaldo

Si el saldo no alcanza: no cobrar en silencio la tarjeta de respaldo. Recarga o pago explícito del tutor.

QR Kids: `INSUFFICIENT_FUNDS` o espera de tutor (`WaitingParent`), no `PaymentSuccess` por fallback.

La recarga del tutor usa la **wallet del tutor**.

## 3. Asociación NFC — titular vs tarjeta digital

Al asociar, el tutor registra nombre, apellido, tipo y nº de documento, edad, género.

La tarjeta digital **solo** muestra: primer nombre, primer apellido, `@usuario`, tipo Kids/Pass, ID Ciervo, estado.

`POST /api/wallet/cards/{id}/physical-nfc`: `holderFirstName`, `holderLastName`, `holderDocumentType`, `holderDocumentNumber`, `holderAge`, `holderGender`.
