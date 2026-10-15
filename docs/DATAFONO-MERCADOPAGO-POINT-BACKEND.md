# Datáfono (Mercado Pago Point) — qué envía el backend y cómo aplicarlo a Ciervo y Ubitt

**Audiencia:** backend Ciervo / apps Flutter Ciervo y Ubitt  
**Fecha:** 2026-08-25  
**Base API propia:** `https://api.ciervo.club`  
**API adquirente:** `https://api.mercadopago.com`

Este documento separa tres cosas que se mezclan fácil:

1. Lo que **Upli ya implementa** (checkout con token de tarjeta, **sin** datáfono).
2. Lo que **Mercado Pago Point** exige para empujar un cobro a un terminal físico.
3. Cómo **Ciervo** y **Ubitt** deben usarlo (y qué **no** hacer con el NFC plástico).

---

## 1. Conclusión corta

Upli **no se conecta a un datáfono**. El back de Upli cobra en línea: el navegador tokeniza la tarjeta (SDK JS) y el servidor llama `POST /v1/payments` con ese token.

Un datáfono Mercado Pago (Point Smart / Mini / etc.) se controla con **otra API**: órdenes `type: "point"`. El backend **no envía PAN, CVV ni token de tarjeta del cliente** al terminal. Envía **monto + `terminal_id`**. El cliente paga en el Point (chip, banda, contactless bancario o QR del terminal). El resultado llega por **webhook** `order.*`.

El NFC Ciervo **identifica al usuario** (UID). **No** emula Visa/Mastercard en el Point. Si el comercio cobra en Point, el plástico que “salta” en el datáfono es la **tarjeta bancaria del cliente**, no el NFC Ciervo.

---

## 2. Tres modelos de cobro (no mezclar)

| Modelo | Quién toca el plástico | Qué llama el backend | Dónde está hoy |
|--------|------------------------|----------------------|----------------|
| A. Checkout / cardForm (Upli) | Usuario escribe la tarjeta en web | `POST /v1/payments` + `token` | Upli `MercadoPagoController` |
| B. Tarjeta tokenizada (Ciervo/Ubitt) | Usuario ya guardó la tarjeta en la app | `POST /v1/payments` + customer/card o token | `ParentCardMercadoPagoProvider` |
| C. Datáfono Point (PDV) | Cliente acerca **tarjeta bancaria** al Point del comercio | `POST /v1/orders` `type=point` | **No implementado** en Ciervo |

Ciervo NFC (`POST /api/nfc/payments/quote` → `intent` → `confirm`) es un **orquestador interno** (wallet / MP / tarjeta guardada). No empuja órdenes al Point.

---

## 3. Qué hace Upli hoy (referencia de código)

Rutas (`routes/web.php`):

- `GET  /payment/mercadopago/pay?payment_id=` → vista con SDK JS
- `POST /payment/mercadopago/make-payment` → cobra
- `GET  /payment/mercadopago/success` → marca `is_paid`

### 3.1 Front (SDK) — tokeniza, el back no ve el PAN

En `payment-view-marcedo-pogo.blade.php` el SDK `mercadopago.cardForm()` genera un `token`. El `fetch` al back envía:

```json
{
  "token": "<card_token del SDK>",
  "issuerId": "...",
  "paymentMethodId": "visa | master | ...",
  "transactionAmount": 12345.67,
  "installments": 1,
  "payer": {
    "email": "cliente@...",
    "identification": { "type": "RUT|CC|...", "number": "..." }
  }
}
```

El `payment_id` de Upli va en query (`PaymentRequest` UUID). **No hay `terminal_id`.**

### 3.2 Back Upli — qué manda a Mercado Pago

`MercadoPagoController::make_payment`:

1. `SDK::setAccessToken($config->access_token)` (live o test según `payment_config`).
2. Construye `MercadoPago\Payment` y llama `save()` → internamente **`POST https://api.mercadopago.com/v1/payments`**.

Campos que el SDK PHP rellena:

| Campo Upli | Destino MP | Notas |
|------------|------------|--------|
| `transactionAmount` | `transaction_amount` | float |
| `token` | `token` | token de una sola vez (PCI) |
| `description` | `description` | si viene en el request |
| `installments` | `installments` | int |
| `paymentMethodId` | `payment_method_id` | ej. `visa`, `master` |
| `issuer` | `issuer_id` | banco emisor |
| `payer.email` | `payer.email` | |
| `payer.identification` | `payer.identification` | tipo + número |

Respuesta que Upli usa:

```json
{ "status": "approved|rejected|...", "status_detail": "...", "id": 123456789, "error": "..." }
```

Si `status == approved`, guarda `transaction_id` en `payment_requests`. El `success` pone `is_paid = 1` y dispara `success_hook`.

**No hay:** listado de terminales, `X-Idempotency-Key` en Upli, webhook MP, `external_reference` estable, ni modo PDV.

Eso sirve para **cobrar una tarjeta online**. No sirve para **encender el datáfono**.

---

## 4. Qué hay que enviar para un datáfono Point

Documentación: [Crear orden Point](https://www.mercadopago.cl/developers/es/reference/in-person-payments/point/orders/create-order/post).

### 4.1 Prerrequisitos

- Access token de la **cuenta Mercado Pago dueña del Point** (en marketplace: a menudo token de **oauth del comercio**, no el de la plataforma Ciervo).
- Terminal en modo **PDV** (no STANDALONE). `GET /terminals/v1/list` debe devolver `operating_mode: PDV`.
- `terminal_id` exacto: `{TIPO}__{SERIAL}` con **doble guion bajo**. Ejemplo: `NEWLAND_N950__N950NCB801293324`.
- Header obligatorio `X-Idempotency-Key` (UUID por intento de cobro).
- El Point **no puede tener otra orden en cola** (`already_queued_order_for_terminal`).

### 4.2 Listar terminales (back del comercio)

```http
GET https://api.mercadopago.com/terminals/v1/list?limit=50&offset=0
Authorization: Bearer <ACCESS_TOKEN del dueño del Point>
```

Respuesta típica:

```json
{
  "data": {
    "terminals": [
      {
        "id": "NEWLAND_N950__N950NCB801293324",
        "pos_id": 47792476,
        "store_id": "47792478",
        "external_pos_id": "SUC0101POS",
        "operating_mode": "PDV"
      }
    ]
  },
  "paging": { "total": 1, "offset": 0, "limit": 50 }
}
```

Guardar `id` en BD del comercio Ciervo (`BUSINESS_POINT_TERMINAL` o similar). **Nunca** inventar el id.

### 4.3 Crear orden en el datáfono — el payload que importa

```http
POST https://api.mercadopago.com/v1/orders
Authorization: Bearer <ACCESS_TOKEN>
Content-Type: application/json
X-Idempotency-Key: 4bf5215f-6334-4fbe-ac23-48550da18165
```

```json
{
  "type": "point",
  "external_reference": "ciervo-nfc-INTENT123",
  "expiration_time": "PT5M",
  "description": "Ciervo Cafe Central",
  "transactions": {
    "payments": [
      { "amount": "12500" }
    ]
  },
  "config": {
    "point": {
      "terminal_id": "NEWLAND_N950__N950NCB801293324",
      "print_on_terminal": "seller_ticket"
    },
    "payment_method": {
      "default_type": "credit_card"
    }
  }
}
```

Reglas de campos:

| Campo | Qué poner | Cuidado |
|-------|-----------|---------|
| `type` | siempre `"point"` | Otro valor no va al datáfono |
| `transactions.payments[].amount` | **string**. En Chile/Colombia MP pide **entero sin decimales** (CLP/COP) | No mandar `12500.50` en CLP |
| `config.point.terminal_id` | id de `/terminals/v1/list` | 403 si el token no es dueño del Point |
| `external_reference` | id interno Ciervo (máx 64, `[A-Za-z0-9_-]`, **sin PII**) | Para conciliar webhook |
| `expiration_time` | ISO-8601 duration `PT30S` … `PT3H` | Default ~15 min |
| `print_on_terminal` | `seller_ticket` o `no_ticket` | |
| `payment_method.default_type` | opcional: `credit_card`, `debit_card`, `qr`, `cash`, `voucher_card` | Si se omite, el Point deja elegir |

**No se envía:** `token` de tarjeta del usuario Ciervo, UID NFC, PAN, `payer.email` del cliente. El Point no selecciona la Mastercard tokenizada de Ciervo.

Éxito HTTP **201**, `status: "created"`. El cobro **aún no está aprobado**. El monto aparece en el Point; el cliente paga ahí.

### 4.4 Respuesta de creación

```json
{
  "id": "ORD00001111222233334444555566",
  "type": "point",
  "status": "created",
  "status_detail": "created",
  "country_code": "CL",
  "external_reference": "ciervo-nfc-INTENT123",
  "processing_mode": "automatic",
  "config": {
    "point": { "terminal_id": "NEWLAND_N950__N950NCB801293324" }
  },
  "transactions": {
    "payments": [
      { "id": "PAY01J67CQQH5904WDBVZEM4JMEP3", "amount": "12500", "status": "created" }
    ]
  }
}
```

Persistir: `order_id` (`ORD…`), `payment_id` (`PAY…`), `external_reference`, `terminal_id`, intent Ciervo.

### 4.5 Cancelar

```http
POST https://api.mercadopago.com/v1/orders/{order_id}/cancel
Authorization: Bearer <ACCESS_TOKEN>
X-Idempotency-Key: <uuid nuevo>
```

Solo si `status=created`. Si ya está `at_terminal`, cancelar **en el aparato**. 409 `cannot_cancel_order` / `already_queued_order_for_terminal`.

### 4.6 Webhook (fuente de verdad)

Suscribir tópico **order** (no solo `payment`) en el dashboard MP de esa cuenta.

Eventos típicos: `order.processed`, `order.canceled`, etc.

El back Ciervo debe:

1. Validar firma (`x-signature` + `x-request-id`) como ya hace `MercadoPagoPaymentProvider.ParseWebhook` para payments.
2. Leer `data.id` = order id.
3. `GET /v1/orders/{id}` (no confiar solo en el body).
4. Mapear estado → intent interno + recibo.

Estados que hay que manejar (nombres oficiales varían; consultar GET order): `created` → `at_terminal` → `processed` / `canceled` / `expired` / `failed`.

**No usar polling como camino feliz.** Consultar GET solo para reconciliar si el webhook se retrasa.

### 4.7 Errores que el back debe traducir

| HTTP | Código MP | Qué hacer |
|------|-----------|-----------|
| 400 | `empty_required_header` | Falta `X-Idempotency-Key` |
| 403 | `forbidden_checking_terminal_owner` | Token incorrecto o Point de otra cuenta |
| 409 | `already_queued_order_for_terminal` | Cancelar/esperar la orden previa |
| 409 | `idempotency_key_already_used` | Misma key con body distinto |

---

## 5. Cómo encaja con Ciervo (comercio)

### 5.1 Lo que ya existe (no es Point)

Flujo NFC comercio:

```http
POST /api/nfc/payments/quote
POST /api/nfc/payments/intent
POST /api/nfc/payments/{paymentIntentId}/confirm
```

Cobro real: saldo wallet, preferencia checkout MP, o `POST /v1/payments` con tarjeta guardada. El “acercá al datáfono” de la UI es **mensaje de producto**, no una llamada al Point.

Tarjetas: `POST /api/payment-methods` + NFC físico `POST /api/wallet/cards/{cardId}/physical-nfc`.

### 5.2 Flujo Point que sí hay que construir

Hay **dos productos distintos**. Hay que elegir (pueden coexistir):

#### Flujo C1 — Caja Ciervo empuja el Point (recomendado para el comercio)

El cajero (app comercio / panel) arma el cobro. El cliente paga **cualquier Visa/MC/débito** en el Point, como hoy.

```
Cajero elige sucursal + terminal
  → POST /api/businesses/{id}/point/orders   (Ciervo)
     body: { terminalId, amount, currency, description, idempotencyKey }
  → Ciervo POST MP /v1/orders type=point
  → Point muestra el monto
  → Cliente acerca tarjeta bancaria / inserta chip / QR Point
  → Webhook order.processed
  → Ciervo marca pago + recibo + comisión
```

Esto **no usa** el NFC Ciervo. Es el datáfono de verdad.

Endpoints internos (caja comercio, policy `BusinessOrAdmin`):

```http
GET  /api/businesses/{businessId}/point/terminals
POST /api/businesses/{businessId}/point/orders
POST /api/businesses/{businessId}/point/orders/{id}/cancel
GET  /api/businesses/{businessId}/point/orders/{id}
```

Body create:

```json
{
  "terminalId": "NEWLAND_N950__N950NCB801293324",
  "amount": 12500,
  "currency": "CLP",
  "description": "Mesa 4",
  "idempotencyKey": "biz-42-20260825-0001",
  "printOnTerminal": "seller_ticket"
}
```

OAuth: el `access_token` debe ser del **comercio** (cuenta que tiene el Point). La plataforma Ciervo no puede usar su token de recargas wallet para empujar el Point del café.

#### Flujo C2 — NFC Ciervo + cobro tokenizado (ya casi está)

El cliente se identifica con UID. El back cobra la tarjeta **guardada** con `/v1/payments` (como Upli, pero con customer/card). **El Point no interviene.**

```
Lector/app comercio lee UID
  → quote + intent + (aprobación Master si kids)
  → confirm → ParentCardMercadoPagoProvider / wallet
```

El body conceptual de `pago kids y pass.md`:

```json
{
  "nfcUid": "CIERVO-NFC-8F92A71C",
  "terminalId": "MP_POINT_83921",
  "amount": 12500,
  "currency": "CLP",
  "idempotencyKey": "point-20260825-0001"
}
```

`terminalId` aquí sería **solo contexto** (en qué caja ocurrió). **No** implica `POST /v1/orders` salvo que producto quiera **además** imprimir ticket en el Point (dos cobros = prohibido). O cobrás por token **o** por Point, no ambos.

#### Lo que MP no hace (validar con ellos antes de venderlo)

Acercar el **plástico NFC Ciervo** al Point y que el Point cobre la Mastercard ••••4582 tokenizada **no está soportado** por la Orders API. Point cobra el plástico EMV que el cliente acerca, o QR/efectivo del terminal.

### 5.3 Implementación backend Ciervo (capa)

Reutilizar:

- `IPaymentCountryService` / token por país (`CO` / `CL`).
- `X-Idempotency-Key` (ya en preferencias y cards).
- Webhooks + `external_reference`.
- `PaymentIntent` + recibos.

Nuevo:

- `IMercadoPagoPointProvider`: `ListTerminals`, `CreateOrder`, `GetOrder`, `CancelOrder`.
- Tabla terminales por `BUSINESS_ID` + `MP_USER_ID`.
- Tabla `POINT_ORDER` ligada a `PAYMENT_INTENT`.
- Ampliar `ParseWebhook` para tópico `order` (hoy está pensado en `payment`).

País: misma regla que NFC — **país del comercio**. Cross-border MP sigue bloqueado (`CROSS_BORDER_NOT_SUPPORTED`).

---

## 6. Cómo encaja con Ubitt (viajes)

Hoy (`UBITT-BACKEND-PAGOS-VIAJE.md`):

| `paymentMethod` | Mecanismo |
|-----------------|-----------|
| 1 | Wallet / NFC Pass-Kids-Move |
| 2 | Efectivo |
| 3 | Tarjeta guardada → `/v1/payments` |
| 10 | Checkout MP preferencia |

**El conductor no debe** leer el NFC del pasajero ni usar un Point para “cobrar el viaje como datáfono del pasajero”.

Aplicación correcta:

1. **Pasajero paga digital** (tarjeta o checkout): igual que ahora. No hay Point.
2. **Efectivo:** el conductor puede **opcionalmente** tener un Point **personal** (cuenta MP del conductor) y empujar `POST /v1/orders` por el **total del viaje** si producto lo habilita. Eso es “el pasajero paga en el datáfono del conductor”, no NFC Ciervo.
3. Si se habilita Point al conductor:
   - Token OAuth del **conductor**, no de Ciervo plataforma.
   - `external_reference` = `move-trip-{paymentIntentId}` (mismo patrón que checkout).
   - Webhook `order.processed` → mismo camino que `MovePaymentService` cuando el checkout aprueba (pasa a Searching / confirma pago).
   - Comisión / neto al wallet: igual que tarjeta (el dinero entra a MP del conductor o a marketplace según contrato MP; **definir split** con legal/MP antes de codear).

No copiar el flujo de caja de café al trip: no hay `merchantId` de restaurante; hay `tripId` + `driverId`.

---

## 7. Mapeo Upli → Ciervo (si reutilizás ideas, no el código PHP)

| Upli | Ciervo / Ubitt |
|------|----------------|
| `payment_requests.id` UUID | `PaymentIntent` + `external_reference` |
| Token SDK → `/v1/payments` | Ya está en `ParentCardMercadoPagoProvider` |
| `access_token` de settings | Token **por país** y, para Point, **por comercio/conductor** |
| Sin idempotency | Obligatorio en Point y ya usado en preferencias |
| Success hook síncrono | Webhook + GET order |
| CardForm web | Flutter: tokenizar con SDK MP nativo / brick; Point: **sin** cardForm |

Para datáfono, **no portes** `make_payment`. Porta el patrón de: token de cuenta, idempotencia, referencia externa, y añade Orders API.

---

## 8. Secuencia Point (caja)

```
App comercio                         Backend Ciervo                      Mercado Pago                         Point
     |                                     |                                  |                                 |
     | GET terminals                       |                                  |                                 |
     |------------------------------------>| GET /terminals/v1/list           |                                 |
     |                                     |--------------------------------->|                                 |
     |                                     |<---------------------------------|                                 |
     |<------------------------------------|                                  |                                 |
     | POST point/orders                   |                                  |                                 |
     | {terminalId, amount, idempotency}   |                                  |                                 |
     |------------------------------------>| POST /v1/orders type=point       |                                 |
     |                                     | X-Idempotency-Key                |                                 |
     |                                     |--------------------------------->|  empuja monto ------------------>|
     |                                     | 201 ORD… status=created          |                                 |
     |<---- orderId, status=created -------|                                  |                                 |
     |                                     |                                  |     cliente paga en terminal    |
     |                                     | webhook order.processed          |                                 |
     |                                     |<---------------------------------|                                 |
     |                                     | GET /v1/orders/ORD…              |                                 |
     |                                     |--------------------------------->|                                 |
     | push / polling GET order            | recibo + intent succeeded        |                                 |
     |<------------------------------------|                                  |                                 |
```

---

## 9. Checklist de implementación

### Ciervo comercio (Point)

- [x] `GET/POST /api/businesses/{id}/point/*` + tablas `BUSINESS_POINT_TERMINAL` / `POINT_ORDER`
- [x] Webhook `order` / ids `ORD…` (no llama `/v1/payments`)
- [ ] OAuth MP de la **cuenta dueña del Point** (hoy usa el access token del país de Ciervo: `ciervo-mp-cl/co-access-token`). Si el Point es de otra cuenta MP → `POINT_TERMINAL_OWNER`
- [x] Terminal en PDV; persistir `terminal_id`
- [x] `CreateOrder` + cancel + webhook `order`
- [x] Un cobro = una orden Point (no mezclar con `/v1/payments` token)
- [x] Recibo y conciliación con `external_reference` `point-{intentId}`

### Ciervo NFC / Kids / Pass

- [ ] Seguir quote → intent → confirm
- [ ] No documentar “acercá el NFC Ciervo al Point como Mastercard”
- [ ] Umbrales PIN / biometría / Master (ya en payment-sources)

### Ubitt

- [ ] Viaje: tarjeta y checkout actuales
- [ ] Point solo si hay producto “datáfono del conductor” + token del conductor
- [ ] Nunca `POST /v1/orders` desde el lector NFC del conductor

### Legal / MP

- [ ] Confirmar Chile y Colombia: Orders API Point habilitada en esas cuentas
- [ ] IVA (`taxes.payer_condition`) según país
- [ ] Split marketplace vs cobro en cuenta del comercio

---

## 10. Referencias internas

- Upli: `back/upli-web-recovery/app/Http/Controllers/Gateway/MercadoPagoController.php`
- Upli: `resources/views/payment-views/payment-view-marcedo-pogo.blade.php`
- Ciervo cobro token: `Business/Services/FamilyPayments/ParentCardMercadoPagoProvider.cs`
- Ciervo checkout: `Business/Services/MercadoPagoPaymentProvider.cs` (`/checkout/preferences`)
- Ciervo NFC: `Business/Services/UniversalNfcPaymentService.cs`
- Concepto previo: `docs/pago kids y pass.md` (sección 12–14)
- Viajes: `docs/UBITT-BACKEND-PAGOS-VIAJE.md`
- Contrato NFC app: `docs/CIERVO-APP-TELEFONO-Y-NFC-PAGO.md`

MP:

- [Crear orden Point](https://www.mercadopago.cl/developers/es/reference/in-person-payments/point/orders/create-order/post)
- [Listar terminales](https://www.mercadopago.com.br/developers/en/reference/in-person-payments/point/terminals/get-terminals/get)
- [Cancelar orden](https://www.mercadopago.cl/developers/es/reference/in-person-payments/point/orders/cancel-order/post)
- [Procesar pagos Point](https://www.mercadopago.cl/developers/es/docs/mp-point/payment-processing)

---

## 11. Contrato Flutter (caja comercio)

Base: `https://api.ciervo.club`  
Auth: JWT `BusinessOrAdmin` (mismo que panel / PIN). Envelope `{ status, value, msg, errorCode, field }`.

```http
GET  /api/businesses/{businessId}/point/terminals
POST /api/businesses/{businessId}/point/orders
GET  /api/businesses/{businessId}/point/orders/{id}
POST /api/businesses/{businessId}/point/orders/{id}/cancel
```

Crear orden:

```json
{
  "terminalId": "NEWLAND_N950__N950NCB801293324",
  "amount": 12500,
  "currency": "CLP",
  "description": "Mesa 4",
  "idempotencyKey": "biz-42-20260825-0001",
  "printOnTerminal": "seller_ticket"
}
```

`amount` entero (CLP/COP). `terminalId` con doble guion bajo, copiado de `GET terminals` (`operatingMode: PDV`, `canCharge: true`).

Tras el POST, el Point muestra el monto. No hace falta token de tarjeta. Polling: `GET orders/{id}` cada 2–3 s **solo** si el webhook tarda; la fuente de verdad es `POST /api/payments/webhooks/mercadopago` con `topic=order` / `data.id=ORD…`.

Errores: `POINT_ORDER_QUEUED` (409, hay otra orden en el aparato), `POINT_TERMINAL_OWNER` (403, el token MP no es dueño del Point), `POINT_IDEMPOTENCY` (409), `FORBIDDEN`.

