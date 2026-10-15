# Ciervo Club — qué hace la app hoy, cómo se ve y cuánto cuesta

Guía para alguien que nunca abrió el programa. Describe lo que la aplicación móvil muestra en pantalla hoy, qué puede hacer cada tipo de persona, y cómo se manejan precios, comisiones y ejemplos con números.

Fecha de esta guía: 12 de octubre de 2026. Está hecha mirando la app Flutter actual (`ciervo_clud`) y los contratos de producto que esa app consume.

---

## 1. Qué es Ciervo, en una frase

**Ciervo Club** es una aplicación de celular para vivir la ciudad y pagar dentro de ella: descubrir restaurantes y planes, reservar, pedir domicilio, comprar entradas, chatear, guardar dinero en una billetera digital y controlar el gasto de los hijos.

No es solo un banco y no es solo una guía de restaurantes. Es las dos cosas juntas, más un chat, un código QR personal y reglas familiares.

Cada persona tiene un **CIERVO ID**: un código propio, como un número de cuenta visible. Ese código se muestra en el perfil, en el QR y en la tarjeta digital. Sirve para que otra persona te encuentre, te transfiera o te recargue.

La moneda que ves depende del país de la cuenta. En Colombia se muestra en pesos colombianos (`COP`). En Chile, en pesos chilenos (`CLP`). También existen México (`MXN`), Perú (`PEN`) y Argentina (`ARS`). Los precios oficiales de los planes de Ciervo se guardan en dólares (`USD`) y el servidor los convierte a la moneda del país antes de cobrar.

En pantalla el dinero se ve así, sin decimales y con punto de miles:

`COP 20.000`

Eso significa veinte mil pesos colombianos. `CLP 20.000` significa veinte mil pesos chilenos.

---

## 2. Cómo se ve, antes de entrar a cada pantalla

### Colores y dos modos

Al entrar, después de iniciar sesión, la app pregunta cómo quieres ver la ciudad:

- **Día.** Fondo claro, crema y dorado. Pensado para el día.
- **Noche.** Fondo oscuro, casi negro, con acentos dorados. Pensado para la noche.

Si todavía no elegiste, la app sugiere uno según la hora del celular. Puedes cambiarlo después desde Perfil, en **Cambiar experiencia Día / Noche**. El modo cambia el tema visual y también el tipo de planes que el inicio te muestra.

El color de marca es el **dorado**. Los botones importantes, los íconos activos y los montos destacados usan ese dorado. Las tarjetas de servicio del inicio son cuadradas, con borde dorado y un ícono o el logo del ciervo.

### La barra de abajo (persona adulta)

Cuando entras como adulto, abajo hay cinco botones fijos:

| Botón | Qué abre |
|---|---|
| **Inicio** | La ciudad: búsqueda, categorías, comercios, bonos y la grilla de servicios |
| **Chat** | Conversaciones, como una bandeja de mensajes |
| **QR** | Tu código QR de Ciervo, en el centro, con el logo |
| **Reservas** | Tus reservas de restaurantes y planes |
| **Perfil** | Tu cuenta y el menú hacia wallet, Kids, membresía, pedidos y ajustes |

Si hay avisos nuevos, el botón muestra un número rojo (mensajes sin leer, reservas, promociones).

### La barra de abajo (menor, cuenta Kids)

Un niño o adolescente con cuenta Kids no ve la misma app. Ve cinco pestañas propias:

| Botón | Qué abre |
|---|---|
| **Wallet** | Su saldo, límites y movimientos |
| **Comercios** | Solo los negocios que su tutor le permitió |
| **Inicio** | Accesos rápidos de Kids |
| **Chat** | Chat con la familia |
| **Perfil** | Su foto, apodo y datos |

Un tutor puede abrir una **vista previa** para ver la app casi como la ve su hijo (Inicio, Comercios, Familia, Wallet).

---

## 3. Quién puede entrar y qué ve

| Quién | Cómo entra | Qué ve primero |
|---|---|---|
| Adulto (cliente) | Correo y contraseña, o registro | Elección Día/Noche y luego Inicio |
| Menor (Kids / Pass) | Usuario y PIN, no el correo del adulto | Su propia app de 5 pestañas |
| Personal de un negocio (staff) | Su cuenta de trabajo | Escáner QR de clientes y pedidos del local |
| Dueño de negocio | Su cuenta | Cobro con datáfono Mercado Pago Point, si tiene terminal |
| Repartidor | Desde Perfil → **Trabajar como domiciliario** | Pedidos en mapa, PIN de entrega y liquidaciones |

Hay pantallas de dueño y superadministrador marcadas como tablero, pero el uso diario real de esta app es el del cliente, el menor, el personal del local y el domiciliario.

---

## 4. Recorrido visual, pantalla por pantalla

### 4.1 Abrir la app

1. **Splash.** Pantalla de carga con la marca mientras revisa si ya hay sesión.
2. **Entrar.** Login y registro unificados por correo. También hay recuperación de contraseña y verificación del correo.
3. **Registro.** Pide datos del perfil y ubicación (país y división administrativa: ciudad, comuna, etc.).
4. **Login Kids.** Usuario + PIN. El registro de un menor lo hace el tutor, no el niño solo en esa pantalla pública.
5. **Día o Noche.** Dos tarjetas grandes. Al tocar una, el fondo cambia al instante. Un botón continúa al inicio.

### 4.2 Inicio (lo primero que ve un adulto)

De arriba hacia abajo, al hacer scroll:

1. **Barra superior.** Modo Día/Noche, acceso a Ciervo AI y botón de filtros.
2. Título **Explora Ciervo** y una línea del estilo `Noche · cerca de ti` o `Día · Bogotá, CO`.
3. **Buscador** de comercios, eventos y promociones.
4. El **país** de la cuenta (ícono de globo + nombre).
5. Botón dorado **Tickets y eventos**.
6. Botón **Marketplace**.
7. Tarjeta **Ciervo AI** (siempre visible, aunque no hayas pagado el asistente).
8. Si el celular no dio permiso de ubicación, una tarjeta para permitirla, seguir sin GPS o abrir ajustes.
9. **Categorías** en fila horizontal (comida, vida nocturna, etc., según lo que devuelva el servidor).
10. **Resultados:** tarjetas de lugares cercanos. Si no hay, un vacío que dice **Sin resultados** y un botón **Ampliar radio**.
11. **Feed de actividad:** lo que está pasando cerca (promos, cashback).
12. **Banners de campañas** pagadas por negocios.
13. **Favoritos.**
14. Grilla **Servicios CIERVO**, título “Todo lo que puedes hacer desde aquí”. Son cuadros dorados. La lista exacta es:

| Cuadro | Subtítulo que se lee | A dónde lleva |
|---|---|---|
| Ciervo AI | Planes; tú confirmas | Chat del asistente o pago para activarlo |
| Leer QR | Escanear | Cámara para leer un QR |
| Vaku | Planes en grupo | Planes compartidos con amigos |
| Mi wallet | Saldo y movimientos | Billetera |
| Pindunk | Que alguien pague por ti | Pedir que otra persona te pague |
| Link de pago | QR, PIN o NFC Ciervo | Crear o pagar un cobro |
| Autorizarme | el pago en línea | Si eres adulto: solicitudes de tus hijos. Si eres menor: pedir autorización |
| Paga por PIN | Asignar PIN | Administrar PIN o cobrar con PIN |
| Tickets | Cine y eventos | Catálogo de entradas |
| Marketplace | Promos y tiendas | Promociones y tiendas |
| Reservas | Restaurantes, planes y más | Tus reservas |
| Amigos | Solicitudes y chat 1:1 | Lista de amigos |
| Envíos de regalo | Enviar detalles con amor | Regalo desde el chat |
| Crear envío | Dinero al instante | Elige transferir o envío seguro |
| Solicitudes Kids | Ver solicitudes | Pedidos de pago de los menores |
| Solicita delivery | Pide lo que quieras | Te manda a elegir un comercio en Inicio |
| Busca tu comercio | Descubre comercios cerca de ti | Vuelve al buscador del inicio |
| QR de prueba | Solicita tu QR gratis | Formulario de prueba comercial |
| Registrar tarjeta Kids | Vincular tarjeta | Lista de hijos |
| Cuenta respaldo Kids | Configurar respaldo | Tarjetas del tutor |
| Estado de cuenta | Movimientos y saldo | Historial financiero |
| Tap Pay | Paga sin contacto | Pago NFC |
| Tarjeta física | Pide tu tarjeta | Tarjetas NFC físicas |

15. **Bonos cerca de ti.**
16. **Bonos de tus favoritos.**

Puedes jalar la pantalla hacia abajo para recargar.

**Filtros inteligentes.** El botón de filtros deja acotar por categoría, distancia y otros criterios que el servidor entiende. El contador del botón dice cuántos filtros están activos.

### 4.3 Ficha de un comercio

Al tocar un lugar se abre su ficha. Ahí se ve:

- Nombre, fotos, dirección, horarios y promociones.
- Tu CIERVO ID en una etiqueta.
- Catálogo de productos, con filtros por subcategoría.
- Botones grandes: **Comprar**, **Pedir domicilio**, **Reservar**.
- **Calificar** o **Editar** la reseña (1 a 5 estrellas).
- Chat con el negocio.
- Favorito y compartir.
- Si tienes hijos, puedes enviar el pedido a un contacto Ciervo o asociarlo a un hijo.

**Comprar** arma el pedido dentro de la app. **Pedir domicilio** abre el checkout de entrega (productos + tarifa de envío). **Reservar** pide fecha, hora y número de personas. Si la reserva exige un anticipo, la app abre el pago de Mercado Pago con el monto que definió el negocio. El precio de una mesa o de un plato no lo inventa Ciervo: lo manda el comercio.

### 4.4 Chat

La pestaña **Chat** es una bandeja: foto o inicial, nombre, último mensaje y un número si hay no leídos.

Dentro de una conversación puedes:

- Escribir texto.
- Enviar imagen.
- Enviar ubicación.
- Grabar una **nota de voz**.
- Ver **videos** en una burbuja.
- Usar botones de acción. En un chat normal el botón base es **Pagar**. En un chat familiar aparecen **Solicitar pago**, **Comercio QR** y **Autorizar**.

También hay chat de un plan Vaku, chat con el domiciliario y chat familiar entre tutores sobre un hijo.

**Amigos** es una pantalla aparte: solicitudes de amistad y, desde ahí, un chat uno a uno.

### 4.5 QR (el botón del centro)

Aquí está tu identidad de pago:

- Tu QR personal (el CIERVO ID dibujado como código).
- Escanear el QR de otra persona o de un comercio.
- Según lo que lea, la app decide: pagar en un local, ver a un usuario, abrir un link de pago, una entrada, un bono, etc.
- Una billetera de “cosas” que no son dinero en efectivo: entradas, regalos, beneficios, cupones y puntos.

### 4.6 Reservas

Lista de tus reservas, agrupadas. Cada una puede mostrar un QR de la reserva. Puedes buscar por código. Desde el detalle invitas a otros usuarios Ciervo del mismo país; ellos aceptan o rechazan y, si aceptan, su QR también sirve para entrar. El cupo de invitados es el número de personas de la reserva menos tú.

Si el local pide anticipo, la pantalla de prepago crea el cobro y abre Mercado Pago. Al volver a la app, revisa si el pago quedó hecho.

### 4.7 Perfil (el menú de toda la cuenta)

Arriba: foto, nombre y CIERVO ID. Si faltan nombre, apellido o correo, una tarjeta pide completar el perfil.

Debajo, una lista:

- Verificación de identidad (KYC: foto del documento por delante, por detrás y selfie).
- Mis tarjetas.
- NFC de pago.
- Historial de pagos familiares.
- Mi Membresía.
- Mis Favoritos.
- Bonos y cupones.
- Mis bonos.
- Mis Beneficios.
- Cashback y puntos.
- Cambiar experiencia Día / Noche.
- Mis pedidos.
- Editar perfil.
- Trabajar como domiciliario.
- Notificaciones.
- Configuración.
- Ayuda.

Desde aquí también se llega a **Ciervo Kids / Familia**.

**Configuración y legal:** usuarios bloqueados, reportes, solicitud de tus datos, términos y privacidad.

**Notificaciones:** centro dentro de la app, preferencias, y al tocar un aviso la app abre el lugar correcto (chat, wallet, domicilio, reserva, bono, Vaku, envío seguro, NFC de un hijo, “paga por mí”, QR o perfil). El sonido de aviso de Ciervo está incluido en la app.

### 4.8 Wallet (billetera)

Es el tablero del dinero. Se ve una **tarjeta digital** con el look de Ciervo (nombre, saldo, marca). Debajo:

- Saldo disponible.
- Dinero **retenido** (apartado, por ejemplo un envío seguro que todavía no se libera).
- Balance total.
- Accesos: recargar, transferir, pedir dinero (Pindunk), solicitudes, historial, PIN, link de pago, NFC, notificaciones.

**Recargar** mete dinero desde Mercado Pago a tu saldo Ciervo.

**Recargar a otro** usa el CIERVO ID de esa persona.

**Transferir** es un envío instantáneo de tu saldo al saldo de otra persona Ciervo.

**Pindunk / solicitar dinero** es lo contrario: le pides a alguien que pague por ti. Esa persona aprueba o rechaza.

Si el saldo no alcanza, aparece un aviso con el monto que falta, por ejemplo: “Necesitas COP 45.000 y tu saldo no alcanza.”

### 4.9 Link de pago

Pantalla titulada **Link de pago**. El texto dice: “Cobra o paga con el mismo QR, link, PIN o NFC de Ciervo.”

Tres botones:

- **Solicitar / cobrar** — creas un cobro. Ciervo genera un QR, un enlace y un PIN. En esta pantalla la app avisa: “Ciervo genera un QR, link y PIN. No calculamos comisiones aquí.” La comisión, si existe, aparece después, en el resumen.
- **Escanear o ingresar PIN** — pagas un cobro que otra persona creó.
- **Bandeja de solicitudes** — lo que te pidieron y lo que pediste.

Un menor ve la misma idea, pero el texto es: “Pide un pago. Tu tutor autoriza desde su Ciervo.” Sus botones son **Pedir a mi tutor** y **Mis solicitudes**. El menor no escanea para cobrar.

### 4.10 Tap Pay (NFC, pago sin contacto)

Tres pasos en pantalla:

1. Escribes el **monto**. Aquí no se muestra comisión.
2. Eliges **método**: saldo Ciervo, Mercado Pago, Visa o Mastercard guardada.
3. **Resumen.** Aquí sí aparece el desglose que calculó el servidor: subtotal, comisión, impuesto, descuento, cashback y total.
4. Acercas el teléfono al lector y queda una sesión de pago activa.

También existe el registro de una **tarjeta física** Ciervo: se acerca el plástico, la app lee un identificador (no el número de una Visa) y lo asocia a una tarjeta ya guardada. Ejemplo de lo que el tutor ve al elegir: “Mastercard •••• 4582” o “Visa •••• 7219”. Ciervo no guarda el número completo ni el CVV.

### 4.11 PIN

Dos caminos desde el cuadro **Paga por PIN**:

- **Administrar PIN:** crear PINs ligados a tu wallet. El plan gratuito tiene un tope de 3 PIN al día. Plus y superiores, ilimitados. Si te pasas, el servidor responde que alcanzaste el límite del plan.
- **Cobrar con PIN:** la otra persona escribe el PIN para pagarte.

### 4.12 Envío seguro

Desde **Crear envío** sale una hoja con dos opciones:

- **Transferir dinero** — llega al instante.
- **Envío seguro** — el dinero queda retenido. Hay un PIN. Quien recibe valida el PIN. Se puede cancelar, disputar o liberar. En el detalle se lee cuánto queda retenido, por ejemplo `Retendremos COP 80.000`.

Al crear el envío seguro hay un campo de comisión que escribe quien arma el envío. No es un porcentaje fijo de Ciervo en esa pantalla: es parte de los datos del envío.

### 4.13 Vaku (planes en grupo)

Vaku (en código, Vakupli) es un plan compartido: una cena, un viaje corto, una salida. La pantalla se llama **Vaku**.

Puedes:

- Crear un plan (nombre, descripción, privado o no).
- Invitar gente.
- Ver un contador: el plan dura **24 horas** desde que se crea. Si se acaba el tiempo, se puede editar, cancelar o borrar.
- Chatear dentro del plan.
- Dividir el gasto. Cada quien aporta en la moneda del país de quien creó el plan. Si alguien intenta pagar en otra moneda, el servidor lo rechaza.
- Pagar tu parte con el saldo. Si no alcanza, una hoja muestra cuánto falta y qué tarjeta puede cubrirlo.
- Comprar **cupos extra** si el grupo no cabe en tu plan de membresía.

Los cupos (personas contando a quien crea el plan):

| Tu membresía | Invitados | Personas en total |
|---|---|---|
| Gratis | 3 | 4 |
| Plus | 7 | 8 |
| Gold | 11 | 12 |
| Platinum | 15 | 16 |

Un pack extra suma **4 invitados**. Ejemplo: plan gratis + 1 pack = 7 invitados y 8 personas en total, igual que Plus.

Si te quedas sin cupos, un diálogo dice **Sin cupos** y ofrece **Comprar cupos**.

### 4.14 Tickets (entradas)

Botón **Tickets y eventos** o el cuadro Tickets. La pantalla se llama **Tickets**.

Arriba, chips de filtro:

- Todos
- Cine
- Conciertos
- Deportes
- Teatro
- Otros

Luego país y ciudad. El catálogo también puede filtrar por precio mínimo y máximo; esos precios los trae cada evento, no un tarifario de Ciervo.

Al abrir un evento ves lugar, fecha y precio. El pago de la entrada usa:

- **Saldo Ciervo**
- **Wallet**
- **Puntos**

**Mis entradas** lista lo que ya compraste. Desde el detalle puedes:

- Ver el código (`TK...`) y el estado.
- Cancelar (pregunta: “¿Seguro que quieres cancelar esta entrada?”).
- Pedir reembolso (pregunta de confirmación).
- Regalarla a otro contacto Ciervo. Al aceptar, el QR cambia de dueño.

### 4.15 Cine (flujo de butacas)

Además del catálogo general, hay un flujo de película:

1. Lista **Películas**.
2. **Funciones** de esa película: cine, hora y cupos libres.
3. **Selecciona asientos**, con la palabra PANTALLA arriba y cada butaca con su código.
4. **Reserva** y botón **Pagar con Wallet** o **Pagar reserva con Wallet**.
5. Si quien pide es un menor, aparece **Solicitud de cine**: el tutor ve **Aprobar con Wallet** o **Rechazar**. El menor puede **Cancelar solicitud** o seguir a elegir asientos cuando ya está autorizado.

El precio de la función lo define el cine. La app lo muestra y lo cobra contra el saldo.

### 4.16 Marketplace

Tiendas y promociones. Cada promo puede mostrar:

- Porcentaje de descuento, por ejemplo `-20%`.
- Cashback (un porcentaje o un monto).
- Puntos.
- Si es solo para miembros o solo premium.
- Si permite reserva.

En el **Checkout**:

- Título y nombre del negocio.
- Método: `CIERVO` (saldo), `CONTACT` o `PENDING`.
- Cantidad con botones menos y más.
- Caja de cuentas: **Subtotal**, **Descuento**, **Cashback**, **Puntos**, **Total**.
- Botón **Confirmar compra**.

Esos cuatro montos los calcula el servidor al cambiar cantidad o método. La app no inventa el descuento.

Después vas a **pedidos del marketplace**.

### 4.17 Delivery (domicilio)

El cliente no crea un domicilio “al aire”. El cuadro **Solicita delivery** avisa: “Elige un comercio en Inicio y pide delivery desde su ficha.”

En el checkout se ve:

- Opción de recoger en el local o recibir en casa.
- **Subtotal productos**.
- **Envío**, si la tarifa es mayor que cero.
- **Total** = productos + envío.

Ejemplo de la línea que arma la pantalla: `Subtotal COP 45.000 + envío COP 8.000`.

Puedes mandar el pedido a otro contacto Ciervo (un regalo). Pagas tú. Los dos ven el PIN o QR de retiro. Un menor no puede ser destinatario de ese regalo.

**Mis pedidos** sigue el estado: pendiente, en camino, entregado.

**Si trabajas como domiciliario** ves:

- Postularte.
- Ponerte disponible o desconectado.
- Pedidos libres en un mapa.
- Tus entregas, con **PIN de recogida** y **PIN de entrega**.
- Chat con el cliente.
- Cuenta bancaria para que te paguen (banco, tipo de cuenta, número, titular, documento). En Chile los tipos se leen Cuenta corriente, Cuenta de ahorro, Cuenta vista o Cuenta RUT.
- Historial de liquidaciones.
- Una tarjeta **Desglose de entrega** con distancia, tarifa, comisión Ciervo, tu ganancia, propina y kilómetros extra. Ese desglose es para quien reparte. Al cliente final se le muestra subtotal + envío, no esa comisión interna.

### 4.18 Ciervo AI

Siempre hay una entrada, aunque no pagues. La tarjeta del inicio y el cuadro **Ciervo AI** abren un chat.

Si no pagaste, el botón dice algo como: **Activar con Mercado Pago — USD 10**, y al lado el monto local si el servidor lo manda.

Si ya pagaste, eliges un modo:

- General
- Finanzas
- Comercio
- Movilidad

Escribes, por ejemplo: “Quiero cenar con María el sábado”. La respuesta propone un plan. **No cobra ni reserva sola.** Tú confirmas y recién ahí la app usa wallet, marketplace o reservas de verdad.

Arriba se ven los tokens que te quedan hoy.

### 4.19 Membresía

Pantalla **Mi Membresía**. Lista de planes con nombre, descripción, beneficios, límites y precio. El plan actual se marca. Uno puede salir como recomendado.

En cada plan de pago el precio se ve en moneda local si el servidor la manda, por ejemplo `COP 19.960 / Mensual`. Debajo, la referencia en dólares: `Referencia: USD 5` (el formateador redondea a peso entero, así que USD 4,99 se acerca a USD 5 en esa línea de referencia). El plan gratis dice **Gratis**.

Puedes suscribirte (el gratis se activa al momento; el de pago abre Mercado Pago), renovar y cancelar. Si faltan 7 días o menos, o estás en mora, la pantalla pide renovar. Después del vencimiento hay **10 días de gracia**: sigues con los beneficios. Si no renuevas, pasas al plan gratis.

La primera vez que entras al inicio, si eres elegible, puede salir una hoja: **las primeras 200 personas** activan **Plan Gold gratis por 60 días**.

### 4.20 Bonos, cashback y puntos

- **Bonos cerca de ti** y **bonos de favoritos** en el inicio.
- Catálogo para reclamar y redimir. Un bono puede ser un porcentaje (`-15%`) o un beneficio del local.
- **Cashback y puntos:** lo que te devolvieron por comprar. El porcentaje depende de tu plan (ver sección 6).
- Campañas: banners que un negocio pagó para aparecer.

### 4.21 Estado de cuenta

**Estado de cuenta** agrupa movimientos y los etiqueta en español:

- Recargas
- Reembolsos
- Comisión Ciervo
- Ajustes
- Pagos NFC / tap
- Transferencias
- Membresías
- Pedidos
- Bonos y recompensas
- Solicitudes de pago
- Otros ingresos
- Otros pagos

También ves saldo disponible, retenido y total. Se puede compartir un recibo en texto.

### 4.22 Prueba comercial (QR gratis para un negocio)

El cuadro **QR de prueba** abre **Prueba comercial**. El texto dice que pides un QR gratis y que coordinan una visita en 72 horas. Aclara que esto no reemplaza el alta formal del negocio.

El formulario pide: nombre del negocio, nombre comercial, país, comuna, NIT o RUT, dirección, teléfono, nombre de contacto y correo. Al enviar: “Solicitud #… recibida. Un ejecutivo te visita en 72 h si se aprueba.”

Esto no tiene precio. Es una solicitud.

### 4.23 Datáfono (Mercado Pago Point)

Si eres dueño y tienes un terminal Point vinculado, la pantalla de cobro deja:

- Elegir el negocio.
- Elegir el terminal.
- Escribir monto y descripción.
- Marcar si se imprime ticket.
- Cobrar y esperar a que el datáfono confirme.

El monto lo escribe el cajero. Ciervo registra el pago, el recibo y la comisión cuando el terminal responde.

### 4.24 Personal del local

Quien trabaja en el negocio ve:

- Escanear el QR del cliente.
- Historial de escaneos.
- Pedidos del local y su estado, desde pendiente hasta entregado.

### 4.25 Transporte

Módulo piloto. Texto: “Administra tus tarjetas de transporte y consulta descuentos disponibles en tu ciudad.” Puedes crear una tarjeta de transporte. Si la ciudad no tiene descuentos cargados, dice **Sin descuentos**.

### 4.26 Lo que ve un menor (Kids), en detalle

Inicio del menor, grilla **Servicios CIERVO**:

| Cuadro | Qué hace |
|---|---|
| Pagar con QR | Escanea en un comercio permitido |
| Solicitar pago | Pide a la familia (Pindunk) |
| Link de pago | Pide al tutor |
| Mis solicitudes | Estado de esos pedidos |
| Busca tu comercio | Solo comercios permitidos |
| Chat familia | Mensajes del hogar |
| Amigos | Otros Kids y tutores |
| Tarjetas y NFC | Registrar el dispositivo o la tarjeta |
| Tap Pay | Le dice que abra un comercio permitido y pague NFC desde ahí |
| Mi wallet | Saldo y límites |
| Tickets | Cine y eventos |
| Historial | Sus movimientos |

Su wallet muestra saldo y, si el tutor puso topes, cuánto puede gastar.

**Lo que un menor no puede hacer:** transferir saldo a otra persona, a un teléfono, a un QR personal, por NFC entre personas, a otra cuenta Kids, ni retirar. Si lo intenta, el servidor responde que las transferencias no están permitidas. Sí puede: ver saldo, pagar en un comercio autorizado, pedir recarga y pedir que el tutor pague un comercio.

Si el saldo no alcanza, **no** se cobra en silencio la tarjeta del tutor. El menor queda esperando (`Esperando tutor`) o ve fondos insuficientes. El tutor recarga desde **su** wallet o aprueba el pago a la vista.

La tarjeta digital del menor muestra solo: primer nombre, primer apellido, `@usuario`, tipo Kids o Pass, CIERVO ID y estado. El documento completo lo registra el tutor al asociar el NFC y no se pinta en esa tarjeta.

### 4.27 Lo que ve el tutor de un menor

**Ciervo Kids:** lista de hijos, crear o editar ficha, vincular un hijo que ya existe con un código, ver su wallet, pagar en un comercio en su nombre, asociar NFC, y la vista previa “como lo ve él”.

**Reglas · nombre del hijo.** Texto: “Configura límites, comercios, horarios y pagos automáticos.” Ocho fichas:

1. **Fuente de pago.** Qué tarjeta del tutor se usa cuando no hay saldo Kids.
2. **Límites.** Por compra, por día y por mes. En la pantalla de Colombia los campos dicen `Límite por compra (COP)`, `Límite diario (COP)` y `Límite mensual (COP)`. Los números los escribe el tutor. Ciervo no trae un tope único para todos los niños.
3. **Comercios.** Categorías y locales permitidos o bloqueados.
4. **Horarios.** Días y franjas.
5. **Pago automático.** Respaldo con la tarjeta del tutor, si el tutor lo deja prendido.
6. **Reglas de aprobación.** A partir de qué monto o en qué categoría el pago se frena hasta que el tutor diga que sí.
7. **Geocerca.** Un área del mapa. Fuera de esa zona el pago no sigue.
8. **Historial de pagos** del menor.

También: métodos de pago familiares (tarjeta principal y de respaldo, con 3D Secure de Mercado Pago cuando el banco lo pide), aprobar o rechazar “paga por mí”, y el chat entre tutores.

---

## 5. Cómo leer un precio en la app

Hay tres clases de precio. Conviene no mezclarlas.

1. **Precio de Ciervo.** Lo cobra Ciervo por ser miembro, por usar el asistente o por comprar cupos de Vaku. Está definido en dólares y se cobra en tu moneda.
2. **Precio del comercio.** El almuerzo, la entrada, el domicilio, el descuento del 20%. Lo pone el restaurante, el cine o la tienda. La app solo lo muestra.
3. **Comisión.** Un porcentaje pequeño que el servidor suma en el momento de confirmar ciertos pagos con saldo. No se ve mientras escribes el monto. Se ve en el resumen.

La app **no calcula** la tasa de cambio ni la comisión. Muestra lo que responde el servidor en ese instante. Por eso dos personas en países distintos ven números distintos para el mismo plan de USD 4,99.

Los pesos colombianos y chilenos se cobran en montos enteros (sin centavos).

---

## 6. Precios que cobra Ciervo

Los números de esta sección salen del catálogo oficial del producto. El ejemplo en pesos usa casos publicados en los contratos, no una consulta en vivo a la tasa de hoy. La tasa cambia. En la app manda el número que devuelva el servidor ese día.

### 6.1 Planes de membresía (precio oficial en dólares)

| Código | Nombre en la app | Precio oficial | Quién lo ve | Cómo se paga |
|---|---|---|---|---|
| FREE | Plan Gratuito / CIERVO FREE | USD 0 | Cliente en el celular | Se activa al momento |
| PLUS | Plan Plus / CIERVO Plus | USD 4,99 | Cliente | Mercado Pago |
| GOLD | Plan Gold / CIERVO GOLD | USD 9,99 | Cliente | Mercado Pago |
| PLATINUM | CIERVO PLATINUM | USD 19,99 | Cliente | Mercado Pago |
| FAMILY | CIERVO FAMILY | USD 24,99 | Cliente | Mercado Pago |
| BUSINESS | CIERVO BUSINESS | USD 29,99 | Panel del comercio, no el listado del cliente | Mercado Pago |
| EMPRESARIAL | CIERVO EMPRESARIAL | USD 99,99 | Panel de empresas | Mercado Pago |
| CORPORATIVO | CIERVO CORPORATIVO | Cotización a medida | Panel de empresas | No hay checkout automático |

En el celular del cliente el listado normal es Gratis, Plus, Gold, Platinum y Family.

**Cada cuánto se cobra.** El catálogo histórico habla de precio “al mes”. La actualización de producto más reciente dice que el ciclo de cobro de los planes de pago es **cada 2 meses** (`Bimonthly`): pagas y quedas cubierto dos meses. El plan gratis no vence. La app escribe el periodo que mande el servidor. Si el servidor no manda periodo, la tarjeta muestra `/ mes`. Si manda mensual, dice **Mensual**. Si renuevas antes de que venza, los días que te quedaban no se pierden: el nuevo periodo se suma al final del actual.

**Ejemplo publicado de un cobro real de contrato (Colombia, Plus):**

- Plan: Plus.
- Precio oficial: USD 4,99.
- Monto cobrado en el ejemplo: **COP 19.960**.
- Proveedor: Mercado Pago Colombia.
- Fecha de la tasa citada en ese ejemplo: 29 de junio de 2026.

Ese `COP 19.960` es exactamente `4,99 × 4.000`. Sirve como regla fácil para leer el resto del catálogo **si** el dólar estuviera a 4.000 pesos. No es la tasa de hoy.

Tabla de enseñanza con esa misma regla (`1 USD = 4.000 COP`), para que los números cuadren con el ejemplo publicado de Plus:

| Plan | Dólares | Pesos del ejemplo |
|---|---|---|
| Gratis | 0 | COP 0 |
| Plus | 4,99 | COP 19.960 |
| Gold | 9,99 | COP 39.960 |
| Platinum | 19,99 | COP 79.960 |
| Family | 24,99 | COP 99.960 |
| Business (panel del local) | 29,99 | COP 119.960 |
| Empresarial | 99,99 | COP 399.960 |

Si el dólar estuviera a 3.912,50 (otra tasa que también aparece citada en el mismo contrato), Plus saldría alrededor de `4,99 × 3.912,50 = 19.523`, y la app lo mostraría redondeado como **COP 19.523**. Por eso el precio en pesos del botón puede no coincidir con la tabla de arriba: coincide con la tasa del día del cobro, y ese cobro no se recalcula si la tasa cambia después de que ya abriste el checkout.

**Qué incluye cada plan** (lo que el servidor declara y la app lista):

| Plan | Qué puedes hacer | Cashback |
|---|---|---|
| Gratis | 3 PIN al día, 1 tarjeta virtual, 0 hijos en el plan, historial de 30 días | 0% |
| Plus | PIN ilimitados, tarjeta física y NFC, 2 usuarios secundarios, soporte prioritario, domicilio preferente | 1% |
| Gold | Hasta 5 hijos, control parental, geocercas, tarjetas Kids, doble administrador. Además, si tienes una tarjeta física premium vinculada, un bloque de beneficios impresos | Según lo que mande el plan; el trial Gold es el plan Gold sin cobro 60 días |
| Platinum | Cashback más alto, viajes premium, conserje, tarjetas sin tope práctico | 2% |
| Family | Hasta 10 miembros, hijos sin tope del plan, wallet compartida, presupuesto familiar y aprobaciones | Según el plan |
| Business | QR, delivery, marketplace, tablero, API, cajeros | Del panel comercio |
| Empresarial | Hasta 100 empleados, nómina, tarjetas corporativas, API | Cotizado en el panel |
| Corporativo | Empleados sin tope, SLA 24/7, ejecutivo de cuenta | Cotización |

El cashback es dinero o saldo que vuelve después de comprar, no un descuento que baje la cuenta en la caja antes de pagar. En Plus, sobre un pago de COP 100.000, el 1% son **COP 1.000** de vuelta. En Platinum, el 2% de esos mismos COP 100.000 son **COP 2.000**.

**Prueba Gold.** Las primeras 200 personas pueden activar Gold **sin pagar durante 60 días**. Después de eso, si quieren seguir, pagan el precio del plan.

**Mora.** Al día siguiente del vencimiento empiezan 10 días de gracia. Sigues en el plan. El día 11, si no renovaste, quedas en Gratis.

### 6.2 Ciervo AI

| Concepto | Valor |
|---|---|
| Precio | **USD 10** |
| Duración | 30 días, y se renueva a otros USD 10 |
| Cupo de uso | **10.000 tokens por día** |
| Reinicio del cupo | Todos los días, hora de Bogotá |
| Pago | Mercado Pago |
| Ejemplo publicado en pesos | **COP 42.000** por esos USD 10 |

Ese ejemplo de COP 42.000 implica un dólar cerca de 4.200 pesos (`10 × 4.200 = 42.000`), distinto de los 4.000 del ejemplo de Plus. Otra vez: es el monto que el servidor mandó en el contrato de AI, no una tasa fija para siempre.

Si se acaban los tokens del día, no puedes seguir hablando hasta el día siguiente. Si no has pagado, el chat responde con un muro de pago y abre Mercado Pago.

La IA no tiene otro precio escondido por mensaje. El único cobro de Ciervo por usarla es ese acceso.

### 6.3 Cupos extra de Vaku

Cada pack suma 4 invitados y dura **2 meses**.

| Tu plan | Precio de cada pack |
|---|---|
| Gratis | **USD 2** |
| Plus, Gold o Platinum | **USD 1** |

Con la regla de enseñanza de 4.000 pesos por dólar:

- Un pack en plan gratis: **COP 8.000**.
- Un pack si ya eres Plus, Gold o Platinum: **COP 4.000**.

Se descuenta del saldo de la wallet (puedes indicar la tarjeta). No se vuelve a cobrar el mismo pack hasta que pasen los 2 meses. Si subes de plan de membresía mientras el pack sigue vivo, un aviso te explica que el cobro del pack es bimestral, que no pierdes los días ya pagados y que no te lo vuelven a cobrar hasta que venza. Puedes seguir con el upgrade o quedarte en el plan actual.

Ejemplo completo. Eres plan gratis (4 personas en el grupo). Quieres una cena de 8. Compras 1 pack: pagas USD 2 y el grupo pasa a 8 personas durante 2 meses. Si además activas Plus (USD 4,99 por el ciclo del plan), Plus ya trae 8 personas; el pack que ya pagaste sigue hasta su fecha y no se recobra.

### 6.4 QR de prueba para comercios

**COP 0.** Es una solicitud. La visita, si aprueban, se coordina en 72 horas. El alta formal del negocio es otro trámite y otro precio (plan Business u otro del panel), no este formulario.

---

## 7. Comisión del 1% (el “estilo Nequi”)

En varios pagos hechos **con saldo Ciervo**, el servidor suma **1%** y solo lo muestra en la pantalla de confirmación.

Ejemplo publicado, transferencia de COP 100.000:

| Línea | Monto |
|---|---|
| Subtotal (lo que escribiste) | COP 100.000 |
| Comisión 1% | COP 1.000 |
| Impuesto | COP 0 |
| Descuento | COP 0 |
| Cashback en este ejemplo | COP 0 |
| **Total que sale de tu saldo** | **COP 101.000** |
| Saldo que tenías en el ejemplo | COP 150.000 |
| ¿Alcanza? | Sí |
| Saldo después | COP 49.000 |

Otro ejemplo, para un almuerzo pagado con NFC y saldo. Escribes COP 45.000. En el resumen verías comisión COP 450 y total **COP 45.450**. Mientras escribes `45000`, esa comisión todavía no está en pantalla.

**Lleva comisión 1%** cuando el pago sale del saldo y el tipo es:

- Transferencia entre personas.
- NFC universal pagado con wallet.
- Pago con QR pagado con wallet.
- Pago Kids pagado con saldo.
- Autorización de un comercio.

**No lleva esta comisión dentro de la cotización de Ciervo** si el dinero sale directo por Mercado Pago, Visa o Mastercard. Ahí el cobro es externo: Mercado Pago acredita o debita la tarjeta, y la wallet de Ciervo no es la que paga el total con fee.

El cashback del plan (1% Plus, 2% Platinum) es otra línea. Puede aparecer en el mismo resumen como dinero que vuelve. No se resta solo del total a menos que el servidor lo mande así en `discount` o en el total.

---

## 8. Precios que pone cada comercio (con ejemplos para entender la pantalla)

Estos montos **no están fijos en la app**. Son ejemplos para leer lo que verías si el negocio cargó esos precios.

### 8.1 Comprar en el local o para llevar

Ficha del restaurante, botón **Comprar**.

| Plato | Precio que puso el local |
|---|---|
| Hamburguesa | COP 28.000 |
| Gaseosa | COP 6.000 |
| **Subtotal** | **COP 34.000** |

Pagas con saldo, QR o el método que el local tenga. Si es saldo Ciervo y aplica la comisión del 1%, el resumen sumaría COP 340 y el total a debitar sería **COP 34.340**. El local sigue recibiendo el precio de su carta; la comisión es la línea de Ciervo en la confirmación.

### 8.2 Domicilio

| Concepto | Monto de ejemplo |
|---|---|
| Dos hamburguesas | COP 56.000 |
| Tarifa de domicilio (la calcula el servidor según distancia) | COP 8.000 |
| **Total que paga el cliente** | **COP 64.000** |
| Distancia de ejemplo | 4,2 km |
| Km incluidos de ejemplo | 3,0 km |
| Km extra | 1,2 km |

La comisión de Ciervo sobre el domicilio es el **1% de la tarifa de envío**, no el 1% de la comida. En este ejemplo: 1% de COP 8.000 = **COP 80**. El repartidor vería en su desglose una ganancia de **COP 7.920** antes de propina. Si el cliente deja propina de COP 2.000, esa propina se suma en la línea **Propina** del desglose del domiciliario. El cliente, en su checkout, ve la frase de subtotal + envío, no esa comisión de COP 80.

### 8.3 Reserva con anticipo

Reservas para 4 personas el sábado a las 20:00. El local exige un anticipo de COP 20.000 por persona.

| Concepto | Monto |
|---|---|
| Anticipo 4 × COP 20.000 | COP 80.000 |
| Dónde se paga | Mercado Pago, abierto desde la pantalla de prepago |

El resto de la cuenta, si el local cobra al final en el restaurante, no lo calcula esta pantalla. El anticipo es solo lo que el negocio marcó como pago previo. Un producto con precio en la ficha no es lo mismo que un anticipo: la app los trata distinto.

### 8.4 Entrada

| Evento | Precio del organizador | Medio |
|---|---|---|
| Cine, 2 butacas a COP 18.000 | COP 36.000 | Saldo Ciervo o Wallet |
| Concierto | el precio que publique el evento | Saldo, Wallet o Puntos |

Puedes filtrar el catálogo, por ejemplo “solo lo que cuesta entre COP 10.000 y COP 50.000”. Si regalas la entrada, no hay un segundo cobro: cambia el dueño y el QR.

### 8.5 Promo del marketplace

Promo “2x1 hamburguesa”, precio de lista COP 30.000, descuento 20%, cantidad 2, método CIERVO.

| Línea en el checkout | Ejemplo |
|---|---|
| Subtotal | COP 60.000 |
| Descuento 20% | COP 12.000 |
| Total a pagar | COP 48.000 |
| Cashback si eres Plus (1% de lo pagado) | COP 480 |
| Puntos | los que el servidor ponga en la promo |

El `-20%` también puede verse en la tarjeta de la promo antes de entrar al checkout.

### 8.6 Pindunk (que alguien pague por ti)

Pides COP 25.000 para un almuerzo. No se cobra nada al crear la solicitud. Tu amigo ve el monto, aprueba y entonces sale de su saldo (con la comisión del 1% en su resumen, si paga con wallet: COP 250, total COP 25.250). Si rechaza, no hay movimiento.

### 8.7 Recarga

Quieres meter COP 50.000 a la wallet. Mercado Pago cobra esos COP 50.000 (más lo que el propio Mercado Pago muestre en su pasarela, que es de ellos). Cuando el pago queda aprobado, tu saldo Ciervo sube COP 50.000. Esa pantalla de Mercado Pago no es una pantalla dibujada por Ciervo: se abre el checkout de ellos.

### 8.8 Límites que escribe un tutor (no son precios de Ciervo)

Un tutor podría dejar, para su hijo:

| Regla | Ejemplo que él escribe |
|---|---|
| Máximo por compra | COP 20.000 |
| Máximo al día | COP 50.000 |
| Máximo al mes | COP 200.000 |
| Horario | Lunes a viernes, 06:00 a 20:00 |
| Comercios | Solo el colegio y una panadería |
| Aprobación | Toda compra mayor a COP 15.000 espera al tutor |
| Geocerca | 500 metros alrededor de la casa |

Si el niño intenta pagar COP 22.000 en la panadería, la compra se frena por el tope por compra, aunque tenga saldo. Si intenta pagar en un local que no está en la lista, también se frena. Esos números cambian de familia en familia.

### 8.9 Datáfono del local

El cajero escribe COP 37.500, descripción “Mesa 4”, y el Point cobra. El ticket impreso es opcional. La comisión de esa operación la registra el servidor al confirmar; el cajero ve el monto que digitó y el estado del cobro.

---

## 9. De dónde sale el dinero en cada pago

| Lo que haces | De dónde sale la plata |
|---|---|
| Recargar tu wallet | Tu tarjeta o medio en Mercado Pago, y luego entra al saldo Ciervo |
| Pagar en un comercio con QR y método wallet | Tu saldo Ciervo |
| Pagar en un comercio con QR y método Mercado Pago | Mercado Pago directo, el saldo Ciervo no se mueve |
| Transferir a un amigo | Tu saldo, más la comisión 1% en el resumen |
| NFC con saldo | Tu saldo, total con comisión |
| NFC con Mercado Pago, Visa o Mastercard | Ese medio externo, no el saldo |
| Pago de un hijo con su saldo Kids | La wallet del hijo |
| Pago de un hijo cuando no hay saldo | No salta solo a la tarjeta. El tutor recarga o aprueba. Si el tutor dejó pago automático, puede usarse la tarjeta del tutor de forma explícita según esa regla |
| Membresía, Ciervo AI | Mercado Pago, en la moneda de tu país |
| Pack de cupos Vaku | Saldo de tu wallet |
| Entradas | Saldo Ciervo, wallet o puntos |
| Anticipo de reserva | Mercado Pago |
| Domicilio | El checkout del pedido (saldo / medio del flujo de compra) |
| Envío seguro | Se retiene en tu saldo hasta el PIN, la disputa o la liberación |

---

## 10. Países y cómo se escribe el dinero

| País | Código | Moneda en pantalla | Cobro de planes |
|---|---|---|---|
| Colombia | CO | COP | Mercado Pago |
| Chile | CL | CLP | Mercado Pago |
| México | MX | MXN | Mercado Pago |
| Perú | PE | PEN | Mercado Pago |
| Estados Unidos | US | USD | Stripe, todavía pendiente en el contrato de membresías |
| Argentina | AR | ARS | Según el país de la cuenta |

Ejemplos de la misma cifra en pantalla:

- `COP 19.960`
- `CLP 4.990` (si el servidor convirtió el plan a pesos chilenos; el número real lo pone la tasa del día)
- `USD 5` como referencia redondeada de un plan de USD 4,99

Un grupo Vaku y una reserva compartida exigen el **mismo país**. Si invitas a alguien de otro país, el servidor rechaza la invitación.

---

## 11. Mapa rápido: “quiero hacer esto, ¿dónde está?”

| Quiero… | Dónde se ve |
|---|---|
| Encontrar un restaurante | Inicio, buscador o categorías |
| Pedir a la casa | Ficha del lugar → Pedir domicilio |
| Reservar mesa | Ficha → Reservar, o la pestaña Reservas |
| Comprar cine o concierto | Tickets y eventos |
| Ver mis entradas | Mis entradas |
| Pagar acercando el teléfono | Tap Pay, o NFC de pago en Perfil |
| Mostrar mi código en caja | Pestaña QR |
| Mandar plata a un amigo | Wallet → transferir, o Crear envío |
| Que un amigo pague mi cuenta | Pindunk |
| Cobrar con un PIN | Paga por PIN |
| Armar una salida en grupo | Vaku |
| Hablar con alguien | Chat, o Amigos |
| Controlar a mi hijo | Perfil → Kids, luego Reglas |
| Ver en qué se me fue el dinero | Estado de cuenta |
| Subir de plan | Mi Membresía |
| Preguntarle a un asistente qué plan armar | Ciervo AI |
| Ser repartidor | Perfil → Trabajar como domiciliario |
| Pedir el QR gratis de mi negocio | QR de prueba |

---

## 12. Qué conviene recordar

- La app es un mapa de la ciudad, una billetera, un chat y un control parental, en el mismo programa.
- Un adulto ve Inicio, Chat, QR, Reservas y Perfil. Un menor ve Wallet, Comercios, Inicio, Chat y Perfil, con menos poderes de dinero.
- El almuerzo, la entrada y el domicilio los pone cada negocio. Ciervo los muestra y, si pagas con saldo, puede sumar 1% en la confirmación.
- Lo que Ciervo cobra por su cuenta, en dólares oficiales, es: membresía desde USD 0 hasta USD 24,99 en el celular (Plus 4,99, Gold 9,99, Platinum 19,99, Family 24,99), el asistente a USD 10 cada 30 días, y los cupos de Vaku a USD 2 o USD 1 según tu plan.
- El ejemplo publicado de Plus en Colombia es **COP 19.960**. El de Ciervo AI es **USD 10** y, en un ejemplo del contrato, **COP 42.000**. El de una transferencia de COP 100.000 con saldo es **COP 101.000** contando el 1%.
- Esos pesos cambian con la tasa del día. La pantalla muestra el monto que calcule el servidor, no una tabla guardada en el teléfono.
