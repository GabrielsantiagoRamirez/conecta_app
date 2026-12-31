# Tupana para cuentas bancarias de Chile

El panel administrativo ofrece **Finanzas y auditoría → Cuentas bancarias
Chile**. El acceso requiere SuperAdmin. El servidor consulta exclusivamente
la empresa de Tupana configurada en ese entorno y devuelve el banco, el
tipo, la moneda y el número enmascarado de cada cuenta.

## Variables del backend de Ciervo

| Variable | Valor |
| --- | --- |
| `Tupana__ApiKey` | Llave del entorno Tupana elegido. Configurar como secreto en Cloud Run. |
| `Tupana__CompanyId` | Identificador de la empresa chilena en Tupana, con prefijo `ment_`. |
| `Tupana__CompanyTaxId` | RUT de esa empresa, usado por el formulario alojado de Tupana Connect. |

Para rotar la llave en Cloud Run, agrega una versión nueva al secreto que
alimenta `Tupana__ApiKey` y despliega una revisión que use esa versión.
Verifica el listado antes de revocar la llave anterior. Ningún valor de
autenticación se configura en Angular ni en Flutter.

Para agregar un banco, abre **Vincular banco**, continúa en Tupana Connect
y vuelve al panel para actualizar el listado. El listado refleja las cuentas
que devuelve Tupana para la empresa configurada.

La lectura bancaria no habilita cobros, transferencias ni almacenamiento
de tarjetas como medios de pago. Tampoco habilita el acceso de clientes
móviles a cuentas del comercio.
