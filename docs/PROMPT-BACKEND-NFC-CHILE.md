# Prompt para el backend de pagos NFC en Chile

Implementa en la API .NET compartida de Ciervo el soporte de billetera NFC de Trans Conecta para Chile. Usa Firestore para los datos nuevos. Conserva la tarjeta interna de Ciervo y los contratos de los clientes existentes.

## Estado del cliente Flutter

Flutter tiene una sección en Perfil llamada **Tarjetas bancarias para NFC**. Solo aparece en Android e iOS si compilas con `--dart-define=TRANS_CONECTA_NFC_CARDS_ENABLED=true`. La pantalla usa el cliente autenticado existente de Ciervo, presenta la terminación enmascarada, distingue elegibilidad y permite seleccionar una tarjeta elegible durante la sesión de pantalla. Todavía no aprovisiona, guarda la selección como predeterminada ni inicia pagos. La bandera está apagada por defecto.

Implementa el contrato que Flutter ya consume:

```
GET /api/trans-conecta/nfc/cards?platform=android
GET /api/trans-conecta/nfc/cards?platform=iOS

{
  "status": true,
  "value": {
    "items": [
      {
        "id": "card_opaque_id",
        "issuer": "Banco emisor",
        "network": "Visa",
        "lastFour": "1234",
        "eligibility": "eligible"
      }
    ]
  }
}
```

Flutter envía el nombre de plataforma de Dart, que para iPhone es `iOS`. Acepta el valor sin distinguir mayúsculas. Usa `eligible`, `ineligible` y `unknown`. Devuelve un arreglo vacío si el titular no tiene tarjetas registradas. Evita marcar la tarjeta elegible sin confirmación del proveedor.

## Integración con el emisor y Firestore

1. Antes de habilitar pagos, consigue confirmación del banco emisor y del proveedor de tokenización de que ofrecen aprovisionamiento de tarjetas bancarias existentes en una billetera de terceros y aceptación en POS Transbank en Chile. Pide documentación, credenciales de prueba, bancos y redes admitidos, requisitos de Android y autorización de Apple. Un ID de cuenta de Tupana y un token de Oneclick no sirven para aprovisionar NFC.
2. Revisa AGENTS.md, los cambios locales y los repositorios Firestore del backend. Reutiliza autenticación, autorización e inyección de dependencias. Aplica el alcance Chile en el servidor según la configuración y la elegibilidad del emisor. Devuelve solo tarjetas del usuario autenticado y valida pertenencia en cada solicitud. La app no entrega el país, el titular ni el comercio como prueba de autorización.
3. Integra el alta mediante el flujo oficial del emisor. Guarda en Firestore, bajo el titular y el dispositivo correspondientes, el ID opaco, referencia permitida por el proveedor, emisor, red, terminación, elegibilidad y estados de aprovisionamiento. No almacenes PAN, CVV, credenciales bancarias ni claves criptográficas en Firestore, Flutter, la consola administrativa o los logs. Configura secretos en Secret Manager.
4. Define y documenta con el proveedor los contratos de alta, creación de sesión de aprovisionamiento, consulta de estado y baja. Haz que la sesión sea breve, vinculada a la tarjeta, al usuario y al dispositivo, y que las confirmaciones sean verificables e idempotentes. Usa Firestore para persistir estados y referencias. Mantén las llamadas de red fuera de transacciones de Firestore. El backend no emula una tarjeta ni forma el intercambio con el POS. Coordina la integración nativa de Flutter con el SDK y los requisitos de cada plataforma.
5. Conserva Tupana Connect como lectura y conciliación bancaria. La app no debe deducir que una cuenta bancaria es una tarjeta. Si el proveedor todavía no está definido, completa el endpoint autenticado con los estados que puedas verificar y mantén deshabilitado el flujo de pago. No crees credenciales simuladas con apariencia de producción.

## Criterios de aceptación

- Prueba Firestore en emulador con dos usuarios, varias tarjetas, acceso cruzado denegado y casos sin tarjetas. Valida ambientes, reintentos, duplicados y revocación.
- Con una tarjeta de prueba real del emisor, aprovisiona el dispositivo y demuestra que elegir la tarjeta A en la app hace que el POS cobre a la tarjeta A. Repite con la B. Verifica estado por referencia del proveedor, sin mostrar datos sensibles.
- Documenta las rutas finales, los estados, variables, dependencias nativas y pasos de prueba. Indica si Android e iOS están verificados por separado antes de habilitar la bandera.
