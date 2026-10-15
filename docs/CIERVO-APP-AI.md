# Ciervo AI — contrato app Flutter

Base producción: `https://api.ciervo.club`  
Auth: `Authorization: Bearer <jwt Client>`  
Envelope: `{ status, value, msg, errorCode }`

## Producto (mostrar SIEMPRE la entrada)

La app **debe mostrar** un acceso visible a **Ciervo AI** (icono / card / FAB) aunque el usuario no haya pagado. El objetivo es que se interesen. Si no tiene acceso, al tocar se abre paywall Mercado Pago (USD 10 de acceso, renovación USD 10 / 30 días). Con acceso activo: 10.000 tokens por día (reset America/Bogota).

Ciervo AI **propone planes** (finanzas, comercio, movilidad). **Nunca cobra ni reserva sola.** El usuario confirma en la UI y ustedes llaman los endpoints reales de wallet/marketplace/Move.

## Endpoints

`GET /api/v1/ai/status?product=Ciervo`

```json
{
  "showEntry": true,
  "teaser": "Ciervo AI organiza finanzas, comercio y movilidad...",
  "hasAccess": false,
  "periodEndsAt": null,
  "priceUsd": 10,
  "localAmount": 42000,
  "localCurrency": "COP",
  "dailyTokenLimit": 10000,
  "tokensUsedToday": 0,
  "tokensRemainingToday": 0
}
```

`POST /api/v1/ai/checkout` body `{ "product": "Ciervo", "idempotencyKey": "uuid" }`  
→ `checkoutUrl` de Mercado Pago. Tras pagar, el webhook activa el acceso. Volver a `GET status` hasta `hasAccess: true`.

`POST /api/v1/ai/chat`

```json
{
  "product": "Ciervo",
  "agent": "core",
  "message": "Quiero cenar con María el sábado y un auto de regreso",
  "contextJson": "{\"city\":\"Bogota\"}"
}
```

`agent`: `core` | `financial` | `commercial` | `mobility`

Respuesta: `reply`, `requiresUserConfirmation` (siempre true), `tokensRemainingToday`.

Si `errorCode=AI_PAYWALL`: abrir checkout.

## UI sugerida

1. Home: card “Ciervo AI” siempre visible (gratis de ver).
2. Chat de prueba bloqueado con CTA “Activar con Mercado Pago — USD 10”.
3. Tras pago: chat. Mostrar tokens restantes.
4. Acciones del plan: botones Confirmar que llaman APIs Ciervo existentes. La IA no ejecuta.

No incrusten API keys de OpenAI en la app. El backend llama a OpenAI.
