# Notificaciones y chats de servicio CIERVO

Contrato para Flutter. Envelope `{ status, value, msg, errorCode }`. JWT `Authorization: Bearer`.

Base: `https://api.ciervo.club`

El backend **no embebe el archivo de audio**. La app debe incluir `ciervo.wav` (Android) y `ciervo.caf` (iOS) y reproducirlo cuando `exclusiveSound=true` o `sound=ciervo`.

## 1. Push (FCM)

Cada `USER_NOTIFICATION` se envía al dispositivo con:

| Data key | Ejemplo |
|---|---|
| `notificationId` | `123` |
| `type` | `move_trip_assigned` |
| `inboxGroup` | `ubitt` |
| `sound` | `ciervo` |
| `exclusiveSound` | `true` |
| `actionLabel` | `Ver carrera` |
| `deepLink` | `/move/trips/458` |
| `androidChannelId` | `ciervo_alerts` o `ubitt_trips` (solicitudes nuevas) |
| `app` | `CIERVO` |
| `module` | `trips` / `driver` / `chat` / `wallet` |

Canal Android de carreras nuevas: `ubitt_trips` (heads-up). Resto de alertas de marca: `ciervo_alerts`. Color `#D4AF37`, icono `ic_ciervo_notification`.

Al tocar la notificación: abrir `deepLink`. Luego `GET /api/notifications/{id}` (marca leída y **no borra** el historial).

## 2. Centro de notificaciones

`GET /api/notifications?inboxGroup=all|pagos|ubitt|chat|compras|seguridad&isRead=&page=&pageSize=`

También acepta `category=Ubitt` (alias).

`GET /api/notifications/{id}?markRead=true` — detalle + leída.

`GET /api/notifications/badges` ahora incluye `ubitt`, `compras`, `seguridad` además de `total`, `wallet`, `chat`, `delivery`, `reservations`, `promotions`.

Cada item:

`id, title, message, type, inboxGroup, category, icon, deepLink, actionLabel, sound, exclusiveSound, androidChannelId, module, isRead, createdAt, readAt, resourceType, resourceId, app=CIERVO`

Leer ≠ eliminar. `DELETE` sigue existiendo por si el usuario borra a mano.

## 3. Chat Ubitt ligado a la carrera

Al asignar conductor se crea `CHAT_CONVERSATION` tipo `MoveTrip` con `orderId = tripId` (usuario + conductor). El viaje trae `conversationId`.

Durante la carrera: `Status=Open`, `readOnly=false`. Mensajes, ubicación, predeterminados. Sin WhatsApp / teléfono (`inAppChatOnly=true`).

Al finalizar o cancelar: `ArchiveDriverPassengerChat` → `Status=Archived`. El chat **no se borra**.

Bandeja activa (default): `GET /api/chat/conversations` o `?folder=active` — solo `Open`.

Historial: `GET /api/chat/conversations?folder=history` o `GET /api/chat/history/ubitt`.

Campos extra: `folder, readOnly, canSend, canReport, tripId, tripPublicCode, tripOrigin, tripDestination, tripStatus, tripCompletedAt, peerUserId`.

Desde la carrera: `GET /api/v1/move/trips/{tripId}/chat`.

Enviar en archivado → error: *solo lectura*. Consultar mensajes: `GET /api/chat/conversations/{id}/messages`.

## 4. Reportar problema

`POST /api/chat/conversations/{id}/report`

```json
{ "reason": "Scam", "description": "El conductor canceló en destino" }
```

Crea `USER_REPORT` `targetType=Conversation` con peer y código de carrera en la descripción.

## 5. Conservación

Activo: mientras `Open`. Archivado: permanente para usuario y soporte (no hay purge automático). Eliminación solo con las reglas de plataforma (`DELETE` de notificación o políticas de retención futuras).
