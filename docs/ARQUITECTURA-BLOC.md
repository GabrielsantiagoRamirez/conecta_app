# Arquitectura de estado — avance de la migración a BLoC

Fecha: 14 de octubre de 2026.

## Qué quedó unificado

Los 18 gestores que eran Cubit ahora son BLoC con eventos. No queda ninguna clase `extends Cubit` en el proyecto.

El flujo de esos módulos es:

```text
Pantalla → evento → BLoC → contrato de repositorio → implementación → API
```

La inyección sigue siendo `get_it`, registrada en `lib/core/di/service_locator.dart`. Los BLoC de sesión global (`ExperienceModeBloc`, `MembershipBloc`, `NotificationBadgesBloc`) se crean en el arranque. El resto se crea con `BlocProvider` al abrir la pantalla.

Paquetes añadidos, sin subir el resto de dependencias: `bloc`, `bloc_concurrency`, `equatable`, `bloc_test`.

Los envíos de formularios y pagos usan `droppable()` para no dispararse dos veces. Las búsquedas usan `restartable()`.

## BLoC que reemplazaron a los Cubit

| Antes | Ahora |
|---|---|
| AuthCubit | AuthBloc |
| FirebaseAuthCubit | FirebaseAuthBloc |
| ExperienceModeCubit | ExperienceModeBloc |
| HomeDiscoveryCubit | HomeDiscoveryBloc |
| GlobalSearchCubit | GlobalSearchBloc |
| MarketplaceCubit | MarketplaceBloc |
| WalletCubit | WalletBloc |
| ChatCubit | ChatBloc |
| ProfileCubit | ProfileBloc |
| KidsCubit | KidsBloc |
| MembershipCubit | MembershipBloc |
| FamilyPaymentMethodsCubit | FamilyPaymentMethodsBloc |
| NotificationsCubit | NotificationsBloc |
| NotificationBadgesCubit | NotificationBadgesBloc |
| ReceiptsCubit | ReceiptsBloc |
| FinancialHistoryCubit | FinancialHistoryBloc |
| MovieCubit | MovieBloc |
| MovieRealtimeCubit | MovieRealtimeBloc |

Los estados anteriores se conservaron. Cambió la forma de pedir el cambio: `add(Evento)` en lugar de llamar un método del Cubit.

## Segunda pasada

Delivery, tickets, reservas, Vaku, link de pago, PIN, envíos seguros, QR, NFC, datáfono, login Kids, bandeja de chat, bonos, KYC, staff, transporte y la prueba comercial también cargan y envían datos por BLoC. `flutter analyze` de `lib` y `test` no reporta errores.

`setState` queda en cosas visuales: ocultar un PIN, el cronómetro de una tarjeta Vaku, la cámara del mapa y las cantidades del checkout antes de cotizar.

Las pantallas cargan y envían datos por BLoC. `getIt` en la interfaz solo construye el BLoC. El repositorio se llama dentro del BLoC.

Eso incluye Kids del tutor, pagos familiares, billetera y NFC, favoritos, ficha del lugar, marketplace, KYC, membresía, notificaciones, chat, auth, Master Kids, el feed de novedades y compartir una película.

`KidsShieldController` sigue validando el escudo de pago del menor contra el repositorio. Es el control de ese pago, no una pantalla.
