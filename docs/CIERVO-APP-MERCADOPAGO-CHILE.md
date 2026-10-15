# Ciervo app — Mercado Pago Chile (checkout y recarga)

**Audiencia:** Flutter Ciervo Club  
**Fecha:** 2026-08-31  
**API:** `https://api.ciervo.club`

El botón gris de **Pagar** en Checkout Pro de Chile no se arregla mezclando public keys en recarga: esa pantalla abre `checkoutUrl` en el navegador. El backend ya redondea **CLP/COP a entero**, expone `preferenceId` y marca si el país salió del perfil.

---

## 1. Perfil

El registro debe persistir `countryCode: "CL"`. Si `GET /api/users/me` lo trae vacío, **prod asume CO** (COP + cuenta MP Colombia).

Tras el alta Chile, confirmar:

```http
GET /api/users/me
```

`countryCode` = `"CL"`.

---

## 2. Config (tokenizer / agregar tarjeta)

```http
GET /api/payments/config
```

y/o `GET /api/wallet/mercadopago/config`

Parsear **camelCase**:

| Campo | Chile OK |
|---|---|
| `countryCode` | `CL` |
| `currency` | `CLP` |
| `enabled` | `true` |
| `publicKey` | prefijo `APP_USR-0828c323-…` |
| `countryFromProfile` | `true` |
| `assumedDefaultCountry` | `false` |

Si `assumedDefaultCountry: true` o `countryCode: "CO"`: no tokenizar; pedir al usuario completar país o re-login. **No defaultar a CO en el cliente.**

Usar esa `publicKey` solo en el tokenizer (`/v1/card_tokens`). Recarga **no** usa Brick.

---

## 3. Recarga wallet

```http
POST /api/wallet/cards/{cardId}/recharge-intents
```

Body: `{ "amount": 26900, "currency": "CLP", "idempotencyKey": "uuid" }`  
Mandar **entero** en CLP (el API igual redondea `26900.5` → `26901`).

`value` ahora incluye:

- `checkoutUrl` / `initPoint`
- `preferenceId` **y** `providerPreferenceId` (mismo valor)
- `countryCode`, `currency`, `amount`
- `checkoutHost` (ej. `www.mercadopago.cl`)
- `publicKey` (por si más adelante hay Brick; **no hace falta** para Checkout Pro)
- `countryFromProfile`

Abrir `checkoutUrl` con `LaunchMode.externalApplication`. Host esperado en Chile: `mercadopago.cl` (no `.com.co`).

Si el mismo link en Chrome también deja Pagar gris: completar **RUT + medio de pago** en la página de MP.

---

## 4. Membresía / intent unificado

`POST /api/payments/intents` (y GET del intent): leer `preferenceId` además de `providerPreferenceId`. Hay `checkoutHost`, `publicKey`, `countryCode`.

---

## Checklist Flutter

- [ ] Parsear `countryCode` en el modelo de `payments/config`
- [ ] Mapear `preferenceId` **o** `providerPreferenceId` en recarga
- [ ] No cachear public key de un login viejo
- [ ] Si `assumedDefaultCountry`, bloquear checkout Chile y pedir país
- [ ] Recarga: monto entero CLP; abrir `checkoutUrl` externo
