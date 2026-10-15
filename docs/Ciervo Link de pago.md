

## Contratos para apps y paneles (backend 2026-08-23)

| Equipo | Documento |
|--------|-----------|
| App Ciervo | `docs/CIERVO-APP-LINK-DE-PAGO.md` |
| App Ubitt | `docs/UBITT-APP-LINK-DE-PAGO.md` |
| Panel Ciervo | `docs/CIERVO-PANEL-LINK-DE-PAGO.md` |
| Panel Ubitt | `docs/UBITT-PANEL-LINK-DE-PAGO.md` |

API: `/api/v1/payments/requests`. Wallet Ciervo (QR, link, PIN y NFC = el mismo cobro). **Colores:** paleta ya predeterminada de cada app/panel; no copiar mockups.

<!-- Start of picture text -->
msm Dynamic a<br>| S|| a $25PAY 123444987ele: $25<br>e Using payment app, Staticcode<br>consumer scans<br>QR code or enters Scan QROR code pr eoupg)laa ~~ <Q QRMerchant code, Merchant presents ID<br>Merchant ID, and and transaction amount<br>confirms payment to consumer<br>[12340a9e7 | [ s2 ILinl<br>Consumer Merchant<br>Enter Merchant ID Enter amount and<br>confirm payment<br>Sends data Notification a<br>to initiate of payment _<br>MPQR payment cane and notifies them of<br>payment<br>Payment API Payment Transaction<br>Response Response<br>o u 7) Approves<br>fal o G ro. > oon, or declines<br>Originating Institution / Payment AP! Payment Transaction Receiving<br>Transaction Originator Request Request Institution<br>@ Secures funds<br>from consumer's<br>Funding Account<br><!-- End of picture text -->



<!-- Start of picture text -->
9:41 Ga or) 9:41 GD ae<br>+ ‘Topup<br>9:41 GD a><br>+  ‘Topup &<br>Bank Transfer<br><> HSBC Bank ><br>Scan This to Receive Payment<br>citi Citi Bank > [al ok| [al a Cameron Greer .<br>Online Payment [ml t RenaCarter Rena Carter EvaGross EvaGross<br>P Paypal aa Share Via<br>Google Pay > MarcusOxdrtsd41Q3. Lovitt(3) MMai Ldp © 19)©]<br> ) Google Pay ><br><!-- End of picture text -->



<!-- Start of picture text -->
@& ACCOUNTS = €«) TRANSACTIONS Approve This?<br>‘You have 4 Ponding Money Request COLLEGE SPENDING In Account: CLOTHING<br>¢ $6.42 Haley wants Mom to add $98.00 to the<br>Lunch = “1234 8 Ds<br>+] Money $23,50 > OWED TO CARD HERE'S WHY<br>=] ""1234)— I need yoga pants!<br>Wed | CHIPOTLE 0408 $16.72<br>+) So viesen4235) Waa: $504.01, > SETTLED‘28 | COLLEGE STATI TX 5 arated© )§ 40.00 for this request<br>+] eo Donations $51.37 > SATiorna coxaTransfer in:deposit Wookly $64.00> Zippo. | doen't apprawe<br>Tice tg srrTLeo come . ANY COMMENTS FOR HALEY?<br>on aaebyelobell ahaa! rl cover what the bargain brand would<br>+)  — | College $6.42 > SATi0vrad ANTONIOSTHE COLLEGE PIZ7ZABY STATI .58.93><br>+ — bem.eeFund| adi $420.00 > semenme)jorFRI | TMTransferInterest deposit in: Weeklysi0s31 card $0.11> ia: [ream<br>core | Chena ncate Aotoeete | Chechiwts ic] GN OUT<br><!-- End of picture text -->

Pay in the app 



<!-- Start of picture text -->
’ 4 a<br>| 4<br><!-- End of picture text -->



<!-- Start of picture text -->
|<br><!-- End of picture text -->



<!-- Start of picture text -->
9:41 us oo<br>< Payment request info<br>| RoadFix LTD<br>is requesting payment<br>ORO)Rad »<br>ee<br>OU= 0d), e ee<br>| Fenf°7 § * 3°<br><¢ ox<br>OkPat 53<br>Brake pads replacement<br>01.09.2025<br>oe CustomiseAdd a product yourimage paymentand collect linkyour ><br>Copy and share<br><!-- End of picture text -->



<!-- Start of picture text -->
= NameR300.00of payer: Charles st to get paid<br>Kets ae See fe. and secure ( )<br>mI Bid into<br>ad Pact<br>TGjjd= ek oP<br>[] -/|fi =| Lt,el)<br>or send link<br>e @- age<br>Whatnapp Monsenger ‘Copy brik ams<br>dan on Corntinue ><br>Send another request<br><!-- End of picture text -->

# **2. Estructura universal** 

Cada solicitud debe contener: 

```
PAYMENT_REQUEST
│
├── payment_request_id
├── creator_id
├── payer_id
├── beneficiary_id
├── merchant_id
├── authorization_user_id
├── amount
├── currency
├── concept
├── payment_method
├── authorization_type
├── origin
├── destination
├── status
├── expiration
├── security_token
└── metadata
```

### **`origin`** 

Determina desde dónde nació: 

```
USER
MERCHANT
TRANSPORT
KIDS
GROUP
MARKETPLACE
CHAT
QR
NFC
API
```

### **`payment_method`** 

```
WALLET
CARD
QR
PIN
NFC
BANK
THIRD_PARTY
```

### **`authorization_type`** 

```
NONE
SELF
PARENT
THIRD_PARTY
GROUP
MERCHANT
```

# **3. Los cuatro modos universales** 

El sistema mantiene los cuatro métodos que definimos: 

### 🟢 **PAGAR** 

El usuario paga directamente. 

```
Solicitante
   ↓
Usuario
   ↓
Pago
```

### **🔵 PAGA POR MÍ** 

Otra persona realiza el pago. 

```
Carlos
  ↓
"Paga por mí"
```

```
  ↓
María
  ↓
Paga
  ↓
Comercio
```

### 🟣 **AUTORÍZAME** 

Otra persona autoriza la operación. 

```
Carlos
```

```
  ↓
Solicitud
```

```
  ↓
María
```

```
  ↓
AUTORIZAR
```

```
  ↓
CIERVO
```

```
  ↓
Ejecutar pago
```

### 🟠 **SOLICITAR PAGO** 

Un usuario solicita dinero a otro. 

```
Carlos
```

```
  ↓
```

```
Solicita $20.000
  ↓
María
  ↓
Paga
  ↓
Carlos
```

# **4. CIERVO Kids** 

Aquí el motor cambia las **reglas** , no el sistema de pagos. 

Ejemplo: 

### **Niño solicita $10.000** 

```
NIÑO
 ↓
CREAR SOLICITUD
 ↓
$10.000
 ↓
PADRE / TUTOR
```

El sistema revisa: 

```
¿Está autorizado?
¿Está dentro del horario?
¿Está dentro del límite?
¿El comercio está permitido?
¿Existe saldo?
¿Requiere aprobación?
```

Si requiere autorización: 

```
PENDIENTE_AUTORIZACION
        ↓
PADRE
        ↓
AUTORIZAR
        ↓
PAYMENT_ENGINE
        ↓
PAGO
```

### **Regla importante** 

El niño **nunca necesita conocer las credenciales financieras del padre** . 

El padre autoriza mediante su propio mecanismo de autenticación. 

# **5. Comercio** 

El comercio también utiliza exactamente el mismo motor. 

Ejemplo: 

### **Comercio genera solicitud** 

```
COMERCIO
 ↓
Crear pago
 ↓
$25.000
 ↓
Cliente
```

Puede enviar: 

#### **QR** 

**Link** 

**PIN** 

**NFC** 

o: 

**Paga por mí** 

## **Ejemplo comercio + tercero** 

Cliente: 

"Paga por mí" 

Busca: 

#### `@Maria` 

CIERVO genera: 

```
PAY-938271
```

María recibe: 

Solicitud de pago de Restaurante XYZ $25.000 

María paga. 

El comercio recibe: 

#### **PAGO CONFIRMADO** 

# **6. Transporte CIERVO** 

Aquí el motor puede funcionar incluso antes de conocer el monto definitivo. 

Ejemplo: 

```
USUARIO
```

```
 ↓
Solicita viaje
 ↓
TRANSPORTE
```

```
 ↓
Reserva PAYMENT_REQUEST
 ↓
Viaje
```

```
 ↓
Calcula tarifa
```

```
 ↓
Actualiza monto
```

```
 ↓
Confirmar
```

```
 ↓
PAYMENT_ENGINE
```

Por ejemplo: 

```
Estimado:
$8.000
```

```
Final:
$9.250
```

El sistema actualiza la solicitud antes de ejecutar el cobro. 

# **7. Transporte + “Paga por mí”** 

Ejemplo: 

Carlos solicita un vehículo. 

Selecciona: 

#### **PAGA POR MÍ** 

Busca: 

#### `@Maria` 

CIERVO envía: 

🚗 Carlos solicita que pagues su viaje. 

Monto estimado: 

#### **$12.000** 

María puede: 

#### **ACEPTAR** 

o 

#### **RECHAZAR** 

Al finalizar el viaje: 

```
Tarifa final
$11.500
       ↓
PAYMENT_REQUEST
       ↓
María
       ↓
Pago
```

# **8. Pagos entre usuarios** 

El mismo motor permite: 

### **Carlos → María** 

```
Carlos
 ↓
Enviar dinero
 ↓
María
 ↓
$30.000
 ↓
Confirmar
```

Pero también: 

### **Carlos solicita dinero** 

```
Carlos
 ↓
Solicitar $30.000
 ↓
María
 ↓
Pagar
```

Por lo tanto: 

**Enviar dinero** y **solicitar dinero** son dos caras del mismo motor. 

# **9. Cuentas compartidas** 

Aquí agregaría un nuevo concepto: 

```
PAYMENT_GROUP
```

Ejemplo: 

#### **Cuenta familiar** 

```
GRUPO FAMILIAR
│
├── Padre
├── Madre
├── Hijo
└── Hija
```

La cuenta puede tener: 

- saldo 

- límites 

- miembros 

- permisos 

- autorizadores 

- reglas 

- historial 

## **Ejemplo** 

Una cuenta compartida tiene: 

#### **$500.000** 

El padre configura: 

```
Hijo
Límite diario: $20.000
Límite por operación: $10.000
Requiere autorización: Sí
```

El hijo intenta pagar: 

#### **$8.000** 

CIERVO: 

```
¿Dentro del límite?
       ↓
      SÍ
       ↓
¿Requiere autorización?
       ↓
      SÍ
       ↓
Enviar al padre
```

# **10. Autorización de terceros** 

Esto permite crear una capa mucho más potente. 

Una persona puede autorizar pagos sin ser necesariamente quien realiza la compra. Ejemplo: 

```
USUARIO
   ↓
Solicita $100.000
   ↓
AUTORIZADOR
   ↓
Aprueba
   ↓
MEDIO DE PAGO
   ↓
Pago
```

Puede ser: 

- padre 

- administrador 

- empresa 

- encargado 

- tutor 

- responsable de cuenta 

● miembro autorizado 

# **11. Sistema de reglas** 

Aquí está la verdadera evolución. 

Cada `PAYMENT_REQUEST` puede tener: 

```
PAYMENT_POLICY
```

Ejemplo: 

```
max_amount
daily_limit
monthly_limit
allowed_hours
allowed_merchants
allowed_categories
allowed_locations
requires_pin
requires_authorization
allowed_payment_methods
```

Así CIERVO no necesita crear un sistema especial para Kids. 

Simplemente: 

```
Kids = PAYMENT_ENGINE + KIDS_POLICY
```

Transporte: 

```
Transport = PAYMENT_ENGINE + TRANSPORT_POLICY
```

Comercio: 

```
Merchant = PAYMENT_ENGINE + MERCHANT_POLICY
```

Cuenta compartida: 

```
Group = PAYMENT_ENGINE + GROUP_POLICY
```

# **12. Motor de decisión** 

Cada solicitud pasa por: 

```
PAYMENT_REQUEST
       ↓
IDENTIDAD
       ↓
PERMISOS
       ↓
```

```
REGLAS
       ↓
LÍMITES
       ↓
SALDO
       ↓
AUTORIZACIÓN
       ↓
MEDIO DE PAGO
       ↓
ANTIFRAUDE
```

```
       ↓
PROCESAMIENTO
       ↓
CONFIRMACIÓN
```

# **13. Estados universales** 

Utilizaría una máquina de estados única: 

```
CREATED
```

```
   ↓
SENT
```

```
   ↓
VIEWED
   ↓
PENDING
   ↓
AUTHORIZED
   ↓
PROCESSING
   ↓
PAID
```

Estados alternativos: 

```
REJECTED
CANCELLED
EXPIRED
FAILED
INSUFFICIENT_FUNDS
BLOCKED
REQUIRES_AUTHORIZATION
```

# **14. QR, PIN, Link y NFC** 

Todos apuntan al mismo `PAYMENT_REQUEST` . 

### **QR** 

```
QR
 ↓
PAYMENT_REQUEST
```

```
 ↓
PAYMENT_ENGINE
```

### **PIN** 

```
PIN
 ↓
PAYMENT_REQUEST
 ↓
PAYMENT_ENGINE
```

### **Link** 

```
ciervo.club/pay/{token}
 ↓
PAYMENT_REQUEST
 ↓
PAYMENT_ENGINE
```

### **NFC** 

```
NFC
 ↓
PAYMENT_REQUEST
 ↓
PAYMENT_ENGINE
```

Esto evita duplicar lógica. 

# **15. API conceptual** 

El backend debería girar alrededor de endpoints como: 

```
POST /payments/requests
GET /payments/requests/{id}
POST /payments/requests/{id}/send
POST /payments/requests/{id}/authorize
POST /payments/requests/{id}/reject
POST /payments/requests/{id}/pay
POST /payments/requests/{id}/cancel
POST /payments/requests/{id}/expire
GET /payments/requests/{id}/status
```

#### Para contactos: 

```
GET /contacts/search?q=@usuario
POST /payments/requests/{id}/recipients
```

#### Para QR: 

```
POST /payments/requests/{id}/qr
POST /payments/qr/resolve
```

Para autorización: 

```
POST /payments/requests/{id}/authorization
GET /payments/authorizations/pending
```

#### Para Kids: 

```
POST /kids/payment-policies
GET /kids/payment-requests
POST /kids/payment-requests/{id}/approve
```

#### Para grupos: 

```
POST /payment-groups
POST /payment-groups/{id}/members
POST /payment-groups/{id}/policies
```

# **16. Arquitectura definitiva** 

La estructura quedaría: 

```
                    CIERVO
                      │
               PAYMENT ENGINE
                      │
        ┌─────────────┼──────────────┐
        │             │              │
    REQUEST         POLICY        SECURITY
        │             │              │
        └─────────────┼──────────────┘
                      │
               AUTHORIZATION
                      │
                PAYMENT ROUTER
                      │
       ┌──────────────┼───────────────┐
       │              │               │
     WALLET          CARD            BANK
       │              │               │
       └──────────────┼───────────────┘
                      │
                 TRANSACTION
                      │
                NOTIFICATION
```

## Implementación backend (2026-08-23)

Motor interno de wallet (no Mastercard MPQR). Contratos para cada producto:

| Equipo | Documento |
|--------|-----------|
| App Ciervo | `docs/CIERVO-APP-LINK-DE-PAGO.md` |
| App Ubitt | `docs/UBITT-APP-LINK-DE-PAGO.md` |
| Panel Ciervo | `docs/CIERVO-PANEL-LINK-DE-PAGO.md` |
| Panel Ubitt | `docs/UBITT-PANEL-LINK-DE-PAGO.md` |

**Colores:** cada app/panel usa su paleta ya predeterminada. No copiar naranjas/azules/verdes/morados de los mockups.

Y arriba del motor: 

```
CIERVO KIDS
CIERVO COMMERCE
CIERVO MOVE
CIERVO MARKETPLACE
CIERVO CHAT
CIERVO CLUB
CIERVO WALLET
CUENTAS COMPARTIDAS
USUARIOS
```

Todos consumen **el mismo Payment Engine** . 

## **Resultado** 

La filosofía debería ser: 

**“CIERVO no crea diferentes sistemas de pago; crea diferentes experiencias sobre un mismo motor universal de solicitudes, autorización y ejecución de pagos.”** 

Esto te permite que un mismo `PAYMENT_REQUEST` pueda comenzar en **Ciervo Kids** , pasar por una **autorización parental** , ejecutarse mediante **wallet** , utilizar un **link** , **QR, PIN o NFC** , y terminar pagando a un **comercio o conductor** , sin duplicar la lógica financiera. 

