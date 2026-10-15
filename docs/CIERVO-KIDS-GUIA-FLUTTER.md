# CIERVO Kids — Guía operativa para Flutter (contratos reales)

**Fecha:** 2026-08-21  
**API prod:** `https://api.ciervo.club`  
**Fuente de producto/UX:** `docs/cam-kids.txt` (flujo Shield → tutor → token/PIN/QR)  
**Fuente de verdad técnica:** endpoints implementados en este backend (no los paths conceptuales del cam-kids).

Envelope estándar:

```json
{ "status": true|false, "value": {}, "msg": "...", "errorCode": "..." }
```

Auth:

```http
Authorization: Bearer {token}
Content-Type: application/json
```

---

## 1. Roles

| Rol | Quién | JWT |
|-----|--------|-----|
| **Master / Tutor** | Adulto Client (`roleId=1`) | `POST /api/auth/user/login` |
| **Kids** | Menor con `KidAccount` (`role="4"` / `roleName=Kid`, `accountKind=Kid`) | `POST /api/auth/kid-login` o `POST /api/v1/kids/auth/login` |
| **Comercio** | Business | `POST /api/auth/login` o `POST /api/auth/business/login` |

Regla de producto (cam-kids): el menor **solicita**; CIERVO Shield valida; el tutor **autoriza**; el comercio **cobra** con autorización temporal. En el monolito actual hay además saldo Kids / NFC / QR confirm que el tutor configura.

---

## 2. Alta tutor → hijo → cuenta Kids (datos que pide)

### 2.1 Login tutor

```http
POST /api/auth/user/login
```

**Importante:** el tutor adulto usa **`/api/auth/user/login`**, no `/api/auth/login` (ese path enruta a negocio/staff y responde 401 vacío para un Client).

Body (uno de `user` o `email` + `password`):

```json
{ "email": "carnn0618@gmail.com", "password": "********" }
```

o

```json
{ "user": "carnn", "password": "********" }
```

Respuesta útil: `value.accessToken`, `value.userId`, `value.roleId`, `value.ciervoId`, `value.username`.

### 2.2 Crear perfil menor

```http
POST /api/guardians/children
Authorization: Bearer {tutorToken}
```

```json
{
  "firstName": "Jose",
  "lastName": "Nossa",
  "birthDate": "2014-05-01",
  "documentType": "TI",
  "documentNumber": "optional",
  "medicalNotes": null,
  "relationshipType": 1,
  "isPrimaryGuardian": true
}
```

- Edad válida backend: **10–25 años**.
- `relationshipType`: 1 Mother, 2 Father, 3 LegalGuardian, 4 Relative, 5 Other.
- Respuesta: `childId` / `id` del `ChildProfile` (= **kidId** en APIs siguientes).
- Errores: envelope `{ status:false, msg, errorCode: "CHILD_SAVE_FAILED" | "CHILD_NOT_FOUND" }` — **nunca** “See the inner exception…”.

Listar:

```http
GET /api/guardians/children
```

### 2.3 Crear usuario + PIN Kids (lo que el menor usa para entrar)

```http
POST /api/guardians/children/{kidId}/account
```

```json
{
  "username": "coco",
  "pin": "1097788630",
  "loginMethod": "PIN"
}
```

**Datos obligatorios:**

| Campo | Reglas |
|-------|--------|
| `username` | único, max 50, se guarda en minúsculas |
| `pin` | **4 a 12** caracteres (pueden ser dígitos; no exige “solo 4”) |

Cambiar PIN / habilitar login:

- `PUT /api/guardians/children/{kidId}/account/pin` `{ "pin": "...." }`
- `PATCH /api/guardians/children/{kidId}/account/status` `{ "loginEnabled": true }`

Alias Master: `POST /api/v1/master/kids` + `.../{kidId}/account`.

---

## 3. Login Kids (pantalla “Soy hijo/a”)

### Endpoint canónico

```http
POST /api/auth/kid-login
POST /api/v1/kids/auth/login   // mismo contrato
```

```json
{
  "username": "coco",
  "pin": "1097788630",
  "deviceId": "opcional-en-PIN",
  "platform": "android",
  "appVersion": "1.0.0"
}
```

Firebase Kids (botón “Entrar con Firebase Kids”):

```json
{
  "firebaseIdToken": "...",
  "deviceId": "OBLIGATORIO",
  "platform": "android"
}
```

El dispositivo debe estar **registrado y aprobado por el tutor** (`/api/v1/master/kids/{kidId}/devices`).

### Respuesta OK (200)

```json
{
  "status": true,
  "value": {
    "token": "eyJ...",
    "expiresAt": "...",
    "refreshToken": "...",
    "refreshTokenExpiresAt": "...",
    "user": {
      "userId": 51,
      "kidId": 8,
      "role": "Kid",
      "accountKind": "Kid",
      "name": "Jose Alejandro...",
      "photoUrl": null,
      "familyId": 3
    }
  }
}
```

Refresh:

```http
POST /api/v1/kids/auth/refresh
{ "refreshToken": "...", "deviceId": "si-fue-firebase" }
```

### Errores login (401 Unauthorized + envelope)

| `msg` | Causa |
|-------|--------|
| `username y PIN son obligatorios.` | Body incompleto |
| `Credenciales invalidas.` | User/PIN mal |
| `Acceso deshabilitado por el tutor.` | `loginEnabled=false` |
| `Cuenta bloqueada temporalmente.` | 5 fallos → 15 min |
| `Perfil del menor no disponible.` | Child inactivo |
| `Sin tutor activo.` | Sin `GUARDIAN_CHILD` activo |
| `deviceId es obligatorio...` / `Dispositivo no registrado...` | Solo Firebase |

Validación DataAnnotations (PIN &lt;4 o &gt;12) → **400** (no 401).

### Por qué Flutter ve “Ocurrió un error inesperado”

Ese texto **no lo inventa el backend** de login. Causas reales vistas en prod (2026-08-21):

1. **Login Kids OK**, pero al cargar home falla Shield/ownership por schema:  
   `GET /api/kids/me/home` → `status:false`, `msg: Invalid column name 'CanApprovePayments'`.  
   Si el front no muestra `msg` y trata cualquier `status:false` como genérico → snackbar “inesperado”.
2. Rate limit login (**429**) tras varios intentos.
3. Firebase sin `deviceId` / dispositivo no aprobado.
4. PIN fuera de 4–12 → 400 mal mapeado.

**Prueba real cuenta `coco` / PIN `1097788630`:** login **200 OK**. Wallet OK. Home fallaba por columna faltante (corregida en DB + mapeo EF en deploy).

---

## 4. Qué puede hacer el menor tras login

Base: `Authorization: Bearer {kidToken}` — policy **KidOnly** / ClientOrKid.

| Acción | Método | Endpoint |
|--------|--------|----------|
| Home | GET | `/api/kids/me/home` |
| Perfil | GET/PATCH | `/api/kids/me/profile` |
| Foto | POST multipart | `/api/kids/me/photo` |
| Wallet / saldo | GET | `/api/kids/me/wallet` (+ alias `/api/v1/kids/wallet/balance`) |
| Comercios permitidos | GET | `/api/kids/me/allowed-businesses` |
| **Shield preview (antes de crear)** | POST | `/api/v1/kids/shield/preview` |
| **Crear solicitud pago (canónico)** | POST | `/api/v1/kids/payment-requests` |
| Listar / detalle / cancelar | GET/PUT | `/api/v1/kids/payment-requests` · `/{id}` · `/{id}/cancel` |
| Buscar comercio | GET | `/api/v1/commerce/search?name=` |
| Comercio por id | GET | `/api/v1/commerce/{id}` → `id`/`businessId`/`commerceId`, `name`, `city`, `address`, `categoryName`, `acceptsCiervoPayments`, `requiresReservation` |
| Resolver QR comercio | POST | `/api/v1/commerce/read-qr` |
| Compartir ubicación | POST | `/api/kids/me/location/share` |
| Chat familiar | GET | `/api/kids/me/family-chat` |

**No puede:** CRUD de reglas, agregar allowed-businesses, recargar wallet, desbloquear Shield, **ejecutar cobro** (`/payment/execute`).

---

## 5. Dinero: cómo se “comparte” / mueve

### 5.1 Recarga tutor → tarjeta Kids (flujo oficial de saldo)

```http
GET  /api/guardians/children/{kidId}/wallet
GET  /api/guardians/children/{kidId}/wallet/cards
POST /api/guardians/children/{kidId}/wallet/cards/{cardId}/recharge
```

```json
{
  "amount": 25000,
  "currency": "CLP",
  "idempotencyKey": "uuid",
  "description": "Mesada"
}
```

Debita wallet del **tutor** y acredita `ChildWalletCard` del menor.  
El menor ve saldo en `/api/kids/me/wallet` / home.

### 5.2 Tarjeta familiar (padre paga)

- Alta métodos: `/api/family/payment-methods/cards`
- Vincular al menor: `POST /api/family/kids/{kidId}/payment-source`
- Cobros / auto-payment / geofence / límites: `/api/family/kids/{kidId}/...`

### 5.3 Stack CANÓNICO — payment-requests (usar este)

Flujo único (cam-kids):

1. Kids identifica comercio (`search` / `read-qr` / `{id}`)
2. `POST /api/v1/kids/shield/preview` → si `authorized=false` / `canRequest=false` mostrar `uiMessage`
3. `POST /api/v1/kids/payment-requests` → status `PENDING_PARENT` (`statusCode`)
4. Tutor `GET .../pending` → approve (re-Shield + token/PIN/QR 3 min) o reject
5. Comercio `validate` + `execute` (un solo uso)
6. Kids poll `GET /api/v1/kids/payment-requests/{id}` (PIN en claro **solo** en respuesta de approve)

#### Kids — preview Shield

```http
POST /api/v1/kids/shield/preview
Authorization: Bearer {kidToken}
```

```json
{
  "commerceId": 12,
  "amount": 15000,
  "currency": "COP",
  "latitude": 4.71,
  "longitude": -74.07
}
```

Respuesta (`value`):

```json
{
  "authorized": true,
  "canRequest": true,
  "requiresParentApproval": true,
  "admissionReservation": false,
  "errorCode": null,
  "uiMessage": null,
  "merchantId": 12,
  "merchantName": "Ciervo Burger",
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
  "securityAttempts": 0,
  "securityMaxAttempts": 3,
  "lockSecurity": false
}
```

Alias: `POST /api/v1/kids/shield/preview-payment-request` (mismo handler).

#### Kids — crear / listar / detalle / cancelar

```http
POST /api/v1/kids/payment-requests
```

```json
{
  "businessId": 12,
  "amount": 15000,
  "currency": "COP",
  "description": "Almuerzo",
  "idempotencyKey": "uuid",
  "latitude": 4.71,
  "longitude": -74.07
}
```

`chatConversationId` es **opcional** (el backend abre/reutiliza chat familiar).

```http
GET  /api/v1/kids/payment-requests
GET  /api/v1/kids/payment-requests/{id}
PUT  /api/v1/kids/payment-requests/{id}/cancel
```

`statusCode` estable: `PENDING_PARENT` | `PARENT_APPROVED` | `PARENT_REJECTED` | `CANCELLED` | `PAID` | `EXPIRED` | `FAILED`.

Tras approve, `authorization`: `{ authorizationId, status, expiresAt, tokenMasked }` — **sin PIN en claro** en GET (PIN solo en respuesta de approve).

#### Tutor / Master

```http
GET  /api/v1/master/payment-requests/pending
GET  /api/v1/master/payment-requests/{id}
POST /api/v1/master/payment-requests/{id}/approve
POST /api/v1/master/payment-requests/{id}/reject
```

Approve hace **re-Shield** y emite:

```json
{
  "authorizationId": 1,
  "paymentRequestId": 99,
  "commerceId": 12,
  "amount": 15000,
  "currency": "COP",
  "token": "...",
  "pin": "123456",
  "expiresAt": "...",
  "secretShown": true,
  "qrPayload": "ciervo://kids-auth/{token}"
}
```

TTL = **3 minutos**, un solo uso.

#### Comercio

```http
POST /api/v1/payment/token/validate
POST /api/v1/payment/execute
```

```json
{ "token": "...", "pin": "123456", "idempotencyKey": "uuid" }
```

Errores: `INVALID_TOKEN` | `INVALID_PIN` | `AUTHORIZATION_EXPIRED` | `AUTHORIZATION_USED`.

### 5.4 Legacy (proxy al canónico — mismos IDs)

Estos paths **proxifican** al stack canónico (no crean otro ID):

| Legacy | Proxy a |
|--------|---------|
| `POST /api/kids/me/pay-for-me/request` | `POST /api/v1/kids/payment-requests` |
| `GET /api/kids/me/pay-for-me/requests` | `GET /api/v1/kids/payment-requests` |
| `GET /api/guardians/pay-for-me/requests` | `GET /api/v1/master/payment-requests/pending` |
| `POST /api/guardians/pay-for-me/requests/{id}/approve\|reject` | master approve/reject |

**No mezclar** con `POST /api/kids/payments/scan` (sesión QR distinta). Preferir commerce `read-qr` + payment-requests.

### 5.5 Ejemplo curl E2E (prod)

Cuenta prueba: tutor `carnn` / `carnn0618@gmail.com` · kid `coco` / PIN `1097788630` · kidId **8**.

```bash
# 1) Login tutor + kid
TUTOR=$(curl -s -X POST https://api.ciervo.club/api/auth/user/login \
  -H 'Content-Type: application/json' \
  -d '{"email":"carnn0618@gmail.com","password":"..."}' | jq -r .value.accessToken)
KID=$(curl -s -X POST https://api.ciervo.club/api/auth/kid-login \
  -H 'Content-Type: application/json' \
  -d '{"username":"coco","pin":"1097788630"}' | jq -r .value.token)

# 2) Preview + create
curl -s -X POST https://api.ciervo.club/api/v1/kids/shield/preview \
  -H "Authorization: Bearer $KID" -H 'Content-Type: application/json' \
  -d '{"commerceId":12,"amount":1000,"currency":"COP","latitude":4.71,"longitude":-74.07}'

REQ=$(curl -s -X POST https://api.ciervo.club/api/v1/kids/payment-requests \
  -H "Authorization: Bearer $KID" -H 'Content-Type: application/json' \
  -d '{"businessId":12,"amount":1000,"currency":"COP","idempotencyKey":"e2e-'$(date +%s)'","latitude":4.71,"longitude":-74.07}')
ID=$(echo "$REQ" | jq -r .value.id)

# 3) Master approve → token+PIN
AUTH=$(curl -s -X POST https://api.ciervo.club/api/v1/master/payment-requests/$ID/approve \
  -H "Authorization: Bearer $TUTOR" -H 'Content-Type: application/json' -d '{}')
TOKEN=$(echo "$AUTH" | jq -r .value.token)
PIN=$(echo "$AUTH" | jq -r .value.pin)

# 4) Comercio validate + execute (requiere token business del comercio)
# POST /api/v1/payment/token/validate  { token, pin }
# POST /api/v1/payment/execute         { token, pin, idempotencyKey }
# Segundo execute → AUTHORIZATION_USED
```

---

## 6. Registrar negocio para el menor (tutor) — y por qué falla

El tutor **no “crea” un negocio Ciervo**; **autoriza comercios ya aprobados** en la allow-list Kids.

### 6.1 Buscar candidatos

```http
GET /api/kids/{kidId}/business-candidates?query=McDonald&city=&categoryId=&page=1&pageSize=20
```

Cada item trae **`id`** (businessId), `name`, `categoryId`, `categoryName`, `city`, `isAllowed`.  
Al agregar, enviar ese `id` como `businessId`.

### 6.2 Agregar / quitar / sync

```http
POST   /api/kids/{kidId}/allowed-businesses
{ "businessId": 123 }

DELETE /api/kids/{kidId}/allowed-businesses/{businessId}

PUT    /api/kids/{kidId}/allowed-businesses
{ "businessIds": [1,2,3] }
```

Categorías:

```http
GET/PUT /api/kids/{kidId}/allowed-categories
GET     /api/kids/{kidId}/category-candidates
```

### 6.3 Errores típicos (mostrar `msg` al usuario)

| Mensaje backend | Qué hacer en UI |
|-----------------|-----------------|
| `No autorizado para administrar este menor.` (403) | Token no es tutor de ese `kidId` |
| `Comercio no existe, no esta activo/aprobado o no es apto para menores.` | Negocio no `Approved`+`Visible` o categoría adult (bar/casino/etc.) |
| `Uno o mas comercios no existen...` | Sync con ids inválidos |
| `Una o mas categorias no existen o no son aptas para menores.` | Categoría adult |

**Visual:** el picker debe usar **solo** `business-candidates` / `category-candidates`. Si el front manda un `businessId` de un negocio pendiente/rechazado/adult → error de arriba (no es bug de “registro”).

---

## 7. Reglas Shield / Master (límites, horarios, geo, NFC)

Tutor — bajo `/api/kids/{kidId}/rules/*` y `/api/kids/{kidId}/card/*`:

| Recurso | Endpoints |
|---------|-----------|
| merchants / blocked | GET/POST/DELETE |
| categories | GET/POST |
| limits | GET/PUT |
| schedules | GET/PUT |
| geofences | GET/POST/PUT/DELETE |
| countries | GET/POST/DELETE |
| card | GET status, POST block/unblock/enable/disable |
| location | POST/GET `/api/kids/{kidId}/location` |

### LOCK_SECURITY (cam-kids §30–33)

3 rechazos **críticos** Shield (edad / categoría / comercio restringido) en ventana ~15 min → bloqueo login Kids.

```http
GET  /api/v1/shield/security-status?kidId={kidId}
GET  /api/v1/security/status?kidId={kidId}
{ "attempts": 2, "maxAttempts": 3, "locked": false, "status": "Active", ... }

POST /api/v1/security/unblock-all
{ "kidId": 8, "reason": "Tutor desbloquea" }
```

Solo **Master** (`IsPrimaryGuardian`). Secundario → **403** `FORBIDDEN_SECONDARY_ADMIN`.

Dispositivos Firebase Kids:

```http
GET/POST /api/v1/master/kids/{kidId}/devices
.../approve | .../revoke
```

---

## 8. Mapa cam-kids → API real (para no inventar paths)

| Conceptual cam-kids | Real |
|---------------------|------|
| `POST /auth/login` (kids) | `POST /api/auth/kid-login` |
| `POST /auth/refresh` | `POST /api/v1/kids/auth/refresh` |
| `GET /kids/{id}/balance` | `GET /api/kids/me/wallet` |
| `GET /merchants/search` | `GET /api/v1/commerce/search?name=` |
| `POST /merchants/resolve-qr` | `POST /api/v1/commerce/read-qr` |
| `POST /kids/payment-requests` | **`POST /api/v1/kids/payment-requests`** |
| Shield preview | **`POST /api/v1/kids/shield/preview`** |
| Master approve | `POST /api/v1/master/payment-requests/{id}/approve` |
| Token/PIN comercio | `/api/v1/payment/token/validate` + `/execute` |
| Shield unlock | `POST /api/v1/security/unblock-all` |
| Security status | `GET /api/v1/shield/security-status?kidId=` |

Detalle UX/pantallas: seguir `docs/cam-kids.txt` (home simple, solicitar pago, waiting approval, QR 3 min).

---

## 9. Checklist Flutter (evitar errores)

1. Tras kid-login, leer `value.token` y `value.user.kidId` (no asumir email login).
2. Siempre mostrar `msg` / `errorCode` del envelope; no mapear todo a “error inesperado”.
3. PIN login: teclado numérico OK, pero validar **4–12** localmente.
4. Home: si `status=false`, mostrar `msg` (diagnóstico).
5. Allow-list negocios: solo candidatos elegibles; explicar “negocio no apto/aprobado”.
6. **Usar solo el stack canónico** `/api/v1/kids/payment-requests` (+ legacy proxy OK porque misma ID).
7. Firebase Kids: registrar dispositivo con el tutor **antes** del botón Firebase.
8. Rate limit: backoff en 429.
9. Crear menor: si falla, mostrar `errorCode` (`CHILD_SAVE_FAILED`) — nunca inner exception .NET.
10. Tras approve: mostrar PIN/QR 3 min desde respuesta de approve; poll detalle sin esperar PIN de nuevo.

---

---

## 10. Pruebas prod (2026-08-21)

| Caso | Resultado |
|------|-----------|
| `POST /api/auth/kid-login` user=`coco` pin=`1097788630` | **OK** → kidId=8, userId=51, familyId=3 |
| `GET /api/kids/me/wallet` | **OK** balance 0 CLP |
| `GET /api/kids/me/home` | **OK** tras mig `CAN_APPROVE_PAYMENTS` + deploy `ciervo-backend-00228-jqt` |
| Tutor `POST /api/auth/user/login` email=`carnn0618@gmail.com` | **OK** userId=3, username=`carnn`, CIERVO-81935499 |
| Tutor `POST /api/auth/login` (mismo body) | **401** (path de negocio; no usar para Client) |

Cuenta menor de prueba: **Jose Alejandro nossa Montenegro** / username **coco** / kidId **8** / tutor guardian userId **3**.

Revisión Cloud Run: **`ciervo-backend-00228-jqt`**.
