# Configuración de Trans Conecta

## Actualización visual de Android

- Mantener `com.company.ciervoclub`, la configuración de firma, Firebase y la
  API existentes para actualizar la ficha de Ciervo Club.
- Consultar el mayor `versionCode` en el explorador de app bundles de Play
  Console y ajustar `pubspec.yaml` a un número superior.
- Generar el AAB con `flutter build appbundle --release` y cargarlo en el canal
  de pruebas internas de la ficha existente. Verificar la actualización
  sobre una instalación anterior y comprobar el nombre, el ícono y el acceso.

## Panel Angular

- Mantener la API y Firebase de Ciervo en los archivos de ambiente del panel.
- Ajustar los destinos de Firebase Hosting o Netlify y configurar las URLs
  permitidas por la API antes de desplegar.

## Trans Conecta Pay

Las llaves y la validación de eventos de Tupana pertenecen al backend. El
[producto Recaudación de Tupana](https://developers.tupana.ai/) documenta
cobros con enlace. La habilitación de saldo, transferencias, devoluciones y
liquidaciones depende del alcance contratado y de la confirmación del proveedor.

El QR de Ciervo genera un token distinto por solicitud en `/api/qr/generate`.
Para publicar el flujo nuevo, la API necesita una identidad QR estable por
emisor, operaciones configurables, cotización y autorización separadas,
idempotencia, consulta de estado y comprobantes. El QR de admisión a eventos
debe conservar su contrato independiente.
