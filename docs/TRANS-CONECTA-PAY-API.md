# Contrato propuesto de Trans Conecta Pay

Los clientes de la versión 38 consumen este contrato. La API de Ciervo
existente no lo implementa. Cuando estas rutas estén disponibles en la API
compartida de Ciervo, compilar Flutter con `TRANS_CONECTA_PAY_ENABLED=true`.
La consulta administrativa también requiere habilitar su ruta web.

| Método y ruta bajo /api/trans-conecta | Solicitud y respuesta |
| --- | --- |
| GET pay/qr | Devuelve `payload`, `active`, `operations`, `allowedOperations`, `fixedAmountClp`, `expiresInHours` y `version` para la identidad autenticada. |
| PUT pay/qr | Actualiza `operations`, `fixedAmountClp` nullable, `expiresInHours` y la `version` esperada. Devuelve el mismo recurso. La referencia del QR permanece estable. |
| POST pay/resolve | Recibe `qr` y devuelve `resolutionId`, `recipientName`, `operations` elegibles y `fixedAmountClp` nullable. |
| POST pay/sessions | Recibe `resolutionId`, `operation` y `amountClp`. Devuelve una sesión `quoted` con `id`, `recipientName`, `totalClp`, `feeClp` y vencimiento. |
| POST pay/sessions/{id}/authorize | Recibe `idempotencyKey`. Devuelve la misma sesión con su estado y, para un cobro pendiente que exige acción del usuario, `checkoutUrl`. |
| GET pay/sessions/{id} | Devuelve el estado autorizado para el usuario. Incluye `receiptId` para sesiones confirmadas. |
| GET admin/pay/movements | Acepta `pageSize` y `reference`. Devuelve `items` con `id`, `recipientName`, `operation`, `status`, `totalClp`, `providerReference` y `receiptId`. |

Los tipos previstos son `merchant`, `transfer`, `gift` y `event`.
La API solo entrega tipos disponibles para el emisor y el pagador. El estado
`confirmed` exige confirmación verificada por el servidor. El navegador
externo y el retorno de Tupana no constituyen confirmación de cobro.

El backend debe vincular titular, comercio, moneda, tarifa, versión del QR y
vencimiento a cada pedido de autorización. Debe garantizar unicidad de la
ejecución por sesión y deduplicar eventos del proveedor. Para el panel,
validar permiso y ámbito por recurso y conservar las referencias auditables.
El QR de admisión y su validación usan el contrato de entradas existente.

## Alcance por completar

- Operaciones de estados y conciliación, suspensión de QR, comprobante
  compartible, notificaciones y recuperación de sesiones pendientes.
- Cobro Tupana en el servidor y confirmación del producto contratado.
  Transferencias internas, saldo, devoluciones y liquidaciones necesitan el
  riel y las reglas de negocio correspondientes.
- Reutilizar catálogo, pedidos, reservas, eventos y chat después de validar
  propiedad, publicación y permisos. Completar comercios y profesionales,
  publicidad, soporte, reportes y auditoría del panel según las especificaciones.
- Delegación nacional e internacional requiere invitación, aceptación,
  límites y revocación aplicados por servidor. Mantener el acceso de Master
  familiar heredado fuera del panel de Trans Conecta.
