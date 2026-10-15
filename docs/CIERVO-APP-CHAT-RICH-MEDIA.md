# Chat rico (media, voz, video, viaje, emojis) — App Ciervo

**Audiencia:** Flutter app Ciervo  
**Fecha:** 2026-08-23  
**Base:** `https://api.ciervo.club`  
**Envelope:** `{ status, value, msg, errorCode }` · JSON camelCase · JWT Bearer

## Colores

Usar **solo** la paleta ya definida en el Theme Ciervo (burbujas propias/ajenas, acentos, fondos). No copiar verdes/morados de WhatsApp. Emojis nativos del teclado. CTA enviar = primario Ciervo.

## Qué ya soportaba el back

Texto UTF-8 (emojis en el cuerpo), imagen, archivo, ubicación, compartir comercio/QR/pago/película, **compartir viaje MOVE**, tipo `Voice`.

## Qué se agregó

| Capacidad | Cómo |
|-----------|------|
| Video | `messageType: "Video"` |
| Nota de voz | `messageType: "Voice"` (alias `Audio`) |
| Upload audio/video | `POST .../messages/media` hasta **25 MB** (`ChatMedia`) |
| Responder | `replyToMessageId` |
| Reacciones emoji | 1 reacción por usuario por mensaje (toggle) |
| Stickers | enviar como `Image` + metadata `kind: "sticker"` |

Límites de archivo: imagen 5 MB (jpeg/png/webp); audio 10 MB (m4a/aac/mp3/ogg/wav); video 25 MB (mp4/mov/webm).

## Compositor (implementar)

1. Campo de texto con teclado emoji del SO.
2. Adjunto: galería foto, cámara, **video**, **nota de voz** (hold-to-record), documento.
3. Burbujas: texto, imagen, player video, barra de audio con duración, card de viaje.
4. Long-press → reaccionar (👍❤️😂🔥😮🙏) o responder.
5. Preview inbox: `📷 Imagen` / `🎤 Nota de voz` / `🎬 Video` / `🔗 Compartido`.

## API

Auth: `/api/chat` y `/api/v1/chat` (igual).

### Enviar JSON

`POST /api/chat/conversations/{id}/messages`

```json
{
  "messageType": "Text",
  "body": "Nos vemos allá 🦌",
  "replyToMessageId": 901
}
```

Tipos: `Text`, `Image`, `File`, `Location`, `Voice`, `Video`, `Share`, `Payment`, `Gift`, `CommerceShare`, `PaymentRequest`, `MovieShare`, `MoveTrip`, `QrShare`.

Adjuntos (`Image`/`File`/`Voice`/`Video`) **exigen** `attachmentUrl` o `mediaUrl`. Preferir el upload multipart.

Opcional: `durationSeconds`, `thumbnailUrl`, `mediaType`, `metadataJson`.

### Subir media y crear mensaje

`POST /api/chat/conversations/{id}/messages/media`  
`multipart/form-data`

- `file` (obligatorio)
- `type`: `Image` | `Video` | `Voice` | `Audio` | `File`
- `durationSeconds`, `thumbnailUrl`, `replyToMessageId`, `body` (caption)

Si `type` viene vacío, el MIME decide Image/Voice/Video.

### Reacciones

`POST /api/chat/conversations/{conversationId}/messages/{messageId}/reactions`  
`{ "emoji": "🔥" }` — si ya tenías ese emoji, lo quita; si tenías otro, lo reemplaza.

`DELETE` misma ruta: quita tu reacción.

Cada mensaje en el historial incluye `reactions: [{ emoji, count, reactedByMe }]`, `replyToMessageId`, `durationSeconds`.

### Compartir viaje

`POST /api/chat/move/share`

```json
{
  "conversationId": 12,
  "contentType": "MoveTrip",
  "referenceKind": "Trip",
  "referenceId": "50",
  "comment": "Este es el viaje"
}
```

Solo dueño, tutor o conductor del viaje. `referenceKind: "Offer"` usa id de oferta. Card: leer `metadataJson` (`publicCode`, origen/destino, status). Deep link sugerido: `ciervo://move/trips/{id}`.

Chat familia: mismas burbujas vía `/api/family/conversations/{id}/messages/media` (mismos límites). Reacciones usar `/api/chat/.../reactions` si el usuario es participante.

## Errores frecuentes

`FILE_REQUIRED`, `FILE_TOO_LARGE`, `VIDEO_TOO_LARGE`, `AUDIO_TOO_LARGE`, `INVALID_FILE_TYPE`, `INVALID_VIDEO_TYPE`, `INVALID_AUDIO_TYPE`.
