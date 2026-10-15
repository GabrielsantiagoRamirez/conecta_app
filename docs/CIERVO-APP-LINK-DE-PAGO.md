# Motor de pago (link / QR / PIN) — App móvil Ciervo

**Audiencia:** Flutter app Ciervo  
**Fecha:** 2026-08-23  
**Base:** `https://api.ciervo.club`  
**Envelope:** `{ status, value, msg, errorCode }` · JSON camelCase · JWT Bearer

## Colores (obligatorio)

Los mockups de referencia (Mastercard naranja, top-up azul, FamZoo verde, ride púrpura, “Get Paid” verde) **no definen la paleta**.

La app Ciervo debe usar **únicamente los colores ya predeterminados** en su Theme / design system (primario, acentos, fondos, textos, estados de error/éxito). No introducir naranjas, morados o verdes de las capturas. Iconos de WhatsApp / Mail / etc. sí pueden usar el color de cada red al compartir.

Botones Pagar / Continuar / Copiar y compartir = color primario Ciervo. QR con marcadores en el color de marca Ciervo, no azul genérico.

## Qué cambió

Un solo motor `PAYMENT_ENGINE_REQUEST` cubre:

| mode | Nombre | Uso en Ciervo |
|------|--------|----------------|
| 1 | PAY | Pagar ahora (wallet del usuario) |
| 2 | PAY_FOR_ME | Paga por mí |
| 3 | AUTHORIZE_ME | Autorízame (tutor / tercero) |
| 4 | REQUEST_PAYMENT | Solicitar pago / “Get paid” / cobro P2P |

Orígenes: `USER`, `MERCHANT`, `KIDS`, `GROUP`, `CHAT`, `QR`, `NFC`, `MARKETPLACE`.  
Métodos: `WALLET` (ejecución actual), más `QR` / `PIN` / `NFC` como **canal de entrega** del mismo cobro.  
No hay integración Mastercard MPQR real: el QR/link/PIN apuntan al motor interno de wallet Ciervo.

Las APIs viejas `/api/payment-requests` (Paga por mí / Kids) **siguen vivas**. Flujos nuevos de cobro universal deben usar este motor.

## Pantallas a implementar (layout de referencia, colores Ciervo)

1. **Escanear QR o ingresar Merchant ID / PIN** — cámara + teclado. QR dinámico trae monto; estático o ID pide monto.
2. **Confirmar pago** — comercio/persona, monto, medio (wallet / tarjeta guardada), CTA Pagar.
3. **Solicitar pago** — monto, concepto, a quién (contacto / @usuario / código Ciervo), “pagar a” wallet.
4. **Compartir cobro** — QR grande, nombre, `payUrl`, copiar, share sheet (WhatsApp, SMS, etc.), PIN opcional.
5. **Inbox de solicitudes** — pendientes de pagar / autorizar (tipo FamZoo “Approve This?”): motivo, monto editable solo si el backend lo permite, aprobar o rechazar.
6. **Kids** — el menor crea `origin=KIDS` `authorizationType=PARENT`; el tutor ve `authorizations/pending`. El niño **nunca** usa la contraseña del padre.

## API autenticada — `/api/v1/payments/requests`

| Método | Ruta | Quién |
|--------|------|--------|
| POST | `/api/v1/payments/requests` | Crear |
| GET | `/api/v1/payments/requests/inbox` | Te pidieron pagar |
| GET | `/api/v1/payments/requests/sent` | Tú creaste |
| GET | `/api/v1/payments/requests/authorizations/pending` | Debes autorizar |
| GET | `/api/v1/payments/requests/{id}` | Detalle (marca visto) |
| POST | `/api/v1/payments/requests/{id}/authorize` | Autorizar |
| POST | `/api/v1/payments/requests/{id}/reject` | Body `{ "reason": "..." }` |
| POST | `/api/v1/payments/requests/{id}/pay` | Wallet pagador → beneficiario |
| POST | `/api/v1/payments/requests/{id}/cancel` | Solo creador |
| POST | `/api/v1/payments/requests/{id}/amount` | `{ "amount": 9000, "isFinal": true }` |

### Crear — body

```json
{
  "mode": 4,
  "origin": "USER",
  "paymentMethod": "WALLET",
  "authorizationType": "NONE",
  "payerUsername": "maria",
  "payerCiervoUserCode": null,
  "amount": 20000,
  "currency": "COP",
  "concept": "Cena",
  "generatePin": true,
  "expiresInMinutes": 1440
}
```

`mode` 1 PAGAR, 2 PAGA POR MÍ (`payerUsername` = quien paga), 3 AUTORÍZAME (`authorizerUserId`), 4 SOLICITAR (`payer*` = destinatario del cobro).

### `value` (solicitud)

`id, publicCode, securityToken, pinCode, payUrl, qrPayload, mode, modeName, origin, paymentMethod, authorizationType, creatorUserId, payerUserId, beneficiaryUserId, authorizerUserId, businessId, *Name, amount, estimatedAmount, finalAmount, currency, concept, status, statusName, expiresAt, createdAt, paidAt, paymentReceiptId`

`payUrl`: `https://ciervo.club/pay/{securityToken}`  
`qrPayload`: `CIERVO:PAY:{securityToken}`  
NFC: escribir el mismo `qrPayload` (o el URL).

### Estados `status`

0 CREATED · 1 SENT · 2 VIEWED · 3 PENDING · 4 REQUIRES_AUTHORIZATION · 5 AUTHORIZED · 6 PROCESSING · 7 PAID · 8 REJECTED · 9 CANCELLED · 10 EXPIRED · 11 FAILED · 12 INSUFFICIENT_FUNDS · 13 BLOCKED

ErrorCodes: `NOT_FOUND`, `FORBIDDEN`, `EXPIRED`, `REQUIRES_AUTHORIZATION`.

## Público (sin JWT)

| Método | Ruta |
|--------|------|
| GET | `/api/v1/payments/pay/{token}` |
| POST | `/api/v1/payments/qr/resolve` body `{ "payload": "CIERVO:PAY:...", "token": "...", "pin": "123456" }` |

La app abre el link → resolve → si `requiresLogin` y no hay sesión, login → `POST .../pay` con el `id` (obtener por inbox o volviendo a crear sesión y resolve + match por `publicCode`). Tras login, GET detalle si el usuario es el pagador.

PIN de 6 dígitos si `generatePin: true`.

## Recargas (Top up)

Este motor **no** recarga wallet. Recargas siguen las APIs de wallet / Mercado Pago ya existentes. La pantalla tipo “Bank Transfer / PayPal” es UI de recarga, no de link de pago.

## Checklist Flutter Ciervo

- [ ] Theme Ciervo en todas las pantallas nuevas  
- [ ] Scanner + entrada manual ID/PIN  
- [ ] Crear cobro + QR + share + copy  
- [ ] Inbox pagar / autorizar / rechazar  
- [ ] Kids: autorizador = tutor  
- [ ] Deep link `https://ciervo.club/pay/{token}`  
- [ ] NFC mismo payload  
- [ ] No calcular comisiones en el cliente  
