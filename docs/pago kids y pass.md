## **🦌 Función Ciervo: NFC → tarjeta predeterminada → Mercado Pago Point** 

### **1. Concepto general** 

El usuario **Master** registra dentro de Ciervo: 

- Tarjeta Visa débito/crédito. 

- Tarjeta Mastercard débito/crédito. 

- Una o varias tarjetas. 

- Un dispositivo NFC/tarjeta NFC Ciervo. 

- Una relación entre ese NFC y una tarjeta específica. 

Ejemplo: 

#### **Master Carlos** 

Tarjeta 1: Mastercard •••• 4582 Tarjeta 2: Visa •••• 7219 Tarjeta predeterminada para NFC: Mastercard •••• 4582 

Luego registra: 

NFC-CIERVO-000182 → Mastercard •••• 4582 

Cuando posteriormente el usuario acerca ese NFC a un punto habilitado, Ciervo identifica el NFC y determina que **el medio de pago asociado es Mastercard •••• 4582** . 

# **2. Flujo completo** 

```
                    USUARIO MASTER
                           │
                           ▼
                 ┌──────────────────┐
                 │   APP CIERVO      │
                 └────────┬─────────┘
                          │
             Agregar Visa / Mastercard
                          │
                          ▼
                 ┌──────────────────┐
                 │ TOKENIZACIÓN MP  │
```

```
                 └────────┬─────────┘
                          │
                          ▼
             Tarjeta almacenada como
                  TOKEN / CARD ID
                          │
                          ▼
                 ┌──────────────────┐
                 │ REGISTRAR NFC    │
                 └────────┬─────────┘
                          │
                          ▼
               NFC-CIERVO-000182
                          │
                          ▼
              Asociar tarjeta elegida
                          │
                          ▼
                Mastercard ••••4582
```

Mercado Pago permite guardar tarjetas asociadas a un cliente y trabajar con referencias/tokenización en lugar de almacenar directamente los datos sensibles de la tarjeta. (Mercado Pago) 

# **3. Registro de tarjeta en Ciervo** 

### **Pantalla** 

#### **Mis medios de pago** 

`┌──────────────────────────────┐ │       MIS TARJETAS           │ ├──────────────────────────────┤ │                              │ │` 💳 `Mastercard               │ │  •••• •••• •••• 4582         │ │  Crédito                     │ │                              │ │  ● Predeterminada            │ │                              │ ├──────────────────────────────┤ │                              │ │` 💳 `Visa                     │ │  •••• •••• •••• 7219         │ │  Débito                      │ │                              │ ├──────────────────────────────┤ │                              │ │       + AGREGAR TARJETA      │ └──────────────────────────────┘` 

#### **Nunca almacenar en la base de datos de Ciervo:** 

- número completo de tarjeta; 

- CVV; 

- PIN; 

- fecha completa si no es necesaria. 

Ciervo debe conservar solamente referencias/tokenes seguros y datos no sensibles como marca y últimos cuatro dígitos. 

# **4. Registrar dispositivo NFC** 

En la aplicación: 

#### **Configuración → NFC de pago → Registrar dispositivo** 

El usuario presiona: 

#### **+ Registrar NFC** 

Ciervo activa el lector NFC. 

```
       ACERCA TU NFC
```

`───────` ╭ ╮ `│  NFC  │ │ CIERVO │` ╰ ╯ `───────` 

```
      Esperando dispositivo...
```

El dispositivo NFC contiene un **identificador/token único** , no los datos de la tarjeta. Ejemplo: 

```
nfc_id:
CIERVO-NFC-8F92A71C
```

```
token:
NFC_TKN_xxxxxxxxx
```

# **5. Asociar NFC a tarjeta** 

Una vez leído: 

```
NFC DETECTADO ✓
```

```
Dispositivo:
Ciervo NFC #000182
```

```
¿Con qué tarjeta deseas asociarlo?
```

```
○ Mastercard •••• 4582
```

```
○ Visa •••• 7219
```

```
        [ CONFIRMAR ]
```

El Master selecciona: 

#### **Mastercard •••• 4582** 

Entonces: 

```
NFC #000182
      │
      ▼
Mastercard ••••4582
```

Y el backend crea: 

```
nfc_payment_profile
```

con una relación conceptual: 

```
master_user_id
       ↓
nfc_id
       ↓
payment_method_id
       ↓
token_reference
```

# **6. Lo más importante: NO guardar la tarjeta dentro del NFC** 

El NFC **no debería contener** : 

```
Número de tarjeta
CVV
PIN
Fecha de vencimiento
```

Debe contener solamente algo equivalente a: 

```
CIERVO
NFC-ID
TOKEN
VERSION
FIRMA
```

Por ejemplo: 

```
{
```

```
  "issuer": "CIERVO",
  "nfc_id": "NFC-000182",
  "token": "cnfc_xxxxx",
  "version": 1
}
```

Así, si alguien obtiene el NFC, **no obtiene los datos bancarios** . 

# **7. Ahora viene el pago en Mercado Pago Point** 

Aquí está la parte que debemos separar técnicamente. 

Mercado Pago Point puede recibir una **order** desde el backend y cargarla en una terminal Point determinada. La API utiliza `terminal_id` para identificar el Point y la orden puede consultarse posteriormente para conocer su resultado. (Mercado Pago) 

El flujo sería: 

```
COMERCIO
   │
   │ $15.000
   ▼
MERCADO PAGO POINT
   │
   │
   ▼
CIERVO DETECTA CONTEXTO NFC
   │
   ▼
NFC #000182
   │
   ▼
CIERVO BACKEND
   │
   ▼
Mastercard ••••4582
   │
   ▼
AUTORIZACIÓN DEL MASTER
   │
   ▼
MERCADO PAGO
   │
   ▼
POINT
   │
   ▼
PAGO APROBADO
```

# **8. Pero hay una diferencia fundamental** 

La frase: 

"acerco el NFC al Point y salta automáticamente la tarjeta Mastercard" 

#### **<mark>no debe implementarse suponiendo que un NFC genérico de Ciervo puede presentarse ante el Point como si fuera una tarjeta Mastercard.</mark>** 

El Point acepta pagos presenciales con tarjetas mediante sus mecanismos de pago compatibles, incluyendo NFC/contactless. (Mercado Pago) 

Sería una arquitectura de **wallet/contactless payment** 

# **9. Función "Tarjeta predeterminada NFC"** 

Dentro de Ciervo agregaría una función específica: 

### **NFC de pago** 

```
NFC DE PAGO
```

```
────────────────────────
```

```
Dispositivo
Ciervo NFC #000182
```

```
Tarjeta asociada
 Mastercard ••••4582
```

```
Estado
 ACTIVO
Límite diario
$100.000
```

```
Límite por operación
$50.000
```

```
Solicitar aprobación:
 Sí
```

```
Biometría:
 Sí
Cambiar tarjeta
[ CAMBIAR ]
Desactivar NFC
[ DESACTIVAR ]
```

# **10. Seguridad que recomiendo** 

Para Ciervo no dejaría que el NFC tenga autorización ilimitada. 

Agregar: 

### **Límite por operación** 

```
Hasta $10.000
→ autorización rápida
```

```
$10.001 – $50.000
→ Face ID / huella / PIN
```

```
Sobre $50.000
→ autorización Master obligatoria
```

También: 

- límite diario; 

- límite mensual; 

- bloqueo remoto; 

- historial; 

- notificación inmediata; 

- cambio de tarjeta; 

- desvinculación NFC; 

- detección de NFC desconocido; 

- token dinámico; 

- expiración de sesión; 

- idempotencia para evitar doble cobro. 

Mercado Pago exige una clave de idempotencia para sus órdenes Point, precisamente para evitar que una misma solicitud produzca operaciones duplicadas. (Mercado Pago) 

# **11. Flujo de autorización Master** 

Yo agregaría una segunda capa muy potente para Ciervo: 

```
NFC detectado
```

```
      ↓
Identificar usuario
      ↓
Identificar tarjeta
      ↓
Consultar monto
      ↓
¿Monto permitido?
      │
   ┌──┴───┐
   │      │
  SI     NO
   │      │
   ▼      ▼
PIN/     BLOQUEAR
BIO      OPERACIÓN
   │
   ▼
CONFIRMAR
   │
   ▼
PROCESAR
```

Por ejemplo: 

#### **CIERVO** 

Compra detectada Comercio: Café Central Terminal: MP-83921 Monto: $8.990 Tarjeta: Mastercard ••••4582 

#### **[ APROBAR ]** 

# **12. API interna que desarrollaría para Ciervo** 

### **Registrar tarjeta** 

```
POST /api/v1/wallet/cards
{
  "user_id": "USR_001",
  "provider": "mercadopago",
  "card_token": "TOKEN_MP"
}
```

### **Registrar NFC** 

```
POST /api/v1/nfc/devices
```

```
{
```

```
  "user_id": "USR_001",
  "nfc_token": "NFC_TOKEN",
  "device_type": "card"
}
```

### **Asociar NFC a tarjeta** 

```
POST /api/v1/nfc/devices/{nfc_id}/payment-method
```

```
{
  "payment_method_id": "CARD_4582"
}
```

### **Consultar tarjeta asociada** 

```
GET /api/v1/nfc/devices/{nfc_id}/payment-method
```

Respuesta: 

```
{
  "nfc_id": "NFC_000182",
  "payment_method": {
    "brand": "mastercard",
    "last_four": "4582"
  },
  "status": "active"
}
```

### **Crear solicitud de pago** 

```
POST /api/v1/nfc/payments
```

```
{
  "nfc_id": "NFC_000182",
  "terminal_id": "MP_POINT_83921",
  "amount": 8990,
  "currency": "CLP"
}
```

### **Autorización** 

```
POST /api/v1/nfc/payments/{payment_id}/authorize
```

```
{
  "authorization_method": "biometric"
}
```

### **Crear orden Point** 

El backend de Ciervo utilizaría la integración oficial de Mercado Pago Point para crear la orden destinada al terminal correspondiente. (Mercado Pago) 

```
Ciervo Backend
      ↓
Mercado Pago API
      ↓
POST /v1/orders
      ↓
terminal_id
      ↓
Point
```

# **13. Ejemplo real** 

Carlos tiene: 

```
Mastercard ••••4582
Visa ••••7219
```

Selecciona: 

#### **Mastercard ••••4582** 

y registra: 

```
NFC Ciervo #000182
```

Luego va a un comercio. 

Compra: 

#### **$12.500** 

El comercio genera el cobro en su Point. 

Ciervo recibe/identifica la operación: `NFC #000182 ↓ Usuario Carlos ↓ Tarjeta Mastercard ••••4582 ↓ ¿Autorizar $12.500? ↓ HUELLA ↓ APROBADO ↓ Mercado Pago ↓ Point` 

```
       ↓
APROBADO ✓
```

El usuario recibe: 

**Pago aprobado** $12.500 Mastercard ••••4582 Comercio: XXXXX NFC Ciervo #000182 

# **14. Arquitectura recomendada para Ubitt/Ciervo** 

Esto además puede ser muy potente para **Ciervo + Ubitt** : 

```
                    CIERVO APP
                         │
             ┌───────────┴───────────┐
             │                       │
        TARJETAS                  NFC
             │                       │
       Visa/Mastercard          NFC Ciervo
             │                       │
             └───────────┬───────────┘
                         │
                    CIERVO BACKEND
                         │
                Payment Orchestrator
                         │
              ┌──────────┴──────────┐
              │                     │
        Mercado Pago           Otros PSP
              │
           Point API
              │
          TERMINAL
              │
          COMERCIO
```

Esto permitiría que **Ciervo sea la capa inteligente que decide qué medio de pago utilizar** , mientras que Mercado Pago procesa el cobro. 

La documentación actual de Mercado Pago contempla justamente la integración de Point mediante API, creación de órdenes, terminales, estados, cancelaciones y reembolsos. (Mercado Pago) 

**Punto clave:** antes de desarrollar la parte "NFC acercado al Point → tarjeta predeterminada", habría que validar con Mercado Pago si su integración disponible para Chile permite exactamente ese modelo de **identificación externa + selección/tokenización de tarjeta** . La API de tarjetas guardadas y la API Point existen, pero eso no significa automáticamente que un NFC Ciervo pueda seleccionar silenciosamente una tarjeta guardada en un Point físico. (Mercado Pago) 

#### <u>Documentación oficial de Mercado Pago Point Guardar tarjetas y tokenización de Mercado Pago</u> 

Si quieres implementarlo en **Flutter + tu backend existente de Ciervo** , la siguiente etapa sería convertir este concepto en el **flujo técnico completo Flutter → NFC → Backend → Mercado Pago → Point → autorización → webhook → comprobante** , incluyendo **BD, tablas, endpoints y estados de cada transacción** . 

