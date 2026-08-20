# CIERVO Master + Kids — Blueprint Backend → Flutter (Producción)

**Base URL prod:** `https://api.ciervo.club`  
**Alias Cloud Run:** `https://ciervo-backend-613568140358.southamerica-east1.run.app`  
**Fecha:** 2026-08-19  
**Auth:** `Authorization: Bearer {accessToken}` salvo donde se indique  
**Envelope:** `{ status, value, msg }` · JSON camelCase

---

## 0. Resumen ejecutivo (auditoría backend)

El blueprint que planteaste es **correcto como arquitectura objetivo**. El backend **ya tiene la mayoría de capacidades por dominio**, pero **no como un solo motor monolítico** llamado `CiervoOperation`. Hoy funciona como **monolito modular**: cada feature (Move, Kids, Marketplace, PIN, NFC…) tiene su servicio, y comparten piezas (`PaymentIntent`, `WalletHold`, Shield Kids, historial financiero).

### Qué está COMPLETO en backend

| Capa | Estado | Notas |
|------|--------|-------|
| Identidad (IdCiervo, @user, login, refresh) | ✅ | `/api/auth/*`, `/api/users/me` |
| Wallet + transferencias + favoritos | ✅ | `/api/wallet/*` |
| Historial financiero usuario | ✅ | `/api/financial-history` |
| QR universal resolve/validate | ✅ | `/api/qr/resolve` |
| Buscador global unificado | ✅ | `/api/search` |
| Geo autocomplete (Move) | ✅ | `/api/geo/autocomplete` — param **`q`** |
| Marketplace discover/compra/reserva | ✅ | `/api/marketplace/*` (pago wallet) |
| Delivery completo | ✅ | `/api/delivery/*` (sin HELD wallet) |
| Tickets v1 | ✅ | `/api/v1/tickets/*`, `/api/v1/events/*` |
| Vakupli + contactos + extra slots | ✅ | `/api/vakupli/*` |
| Move pasajero/conductor + hold wallet | ✅ | `/api/v1/move/*` |
| PIN / Paga PIN con hold | ✅ | `/api/pins/*`, `/api/payments/pin` |
| Pay Tap / NFC universal | ✅ | `/api/nfc/payments/*`, `/api/wallet/nfc/*` |
| Atorizame (commerce authorization) | ✅ | `/api/commerce/payment-authorizations` |
| Cuentas respaldo (tarjetas tutor) | ✅ | `/api/family/payment-methods/cards` |
| **CIERVO Kids + Shield + token 3 min** | ✅ | Flujo Enterprise V2 (detalle §8) |
| FX / conversión | ✅ | `/api/exchange-rates/convert` |

### Qué está PARCIAL (mobile debe adaptarse)

| Capa | Gap | Qué hacer en Flutter |
|------|-----|---------------------|
| Motor `CiervoOperation` único | No existe entidad única | Usar **`/api/platform/*`** (nuevo) + tipos por módulo |
| Authorization Engine central | PIN/OTP/aprobaciones distribuidas | Llamar **`POST /api/platform/operations/preview`** antes de cobrar |
| Risk Engine automático global | Solo admin + Shield Kids | Usar preview de riesgo; no calcular riesgo en app |
| Ledger doble entrada | Solo `WalletTransaction` log | Consumir historial/recibos del backend |
| Contactos unificados | Wallet + Vakupli + search separados | Una UI; varias APIs según contexto |
| Delivery HELD/RELEASED | Cobro inmediato o cash/NFC | No asumir hold wallet en delivery |
| Parking módulo | Solo filtro `hasParking` | **No implementar flujo parking** hasta nuevo backend |
| IA ejecutando pagos | No permitido | IA solo recomienda; usuario confirma → API |

### Qué se agregó en este deploy (2026-08-19)

1. **Shield obligatorio al crear solicitud Kids pay-for-me** (con `businessId` + GPS).
2. **Preview Shield sin crear solicitud:** `POST /api/v1/kids/shield/preview-payment-request`.
3. **Admin secundario puede aprobar** si Master le da `canApprovePayments`.
4. **Token de pago incluye `qrPayload`** (`ciervo://kids-auth/{token}`).
5. **Fachada plataforma:** `/api/platform/identity/me`, `/api/platform/operations/preview`, `/api/platform/operations/status`.
6. **Migración DB:** `GUARDIAN_CHILD.CAN_APPROVE_PAYMENTS`.

---

## 1. Arquitectura Flutter recomendada

```
lib/
├── core/           # network, storage, security, routing, theme
├── app/            # app.dart, router, dependencies
├── features/       # identity, wallet, payments, authorization, kids, move...
└── shared/         # widgets, extensions
```

### Regla de oro

**Nunca implementes un pago distinto por módulo.** Todos los flujos deben seguir:

```
UI → ActionController/Bloc
   → Preview (platform/operations/preview) [opcional pero recomendado]
   → API del módulo (marketplace, kids, move...)
   → Authorization (PIN/OTP/Master) según preview
   → Poll status (platform/operations/status)
   → Historial (/api/financial-history)
```

### Patrón de estado UI (usar en TODOS los módulos)

```
initial → loading → requiresAuthorization → processing → success | failure
```

---

## 2. CORE — Identidad y sesión

### Login

| Método | Ruta | Body |
|--------|------|------|
| POST | `/api/auth/client/login` | `{ "email", "password" }` o `{ "user", "password" }` |
| POST | `/api/auth/firebase/login` | Firebase token |
| POST | `/api/auth/kid-login` | Credenciales Kids |
| POST | `/api/auth/refresh-token` | `{ "refreshToken" }` |

### Perfil

| Método | Ruta | Notas |
|--------|------|-------|
| GET | `/api/users/me` | **Contrato oficial cliente** (no existe `/api/clients/me`) |
| PUT | `/api/users/me` | Incluye `username` (@user) |
| GET | `/api/wallet/me/ciervo-id` | IdCiervo usuario |
| GET | `/api/platform/identity/me` | Resumen compacto para bootstrap app |

**Respuesta `/api/platform/identity/me`:**
```json
{
  "status": true,
  "value": {
    "userId": 123,
    "ciervoUserCode": "CIERVO-81935499",
    "username": "gabriel",
    "accountKind": "client",
    "roleId": 1,
    "countryCode": "CO",
    "isKid": false,
    "isPrimaryGuardian": true,
    "permissions": ["VIEW_BALANCE", "TRANSFER", "APPROVE_KIDS_PAYMENTS"]
  }
}
```

### Resolver usuarios (transferencias / contactos)

| Método | Ruta |
|--------|------|
| GET | `/api/users/search?q=@gabriel` |
| GET | `/api/wallet/resolve-user/CIERVO-81935499` |
| GET | `/api/wallet/transfer/contacts` |
| GET | `/api/wallet/transfer/favorites` |
| POST | `/api/wallet/transfer/favorites` |

### Dispositivos push

| Método | Ruta |
|--------|------|
| POST | `/api/devices/register` |
| DELETE | `/api/devices/{deviceId}` |

---

## 3. CORE — Motor de operaciones (fachada plataforma)

Flutter **no debe** inventar `CiervoOperation` local como fuente de verdad. Usa la fachada:

### Preview antes de ejecutar

```http
POST /api/platform/operations/preview
Authorization: Bearer {token}
Content-Type: application/json

{
  "type": "TRANSFER",
  "amount": 500000,
  "currency": "COP",
  "businessId": null,
  "receiverUserId": 456
}
```

**Respuesta:**
```json
{
  "status": true,
  "value": {
    "type": "TRANSFER",
    "riskLevel": "MEDIUM",
    "riskScore": 0,
    "blocked": false,
    "authorizationSteps": ["PIN_REQUIRED", "OTP_REQUIRED"],
    "requiresPin": true,
    "requiresOtp": true,
    "requiresBiometric": false,
    "requiresDeviceConfirmation": false
  }
}
```

**Valores `authorizationSteps` posibles:**
- `NO_AUTH_REQUIRED`
- `PIN_REQUIRED`
- `OTP_REQUIRED`
- `BIOMETRIC_REQUIRED` (flag; verificación real es en app + auditoría backend)
- `DEVICE_CONFIRMATION`
- `PARENT_APPROVAL_REQUIRED` (Kids)
- `BLOCKED`

### Consultar estado unificado

```http
GET /api/platform/operations/status?type=PAYMENT_REQUEST&id=123
GET /api/platform/operations/status?type=PAYMENT_INTENT&id=456
GET /api/platform/operations/status?type=TRANSFER&id=789
```

**Tipos soportados hoy:** `PAYMENT_REQUEST`, `PAY_FOR_ME`, `KIDS_PAYMENT`, `PAYMENT`, `PAYMENT_INTENT`, `TRANSFER`.

---

## 4. CORE — Wallet y pagos

### Wallet

| Método | Ruta |
|--------|------|
| GET | `/api/wallet/cards` |
| GET | `/api/wallet/cards/{id}/balance` |
| GET | `/api/wallet/holds` |
| POST | `/api/wallet/transfer/preview` |
| POST | `/api/wallet/transfer` |
| GET | `/api/financial-history` |

### Holds (equivalente HELD/RELEASED)

Estados internos: `Active` → `Captured` | `Cancelled` | `Expired`.

Módulos con hold real: **Move**, **Ciervo PIN**, **Secure Shipment**, **NFC universal**.

---

## 5. CORE — QR

```http
POST /api/qr/resolve        # anónimo — clasifica canal
POST /api/qr/validate
POST /api/qr/redeem
```

Prefijos: `ciervo://qr/`, `ciervo://pay/qr/`, `ciervo://user/CIERVO-########`.

**Kids token QR:** `ciervo://kids-auth/{token}` → comercio llama validate+execute.

---

## 6. CORE — Búsqueda y geo

### Buscador universal

```http
GET /api/search?q=pizza&latitude=4.65&longitude=-74.06&limit=20
GET /api/search?q=carlos&types=people
```

Tipos: `people`, `businesses`, `products`, `promotions`, `services`, `events`, `all`.

### Ciervo Move — autocomplete

```http
GET /api/geo/autocomplete?q=Calle%202%20Mosquera&latitude=4.71&longitude=-74.21&country=CO&limit=8&sessionToken={uuid}
GET /api/geo/place?placeId=ChIJ...&sessionToken={uuid}
```

⚠️ El parámetro es **`q`**, no `input`. Error **"Solicitud inválida"** = HTTP 400 por validación ASP.NET (param mal nombrado o body inválido).

---

## 7. Módulos comerciales — mapa API

### Marketplace

| Flujo | Rutas |
|-------|-------|
| Descubrir | `GET /api/marketplace`, `/highlights`, `/nearby`, `/search` |
| Promoción | `GET /api/marketplace/promotions/{id}` |
| Reserva | `POST /api/marketplace/reservation` → `PUT .../confirm` |
| Compra | `POST /api/marketplace/order` → `POST /api/marketplace/payment` |
| Checkout alias | `POST /api/checkout` |

Pago: **solo wallet Ciervo** hoy.

### Delivery

| Flujo | Rutas |
|-------|-------|
| Cotizar | `POST /api/businesses/{id}/order-quote` |
| Crear | `POST /api/businesses/{id}/delivery-orders` |
| Pagar | `POST /api/delivery/orders/{id}/pay` |
| Courier | `POST /api/delivery/orders/{id}/accept`, `/deliver`, etc. |

Estados: ver `docs/delivery-state-machine.md`. **Sin hold wallet** — no implementar HELD/RELEASED en Flutter para delivery.

### Tickets

| Flujo | Rutas |
|-------|-------|
| Catálogo | `GET /api/v1/events`, `/highlights`, `/nearby` |
| Asientos cine | `GET/POST /api/v1/events/{id}/seats` |
| Comprar | `POST /api/v1/tickets/create` → `POST /api/v1/tickets/pay` |
| Wallet tickets | `GET /api/v1/wallet/tickets` |

Doc: `docs/CIERVO_TICKETS_MOBILE.md`.

### Pinduck / PIN

| Flujo | Rutas |
|-------|-------|
| Crear PIN | `POST /api/pins` |
| P2P | `POST /api/pins/p2p/verify`, `/p2p/pay` |
| Comercio cobra | `POST /api/payments/pin` |

Estados PIN: `Created` → `FundsHeld` → `Completed` | `Expired` | `Cancelled`.

### Atorizame

| Flujo | Rutas |
|-------|-------|
| Comercio solicita | `POST /api/commerce/payment-authorizations?businessId=` |
| Cliente aprueba | `POST /api/commerce/payment-authorizations/{id}/approve` |
| Cotización previa | `POST /api/payment/quote` |

### Pay Tap / NFC

| Flujo | Rutas |
|-------|-------|
| Quote | `POST /api/nfc/payments/quote` |
| Intent | `POST /api/nfc/payments/intent` |
| Confirmar | `POST /api/nfc/payments/{id}/confirm` |
| Wallet NFC | `POST /api/wallet/nfc/sessions` |

Doc: `docs/FLUTTER-PAYMENTS-NFC-CONTRACT.md`.

### Vakupli

Doc: `docs/CIERVO_VAKUPLI_CONTACTS.md`, `docs/VAKUPLY-API-CONTRACT.md`.

### Backup accounts (tarjetas tutor)

| Método | Ruta |
|--------|------|
| POST | `/api/family/payment-methods/cards` |
| POST | `/{cardId}/set-primary` |
| POST | `/{cardId}/set-backup` |

Doc: `docs/FAMILY-PAYMENT-API-CONTRACT.md`.

### Ciervo Move

| Flujo | Rutas |
|-------|-------|
| Tarifa | `POST /api/v1/move/fare/calculate` |
| Solicitar viaje | `POST /api/v1/move/trips` |
| Ofertas | `GET /api/v1/move/trips/{id}/offers` |
| Aceptar | `POST /api/v1/move/trips/{id}/accept/{offerId}` |
| Geo origen/destino | `/api/geo/autocomplete` + `/api/geo/place` |

Estados viaje: `Draft` → `Searching` → `Offered` → `DriverAssigned` → **`PaymentHeld`** → … → `Completed`.

Doc: `docs/CIERVO_MOVE_PRODUCTION_CHECKLIST.md`.

### Parking

**No hay módulo.** Solo filtro `hasParking` en discover. **No construir flujo de reserva/pago parking** hasta nuevo backend.

---

## 8. CIERVO KIDS — Flujo completo (OBLIGATORIO)

### Principio

El menor **nunca paga directo**. Siempre:

```
Kids solicita → Shield valida → Master aprueba → Token 3 min → Comercio valida → Pago → Auditoría
```

Usar **Enterprise V2** como flujo canónico. No mezclar con NFC directo ni Family Payment salvo casos documentados.

### 8.1 Identificar comercio

| Vía | API |
|-----|-----|
| QR | `POST /api/v1/commerce/read-qr` `{ "value": "..." }` |
| ID comercio | `POST /api/v1/commerce/validate-id` `{ "commerceId": 10 }` |
| Buscar | `GET /api/v1/commerce/search?name=McDonald` |

### 8.2 Preview Shield (ANTES de mostrar botón Solicitar)

```http
POST /api/v1/kids/shield/preview-payment-request
Authorization: Bearer {kidToken}

{
  "commerceId": 10,
  "amount": 18900,
  "currency": "COP",
  "latitude": 4.71,
  "longitude": -74.21
}
```

**Respuesta `value` (KidsShieldResultDto):**
```json
{
  "authorized": true,
  "requiresParentApproval": false,
  "merchantActive": true,
  "affiliated": true,
  "ageAllowed": true,
  "scheduleAllowed": true,
  "categoryAllowed": true,
  "geoAllowed": true,
  "dailyLimitAvailable": true,
  "monthlyLimitAvailable": true,
  "balanceAvailable": true,
  "kidsAccountActive": true,
  "admissionReservation": false,
  "ruleMatched": null,
  "displayMessage": null,
  "errorCode": null
}
```

**UI si `authorized=false`:**
- Mostrar `displayMessage`
- Deshabilitar Solicitar / Compartir / Pagar
- Si `errorCode` crítico (ej. `AGE_RESTRICTED`), registrar intento: `POST /api/v1/kids/security/attempt`

**UI si `requiresParentApproval=true`:**
- Permitir solicitar, pero avisar que Master debe aprobar.

**UI si `admissionReservation=true`:**
- Checkbox obligatorio antes de continuar.

### 8.3 Crear solicitud

```http
POST /api/v1/kids/payment-requests
Authorization: Bearer {kidToken}

{
  "businessId": 10,
  "amount": 18900,
  "currency": "COP",
  "description": "Almuerzo",
  "purpose": "PayForMe",
  "idempotencyKey": "uuid-v4",
  "chatConversationId": 123,
  "latitude": 4.71,
  "longitude": -74.21
}
```

**Obligatorio Kids:**
- `businessId`
- `latitude` + `longitude` (juntas)
- `chatConversationId` (conversación familiar)
- `idempotencyKey`

Shield se ejecuta **en el servidor al crear**. Si bloquea, `status=false` y `msg` con motivo.

La respuesta incluye `value.shield` con el mismo DTO del preview.

### 8.4 Master — bandeja y aprobación

```http
GET  /api/v1/master/payment-requests/pending
POST /api/v1/master/payment-requests/{id}/approve
POST /api/v1/master/payment-requests/{id}/reject
```

**Quién puede aprobar:**
- Tutor **Master** (`isPrimaryGuardian`) siempre.
- Tutor **secundario** solo si Master lo creó con `canApprovePayments: true`:

```http
POST /api/v1/master/kids/{kidId}/secondary-admin
{ "userId": 456, "relationshipType": 1, "canApprovePayments": true }
```

Al aprobar, backend **re-valida Shield** y emite token.

### 8.5 Token temporal (3 minutos)

Respuesta de approve/issue:
```json
{
  "status": true,
  "value": {
    "authorizationId": 99,
    "paymentRequestId": 123,
    "commerceId": 10,
    "amount": 18900,
    "currency": "COP",
    "token": "abc...",
    "pin": "123456",
    "expiresAt": "2026-08-19T22:03:00Z",
    "secretShown": true,
    "qrPayload": "ciervo://kids-auth/abc..."
  }
}
```

**Flutter Kids:**
- Mostrar QR generado desde `qrPayload` (no armar QR con datos sensibles extra).
- Mostrar PIN grande + countdown 3 min.
- `secretShown=false` en re-fetch → no volver a mostrar token/pin.

### 8.6 Comercio cobra

```http
POST /api/v1/payment/token/validate
POST /api/v1/payment/execute
```

Body validate/execute:
```json
{
  "token": "...",
  "pin": "123456",
  "idempotencyKey": "uuid",
  "latitude": 4.71,
  "longitude": -74.21
}
```

Execute hace **re-Shield**, debita wallet Kids, marca token `USED`.

### 8.7 Lock Security (3 intentos)

Tras 3 intentos en comercio restringido:
- `POST /api/v1/security/block-all`
- Solo Master desbloquea: `POST /api/v1/security/unblock-all`

Estado: `GET /api/v1/kids/security/attempts/{kidId}`.

### 8.8 Reglas Master

```http
PUT /api/v1/master/kids/{kidId}/limits
PUT /api/v1/master/kids/{kidId}/schedule
PUT /api/v1/master/kids/{kidId}/categories
POST /api/v1/master/kids/{kidId}/geofence
GET /api/v1/kids/settings
```

### 8.9 Máquina de estados Kids (implementada)

**Solicitud (`PaymentRequest`):**
`Pending` → `Approved` → `Paid` | `Rejected` | `Expired` | `Cancelled`

**Autorización (`EnterpriseKidsPaymentToken`):**
`Issued` (3 min) → `Used` | `Expired`

**No mezclar** con estados QR legacy (`KidsPaymentSession`) en UI nueva — usar Enterprise V2.

---

## 9. Historial, recibos, chat

| Método | Ruta |
|--------|------|
| GET | `/api/financial-history` |
| GET | `/api/admin/receipts/{id}/pdf` (admin) |
| Compartir en chat | Enviar **referencia** (`paymentRequestId`, `receiptId`), nunca dump completo |

---

## 10. Errores comunes Flutter

| Síntoma | Causa | Fix |
|---------|-------|-----|
| "Solicitud inválida" en geo | Param `input` en vez de `q` | Usar `q` |
| 401 en autocomplete | Sin JWT | Enviar Bearer |
| Kids solicitud rechazada | Sin `businessId`/GPS | Enviar campos obligatorios |
| Master no puede aprobar | Secundario sin permiso | `canApprovePayments: true` |
| Token expirado | >3 min | Nueva aprobación Master |
| PIN/token reusado | Segundo cobro | Solicitar nueva autorización |

---

## 11. Orden de desarrollo Flutter (recomendado)

### Fase 1 — Core (2–3 sprints)
1. Identity + login + refresh + `/api/platform/identity/me`
2. Home launcher (sin lógica financiera inline)
3. Wallet + transfer + financial-history
4. Platform preview + status polling
5. QR resolve + geo autocomplete

### Fase 2 — Kids (2 sprints)
6. Shield preview UI
7. Payment request + waiting approval
8. Master dashboard aprobaciones
9. Token QR + countdown
10. Comercio validate/execute (app comercio)

### Fase 3 — Pagos sociales (1–2 sprints)
11. PIN / Pinduck
12. Atorizame
13. NFC Pay Tap
14. Backup cards UI

### Fase 4 — Comercio (2 sprints)
15. Marketplace
16. Delivery
17. Tickets
18. Vakupli

### Fase 5 — Movilidad (1–2 sprints)
19. Ciervo Move pasajero
20. Move conductor (app separada o modo)

### Fase 6 — Pendiente backend
21. Parking (esperar API)
22. Motor operaciones full (cuando backend unifique más tipos en `/api/platform/operations`)

---

## 12. Checklist producción mobile

- [ ] Un solo `ApiClient` con envelope `{status,value,msg}`
- [ ] `Idempotency-Key` header o body en POST financieros
- [ ] PIN step-up según `/api/platform/operations/preview`
- [ ] Kids: nunca llamar execute desde app Kids
- [ ] Move: siempre `q` en autocomplete
- [ ] No calcular Shield/límites en cliente
- [ ] Polling `/api/platform/operations/status` tras operaciones async
- [ ] Manejar `LOCK_SECURITY` en Kids
- [ ] Secundarios: respetar `canApprovePayments`

---

## 13. Referencias docs backend

| Doc | Tema |
|-----|------|
| `docs/ENTERPRISE_BACKEND_DESIGN.md` | Diseño objetivo |
| `docs/FAMILY-PAYMENT-API-CONTRACT.md` | Family payment |
| `docs/KIDS-API-CONTRACT.md` | Kids legacy |
| `docs/MARKETPLACE_MOBILE_API.md` | Marketplace |
| `docs/CIERVO_TICKETS_MOBILE.md` | Tickets |
| `docs/MOBILE_WALLET_TRANSFER_DIRECTORY.md` | Transferencias |
| `docs/CIERVO_VAKUPLI_CONTACTS.md` | Vakupli contactos |
| `Flutter_Update.md` | Changelog mobile |

---

**Contacto backend:** revisar este doc ante cualquier duda de contrato. Si Flutter necesita un campo extra en Shield/Operation preview, pedir extensión en `/api/platform/*` antes de duplicar lógica en app.
