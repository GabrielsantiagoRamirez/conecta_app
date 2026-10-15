# Ciervo app — Vincular teléfono + NFC / tarjetas

**Audiencia:** Flutter Ciervo  
**Base:** `https://api.ciervo.club`  
**Envelope:** `{ status, value, msg, errorCode, field }`  
**Auth:** `Authorization: Bearer <jwt>`

---

## Qué problema resuelve

En **Verificación de identidad** a veces ves *Teléfono sin registrar* aunque un snackbar diga que se sincronizó. Si `CLIENT.PHONE` está vacío, Ubitt rechaza el alta con `PHONE_MISMATCH`.

Ciervo debe **guardar el teléfono en la cuenta** (y, si el usuario quiere, verificarlo con Firebase SMS para poder iniciar sesión con ese número).

---

## 1. Leer si ya hay teléfono

```http
GET /api/users/me
```

```json
{
  "status": true,
  "value": {
    "id": 10,
    "email": "moreno.840.69@gmail.com",
    "phone": null,
    "phoneVerified": false,
    "countryCode": "CL"
  }
}
```

- `phone == null` → mostrar **Confirmar / Vincular teléfono**.
- `phone` con valor y `phoneVerified == false` → mostrar el número y botón **Verificar con SMS** (opcional).
- `phoneVerified == true` → “Teléfono verificado”.

---

## 2. Vincular teléfono (obligatorio para Ubitt)

Pantalla: campo celular + país. Chile acepta cualquiera de estos **mismos** números:

| Lo que escribe el usuario | Lo que guarda el backend |
|---------------------------|--------------------------|
| `954054176` | `+56954054176` |
| `+56 954054176` | `+56954054176` |
| `+56954054176` | `+56954054176` |

### Sin Firebase (mínimo)

```http
POST /api/users/me/phone
Content-Type: application/json
Authorization: Bearer <jwt>
```

Alias igual: `POST /api/auth/phone/link`

```json
{
  "phone": "+56 954054176",
  "countryCode": "CL"
}
```

Respuesta OK:

```json
{
  "status": true,
  "value": {
    "userId": 10,
    "phone": "+56954054176",
    "phoneVerified": false,
    "phoneVerifiedAt": null,
    "countryCode": "CL",
    "firebaseLinked": false,
    "canLoginWithFirebasePhone": false
  }
}
```

Después de esto, Ubitt ya puede usar ese número en el alta conductor.

Errores (`status: false`):

| errorCode | field | Qué hacer |
|-----------|-------|-----------|
| `PHONE_TAKEN` | `phone` | Ese número ya es de otra cuenta |
| `PHONE_CHANGE_REQUIRES_FIREBASE` | `phone` | Ya tenía un teléfono **verificado**; para cambiarlo hay que mandar SMS Firebase |
| `PHONE_FIREBASE_MISMATCH` | `phone` | El SMS no es el mismo número que el campo |

---

## 3. Verificar con Firebase (opcional, para login SMS)

1. `FirebaseAuth.verifyPhoneNumber` con `+56954054176`.
2. El usuario ingresa el código SMS.
3. Obtener `idToken`.
4. Llamar el mismo endpoint **con** el token:

```json
{
  "phone": "954054176",
  "countryCode": "CL",
  "firebaseIdToken": "<ID_TOKEN_FIREBASE>"
}
```

Respuesta: `phoneVerified: true`, `canLoginWithFirebasePhone: true`, `firebaseLinked: true`.

Login posterior (opcional):

```http
POST /api/auth/firebase/login
```

```json
{
  "firebaseIdToken": "<ID_TOKEN>",
  "phone": "+56954054176",
  "countryCode": "CL"
}
```

También sirve `POST /api/auth/firebase/sync-verification` si ya tenían ese flujo.

---

## 4. UI sugerida (Verificación de identidad)

1. `GET /api/users/me`.
2. Si no hay `phone`: botón **Confirmar** → modal con input → `POST /api/users/me/phone`.
3. Recargar `GET /api/users/me`.
4. Mostrar el número (`+56 9 5405 4176`) y **Pendiente de verificación** o **Verificado**.
5. No mostrar *Teléfono sin registrar* si `phone` ya vino en `/me`.
6. El snackbar “Teléfono sincronizado” solo si `status == true` del `POST .../phone`.

---

## 5. Alta conductor Ubitt usa la misma cuenta

Ciervo y Ubitt comparten `CLIENT`. Vincular el teléfono **acá** desbloquea el paso 1/4 en Ubitt. No hace falta un usuario distinto.

---

# NFC de pago + tarjeta predeterminada (Ciervo)

Modelo: el NFC **no lleva** número de tarjeta, CVV ni PIN. Solo un UID. Ciervo elige la Visa/Mastercard tokenizada en Mercado Pago.

## Guardar tarjeta (token MP, nunca PAN completo)

```http
POST /api/payment-methods
```

```json
{
  "type": "mastercard",
  "cardToken": "TOKEN_MP",
  "brand": "mastercard",
  "last4": "4582",
  "expiryMonth": 12,
  "expiryYear": 2029,
  "setAsDefault": true,
  "idempotencyKey": "card-carlos-4582"
}
```

Listar / default / borrar:

- `GET /api/payment-methods`
- `POST /api/payment-methods/default` `{ "methodId": "..." }`
- `DELETE /api/payment-methods/{id}`

También existe wallet: `POST /api/wallet/cards` (saldo Ciervo). La **tarjeta bancaria tokenizada** es `payment-methods`.

## Registrar NFC y asociarlo a una tarjeta de wallet

1. Usuario acerca el plástico Ciervo.
2. App lee **UID** (no PAN).
3. Elige la tarjeta de wallet a la que queda atado el NFC:

```http
POST /api/wallet/cards/{cardId}/physical-nfc
```

```json
{
  "uid": "CIERVO-NFC-8F92A71C",
  "label": "NFC #000182",
  "purpose": "Pass"
}
```

`purpose`: `Pass` (pagos Master), `Kids` o `Move`. El conductor **no** lee este NFC para cobrar viajes.

Gestionar: `GET /api/wallet/nfc/physical-cards`, `PUT /api/wallet/physical-nfc/{id}`, `POST .../block`.

## Pago en comercio (hoy, API Ciervo)

Flujo interno (no emula Mastercard en el Point):

```http
POST /api/nfc/payments/quote
POST /api/nfc/payments/intent
POST /api/nfc/payments/{paymentIntentId}/confirm
```

Kids / Pass: el tutor aprueba si aplica (`POST /api/nfc/kids/payments/{id}/approve`).

## Mercado Pago Point (contrato a implementar en app)

**No** acerques el NFC Ciervo al Point como si fuera la Mastercard. El Point cobra contactless bancario; el NFC Ciervo identifica al **usuario Ciervo**.

Flujo acordado:

```
Comercio arma cobro en Point
  → App/backend identifica NFC UID
  → Backend resuelve Mastercard ••••4582 (token MP)
  → Push al Master: aprobar $12.500 (biometría / PIN si supera umbral)
  → Backend crea orden Point (idempotency key)
  → Webhook MP → comprobante en Ciervo
```

Límites recomendados en UI (el backend de límites kids ya existe en payment-sources):

- hasta umbral bajo → confirmación rápida;
- medio → Face ID / PIN;
- alto → aprobación Master obligatoria;
- bloqueo remoto del NFC.

Cuando el endpoint Point esté cableado, el body previsto será:

```json
{
  "nfcUid": "CIERVO-NFC-8F92A71C",
  "terminalId": "MP_POINT_83921",
  "amount": 12500,
  "currency": "CLP",
  "idempotencyKey": "point-20260825-0001"
}
```

Hasta entonces usá `payment-methods` + `physical-nfc` + `nfc/payments`.
