import 'package:dio/dio.dart';

import '../contacts/contacts_matcher.dart';
import '../utils/display_labels.dart';
import 'app_exception.dart';
import 'error_mapper.dart';

abstract final class UserErrorMessage {
  static bool isPlanLimitError(Object error) {
    if (error is! AppException) return false;
    final code = error.code?.toUpperCase();
    final message = error.message.toUpperCase();
    return code == 'PLAN_LIMIT_REACHED' ||
        message.contains('PLAN_LIMIT_REACHED');
  }

  /// Mercado Pago no permite pagos entre países (vendedor de otro país que el
  /// comprador). En ese caso conviene ofrecer pagar con saldo Ciervo (wallet).
  static bool isCrossBorderError(Object error) {
    if (error is! AppException) return false;
    final code = error.code?.toUpperCase();
    final message = error.message.toUpperCase();
    return code == 'CROSS_BORDER_NOT_SUPPORTED' ||
        message.contains('CROSS_BORDER_NOT_SUPPORTED');
  }

  static String from(Object error) {
    if (error is AppContactsPermissionException) {
      return error.toString();
    }
    if (error is DioException) {
      return from(ErrorMapper.fromDio(error));
    }
    if (error is! AppException) {
      final raw = error.toString();
      if (raw.contains('Provider') && raw.contains('not found')) {
        return 'No pudimos completar la acción. Cierra y vuelve a abrir la pantalla.';
      }
      if (raw.contains('Null check operator')) {
        return 'Ocurrió un error inesperado. Intenta nuevamente.';
      }
      return 'Ocurrió un error inesperado.';
    }

    final statusCode = error.statusCode;
    final code = error.code?.toUpperCase();
    final message = error.message.toLowerCase();
    final sanitized = DisplayLabels.sanitizeBackendMessage(error.message);

    if (isPlanLimitError(error)) {
      return 'Tu plan actual no incluye esta función. Mejora tu membresía.';
    }
    if (code == 'SECURITY_BLOCK') {
      return sanitized.isNotEmpty
          ? sanitized
          : 'No se pudo enviar este mensaje. Fue retenido para revisión de seguridad.';
    }
    if (code == 'ACCOUNT_RESTRICTED') {
      return sanitized.isNotEmpty
          ? sanitized
          : 'Tu cuenta tiene el chat restringido.';
    }
    if (message.contains('saving the entity changes') ||
        message.contains('inner exception')) {
      return 'No pudimos guardar los datos del menor. Revisa documento, fecha de nacimiento (10 a 25 años) y vuelve a intentar.';
    }
    if (message.contains('no esta activo') ||
        message.contains('no está activo') ||
        message.contains('no es apto para menores')) {
      return 'Ese comercio no está activo, aprobado o no es apto para menores.';
    }
    if (message.contains('usuario destino no encontrado')) {
      return 'No encontramos a ese destinatario. Revisa el Ciervo ID.';
    }
    if (message.contains('no puedes pagarte a ti mismo')) {
      return 'Elige a otra persona, no a tu propia cuenta.';
    }
    if (message.contains('moneda de la wallet')) {
      return 'La moneda de tu wallet no coincide con la del cobro.';
    }
    if (message.contains('saldo disponible insuficiente')) {
      return 'Saldo insuficiente. Recarga tu wallet para pagar.';
    }
    if (message.contains('no hay tarjeta wallet')) {
      return 'No tienes una wallet activa. Créala o recárgala para pagar.';
    }
    if (message.contains('campo q')) {
      return 'Escribe el CIERVO ID o @usuario del destinatario.';
    }
    if (message.contains('el campo') && message.contains('obligatorio')) {
      return 'Falta un dato obligatorio. Completa los campos e intenta de nuevo.';
    }

    final codeMessage = switch (code) {
      'FILE_REQUIRED' => 'Adjunta un archivo para enviar este mensaje.',
      'FILE_TOO_LARGE' => 'El archivo supera el tamaño permitido.',
      'VIDEO_TOO_LARGE' => 'El video supera los 25 MB.',
      'AUDIO_TOO_LARGE' => 'El audio supera los 10 MB.',
      'INVALID_FILE_TYPE' => 'Ese tipo de archivo no está permitido.',
      'INVALID_VIDEO_TYPE' => 'Usa un video MP4, MOV o WEBM.',
      'INVALID_AUDIO_TYPE' => 'Usa un audio M4A, AAC, MP3, OGG o WAV.',
      'USER_NOT_PARTICIPANT' => 'No tienes acceso a esta conversación.',
      'CROSS_BORDER_NOT_SUPPORTED' =>
        error.message.isNotEmpty
            ? error.message
            : 'Este vendedor es de otro país y Mercado Pago no permite pagos entre países. Puedes pagar con tu saldo Ciervo.',
      'INSUFFICIENT_BALANCE' =>
        'Saldo insuficiente. Recarga tu wallet con Mercado Pago o transferencia.',
      'NO_WALLET' =>
        'No tienes una wallet activa. Créala o recárgala para pagar.',
      'CURRENCY_MISMATCH' =>
        'La moneda de tu wallet no coincide con la del cobro.',
      'PHYSICAL_NFC_ALREADY_REGISTERED' =>
        'Este UID ya está en uso. Usa otra tarjeta o revoca la anterior.',
      'PHONE_TAKEN' =>
        'Ese número ya está en otra cuenta. Usa otro o inicia sesión con ese teléfono.',
      'PHONE_CHANGE_REQUIRES_FIREBASE' =>
        'Para cambiar un teléfono verificado debes confirmarlo con SMS.',
      'PHONE_FIREBASE_MISMATCH' =>
        'El SMS no coincide con el número que escribiste.',
      'PAYMENT_ERROR' =>
        'No pudimos procesar el pago. Conservamos tu operación para que puedas reintentarlo.',
      'LOOKUP_REQUIRED' =>
        'Escribe el CIERVO ID o @usuario del destinatario.',
      'CHAT_READ_ONLY' || 'CONVERSATION_READONLY' =>
        'Esta conversación es de solo lectura. Puedes consultar el historial.',
      'COUNTRY_REQUIRED' =>
        'Completa tu país en el perfil para usar contactos Ciervo.',
      'assumed_default_country' =>
        'Completa el país en tu perfil y vuelve a iniciar sesión. '
        'Sin país, Mercado Pago asume Colombia y el pago en Chile no funciona.',
      'wallet_recharge_country_unsupported' =>
        'Completa el país en tu perfil y vuelve a iniciar sesión. '
        'Sin país, Mercado Pago asume Colombia y el pago en Chile no funciona.',
      'COUNTRY_MISMATCH' =>
        'Solo puedes invitar o enviar a usuarios del mismo país.',
      'USER_NOT_FOUND' => 'No encontramos ese contacto en Ciervo.',
      'RECIPIENT_SELF' => 'Elige a otra persona, no a tu propia cuenta.',
      'RECIPIENT_ADDRESS_MISSING' =>
        'Ese contacto no tiene dirección guardada. Indica el punto de entrega.',
      'AI_PAYWALL' =>
        'Activa Ciervo AI con Mercado Pago para usar el chat.',
      'KIDS_NOT_ALLOWED' =>
        'Esta acción no está permitida para cuentas de menores.',
      'CHILD_SAVE_FAILED' =>
        'No pudimos guardar los datos del menor. Revisa documento y fecha de nacimiento (10 a 25 años).',
      'CHILD_NOT_FOUND' => 'No encontramos el perfil del menor.',
      'SHIELD_REJECTED' =>
        'CIERVO Shield no autoriza esta solicitud en este comercio.',
      'LOCK_SECURITY' =>
        'CIERVO Shield bloqueó la cuenta. El tutor principal debe desbloquearla.',
      'AUTHORIZATION_EXPIRED' => 'La autorización expiró. Solicita una nueva.',
      'AUTHORIZATION_USED' => 'Esa autorización ya se usó.',
      'INVALID_PIN' => 'PIN incorrecto.',
      'INVALID_TOKEN' => 'El token no es válido o ya no está activo.',
      'NOT_FOUND' => 'No encontramos esa solicitud de pago.',
      'EXPIRED' => 'Esta solicitud de pago ya expiró.',
      'REQUIRES_AUTHORIZATION' =>
        'Este cobro necesita autorización del tutor o de quien debe aprobarlo.',
      'INSUFFICIENT_FUNDS' =>
        'Saldo insuficiente. Solicita recarga o un pago a tu tutor. No se usa tarjeta de respaldo.',
      'TRANSFERS_NOT_ALLOWED' =>
        'Kids/Pass no puede transferir saldo. Solicita recarga o un pago a tu tutor.',
      'FRIENDSHIP_REQUIRED' =>
        'Primero agrega a esta persona como amigo. El chat 1:1 es solo entre amigos.',
      'FRIENDSHIP_PENDING' =>
        'La solicitud de amistad todavía no fue aceptada.',
      'KIDS_FRIEND_SCOPE' =>
        'Kids solo puede agregar a otros kids o a sus tutores.',
      'STRANGER_SEARCH_REQUIRED' =>
        'Activa la búsqueda de desconocidos en privacidad de amigos.',
      'INTERNATIONAL_SEARCH_REQUIRED' =>
        'Activa la búsqueda internacional para encontrar perfiles de otro país.',
      'TUTOR_REQUIRED' =>
        'Un tutor debe aprobar esta amistad entre menores.',
      'FRIEND_COOLDOWN' =>
        'No aceptó tu solicitud. Puedes volver a pedir amistad en 7 días. Hasta entonces no podrán hablar.',
      'BLOCKED' => 'No puedes contactar a este usuario.',
      'ADVANCE' =>
        'Esta experiencia pide más anticipación. Elige otra fecha.',
      'GUEST_LIMIT' => 'Ya alcanzaste el máximo de invitados de esta reserva.',
      'TICKET_NOT_GIFTABLE' => 'Esta entrada no se puede regalar ahora.',
      'GIFT_EXPIRED' => 'El regalo de la entrada venció.',
      'FORBIDDEN_SECONDARY_ADMIN' =>
        'Solo el tutor principal puede desbloquear. Un administrador secundario no puede hacerlo.',
      'FORBIDDEN' => 'No tienes permiso para esta acción.',
      'POINT_ORDER_QUEUED' =>
        'El Point ya tiene un cobro en cola. Esperá o cancelalo en el aparato.',
      'POINT_TERMINAL_OWNER' =>
        'El token de Mercado Pago no es dueño de este Point. Vinculá la cuenta del comercio.',
      'POINT_IDEMPOTENCY' =>
        'Esa clave de cobro ya se usó. Generá un nuevo cobro.',
      'POINT_TERMINAL_ID' =>
        'Elige un terminal de la lista (id TIPO__SERIAL). No lo escribas a mano.',
      'POINT_AMOUNT' => 'El monto debe ser un entero positivo, sin decimales.',
      'POINT_CURRENCY' => 'La moneda no coincide con el país del comercio.',
      'POINT_COUNTRY' =>
        'No pudimos resolver el país Mercado Pago de este comercio.',
      'POINT_AT_TERMINAL' =>
        'La orden ya está en el datáfono. Cancelala en el aparato.',
      'POINT_ALREADY_PAID' => 'Ese cobro ya se acreditó.',
      'POINT_CANNOT_CANCEL' => 'Mercado Pago no permite cancelar esta orden.',
      'POINT_NOT_FOUND' => 'No encontramos esa orden del datáfono.',
      'POINT_API' =>
        'Mercado Pago no aceptó el cobro en el Point. Reintentá o revisá el terminal.',
      'CAPACITY_EXCEEDED' =>
        'El plan ya no tiene cupos. Mejora tu membresía para invitar a más amigos.',
      'CONCURRENCY' =>
        'La oferta cambió mientras respondías. Actualiza e intenta de nuevo.',
      'TERMS_NOT_ACCEPTED' =>
        'Debes aceptar los términos de la promoción para continuar.',
      'ALREADY_PREMIUM' => 'Ya tienes un plan premium activo.',
      'PROMOTION_SLOTS_EXHAUSTED' =>
        'La promoción ya no tiene cupos disponibles.',
      'IDEMPOTENCY_CONFLICT' =>
        'No pudimos activar la promoción. Intenta nuevamente.',
      'FRONT_DOCUMENT_MEDIA_REQUIRED' =>
        'La foto del frente del documento es obligatoria.',
      _ => null,
    };
    if (codeMessage != null) return codeMessage;

    // Recuperación de contraseña OTP (mensajes del backend Ciervo).
    final recoveryMessage = _passwordRecoveryMessage(message);
    if (recoveryMessage != null) return recoveryMessage;

    final upperMsg = error.message.toUpperCase();
    if (upperMsg.contains('FRONT_DOCUMENT_MEDIA_REQUIRED')) {
      return 'La foto del frente del documento es obligatoria.';
    }
    if (upperMsg.contains('FILE_TOO_LARGE')) {
      return 'La imagen supera el tamaño permitido.';
    }
    if (upperMsg.contains('INVALID_FILE_TYPE')) {
      return 'Formato de imagen no permitido.';
    }
    if (upperMsg.contains('COUNTRY_REQUIRED')) {
      return 'Completa tu país en el perfil para usar contactos Ciervo.';
    }
    if (upperMsg.contains('COUNTRY_MISMATCH')) {
      return 'Solo puedes invitar o enviar a usuarios del mismo país.';
    }
    if (upperMsg.contains('RECIPIENT_SELF')) {
      return 'Elige a otra persona, no a tu propia cuenta.';
    }
    if (upperMsg.contains('RECIPIENT_ADDRESS_MISSING')) {
      return 'Ese contacto no tiene dirección guardada. Indica el punto de entrega.';
    }
    if (upperMsg.contains('AI_PAYWALL')) {
      return 'Activa Ciervo AI con Mercado Pago para usar el chat.';
    }
    if (upperMsg.contains('KIDS_NOT_ALLOWED')) {
      return 'Esta acción no está permitida para cuentas de menores.';
    }
    if (upperMsg.contains('GUEST_LIMIT')) {
      return 'Ya alcanzaste el máximo de invitados de esta reserva.';
    }
    if (upperMsg.contains('TICKET_NOT_GIFTABLE')) {
      return 'Esta entrada no se puede regalar ahora.';
    }
    if (upperMsg.contains('GIFT_EXPIRED')) {
      return 'El regalo de la entrada venció.';
    }
    if (upperMsg.contains('CAPACITY_EXCEEDED')) {
      return 'El plan ya no tiene cupos. Mejora tu membresía para invitar a más amigos.';
    }

    if (statusCode == 401) {
      return 'Credenciales inválidas o sesión expirada.';
    }
    if (statusCode == 429) {
      return 'Demasiados intentos. Espera unos segundos e intenta de nuevo.';
    }
    if (statusCode == 403 &&
        (message.contains('limite') ||
            message.contains('límite') ||
            message.contains('plan_limit'))) {
      return 'Tu plan actual no incluye esta función. Mejora tu membresía.';
    }
    if (statusCode == 403 || code?.contains('blocked') == true) {
      if (error.message.isNotEmpty &&
          !error.message.toLowerCase().contains('permiso')) {
        return error.message;
      }
      return 'No tienes permiso o no estas relacionado con este recurso.';
    }
    if (statusCode == 404) {
      return sanitized.isNotEmpty
          ? sanitized
          : 'No encontramos el recurso solicitado.';
    }
    if (statusCode == 409) {
      if (code == 'PHYSICAL_NFC_ALREADY_REGISTERED' ||
          upperMsg.contains('PHYSICAL_NFC_ALREADY_REGISTERED') ||
          (upperMsg.contains('UID') && upperMsg.contains('ALREADY'))) {
        return 'Este UID ya está en uso. Usa otra tarjeta o revoca la anterior.';
      }
      return sanitized.isNotEmpty
          ? sanitized
          : 'La operación cambió o ya fue procesada. Actualiza la información.';
    }
    if (statusCode == 410) {
      return sanitized.isNotEmpty
          ? sanitized
          : 'Esta operación o credencial ya expiró.';
    }
    if (statusCode == 422) {
      return sanitized.isNotEmpty
          ? sanitized
          : 'El pago no pudo completarse. Revisa el método e intenta nuevamente.';
    }
    if (statusCode == 400) {
      if (message.contains('subscribe-intents')) {
        return 'Este plan requiere pago con Mercado Pago.';
      }
      if (message.contains('cotizacion') || message.contains('cotización')) {
        return 'Este plan requiere cotizacion comercial.';
      }
      if (message.contains('insufficient') ||
          message.contains('saldo insuficiente')) {
        return 'Saldo insuficiente. Recarga tu wallet con Mercado Pago o transferencia.';
      }
      if (message.contains('amount') && message.contains('membership')) {
        return 'No envies monto para membresias. El backend calcula el cobro.';
      }
      if (message.contains('plan no encontrado') ||
          message.contains('plan not found')) {
        return 'Plan no encontrado.';
      }
      return sanitized;
    }
    if (message.contains('network') || message.contains('conexion')) {
      return 'No pudimos conectar con el servidor. Revisa tu conexión.';
    }
    if (message.contains('could not be converted') ||
        message.contains('system.text.json') ||
        message.contains('json path') ||
        message.contains('validation errors') ||
        message.contains('field is required')) {
      return sanitized;
    }

    return sanitized;
  }

  /// Mensajes del flujo de recuperación de contraseña OTP.
  /// Devuelve texto amigable o null si no aplica.
  static String? _passwordRecoveryMessage(String lowerMessage) {
    final message = lowerMessage;
    if (message.contains('proveedor de correo') ||
        message.contains('correo no configurado') ||
        message.contains('email provider') ||
        message.contains('mail provider')) {
      return 'El servidor aún no tiene configurado el envío de correos. '
          'Intenta más tarde o contacta soporte.';
    }
    if (message.contains('debes esperar antes de solicitar')) {
      return 'Espera unos segundos antes de pedir otro código.';
    }
    if (message.contains('codigo no encontrado') ||
        message.contains('código no encontrado')) {
      return 'No encontramos un código activo. Solicita uno nuevo.';
    }
    if (message.contains('codigo invalido') ||
        message.contains('código inválido')) {
      return 'Código incorrecto. Revisa e inténtalo de nuevo.';
    }
    if (message.contains('codigo expirado') ||
        message.contains('código expirado')) {
      return 'El código expiró. Solicita uno nuevo.';
    }
    if (message.contains('codigo bloqueado') ||
        message.contains('código bloqueado')) {
      return 'Demasiados intentos. Espera unos minutos o solicita un código nuevo.';
    }
    if (message.contains('usuario no encontrado')) {
      return 'No encontramos esa cuenta. Vuelve a solicitar el código.';
    }
    return null;
  }
}
