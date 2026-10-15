// ignore_for_file: curly_braces_in_flow_control_structures

import 'package:flutter/material.dart';

/// Etiquetas amigables en español para valores técnicos del backend.
abstract final class DisplayLabels {
  static String kycStatus(String? status) {
    if (status == null || status.isEmpty) return 'No enviado';
    final key = status.toLowerCase().replaceAll('_', '').replaceAll(' ', '');
    return switch (key) {
      'notsubmitted' || 'sinenviar' => 'Sin enviar',
      'pending' || 'pendingapproval' || 'pendiente' => 'En revisión',
      'approved' || 'aprobado' => 'Aprobado',
      'rejected' || 'rechazado' => 'Rechazado',
      'underreview' || 'inreview' || 'enrevision' => 'En revisión',
      'submitted' || 'enviado' => 'Enviado',
      'noenviado' => 'No enviado',
      _ => _humanize(status),
    };
  }

  /// Etiqueta amigable para una categoría de negocio.
  ///
  /// Convierte slugs técnicos (`food_trucks`, `taxis_transporte_privado`) en
  /// texto legible. Usa nombres curados para casos comunes y humaniza el resto.
  static String categoryLabel(String? category) {
    final raw = (category ?? '').trim();
    if (raw.isEmpty) return 'Todos';
    final key = raw.toLowerCase().replaceAll(' ', '_');
    return switch (key) {
      'top' || 'todos' || 'all' => 'Todos',
      'bar' => 'Bar',
      'bares' => 'Bares',
      'pubs' => 'Pubs',
      'bowling' => 'Bowling',
      'casinos' => 'Casinos',
      'cines' => 'Cines',
      'discotecas' => 'Discotecas',
      'karaokes' => 'Karaokes',
      'moteles' => 'Moteles',
      'hoteles' => 'Hoteles',
      'restaurantes' => 'Restaurantes',
      'licorerias' => 'Licorerías',
      'farmacias' => 'Farmacias',
      'transporte' => 'Transporte',
      'cafeterias_nocturnas' => 'Cafeterías nocturnas',
      'eventos_conciertos' => 'Eventos y conciertos',
      'food_trucks' => 'Food trucks',
      'pool_billar' => 'Pool y billar',
      'taxis_transporte_privado' => 'Taxis y transporte privado',
      _ => _humanize(raw),
    };
  }

  static String settlementFieldLabel(String field, {String? countryCode}) {
    final key = field.toLowerCase().replaceAll('_', '');
    return switch (key) {
      'bankid' => 'Banco',
      'accounttype' => 'Tipo de cuenta',
      'accountnumber' => 'Número de cuenta',
      'holdername' => 'Titular',
      'documentnumber' =>
        countryCode?.toUpperCase() == 'CL'
            ? 'RUT del titular'
            : 'Documento del titular',
      'phonenumber' => 'Teléfono',
      'walletidentifier' => 'Identificador de billetera',
      _ => _humanize(field),
    };
  }

  static String settlementAccountType(String? type, {String? countryCode}) {
    if (type == null || type.isEmpty) return '';
    if (countryCode?.toUpperCase() == 'CL') {
      return switch (type) {
        'Checking' => 'Cuenta corriente',
        'Savings' => 'Cuenta de ahorro',
        'Vista' => 'Cuenta vista',
        'Rut' || 'RUT' => 'Cuenta RUT',
        _ => _humanize(type),
      };
    }
    return switch (type) {
      'Savings' => 'Ahorros',
      'Checking' => 'Corriente',
      _ => _humanize(type),
    };
  }

  static String settlementStatus(String? status) {
    if (status == null || status.isEmpty) return 'Sin registrar';
    final key = status.toLowerCase().replaceAll('_', '');
    return switch (key) {
      'notregistered' || 'sinregistrar' => 'Sin registrar',
      'pending' ||
      'pendingapproval' ||
      'pendingreview' => 'Pendiente de revisión',
      'approved' || 'verified' => 'Aprobada',
      'rejected' => 'Rechazada',
      _ => _humanize(status),
    };
  }

  static String planPeriod(String? period) {
    if (period == null || period.isEmpty) return '';
    return switch (period.toLowerCase()) {
      'monthly' => 'Mensual',
      'yearly' || 'annual' => 'Anual',
      'weekly' => 'Semanal',
      _ => _humanize(period),
    };
  }

  static String moduleStatusLabel(String? status) {
    if (status == null || status.isEmpty) return '';
    return switch (status.toLowerCase()) {
      'pilot' => 'Módulo piloto',
      'active' => 'Disponible',
      _ => '',
    };
  }

  static String sanitizeDiscountDescription(String? description) {
    if (description == null || description.isEmpty) {
      return 'Beneficio de transporte disponible.';
    }
    final lower = description.toLowerCase();
    if (lower.contains('mock')) {
      return 'Beneficio de transporte disponible.';
    }
    return description;
  }

  static String paymentRequestStatus(String? status) {
    if (status == null || status.trim().isEmpty) return 'Pendiente';
    final key = status.toLowerCase().replaceAll('_', '').replaceAll(' ', '');
    return switch (key) {
      '1' ||
      'pending' ||
      'pendiente' ||
      'open' ||
      'requested' ||
      'awaitingapproval' => 'Pendiente',
      '2' || 'approved' || 'aprobada' || 'aprobado' || 'accepted' => 'Aprobada',
      '3' ||
      'rejected' ||
      'rechazada' ||
      'rechazado' ||
      'declined' => 'Rechazada',
      '4' || 'expired' || 'expirada' || 'vencida' => 'Expirada',
      '5' || 'cancelled' || 'canceled' || 'cancelada' => 'Cancelada',
      '6' ||
      'paid' ||
      'pagada' ||
      'pagado' ||
      'completed' ||
      'completada' => 'Pagada',
      _ => _looksTechnical(status) ? 'Pendiente' : _humanize(status),
    };
  }

  static String deliveryStatus(String status) {
    final key = status.toLowerCase().replaceAll('_', '');
    return switch (key) {
      'pending' || 'pendingapproval' => 'Pendiente de aprobación',
      'approved' => 'Aprobado',
      'rejected' => 'Rechazado',
      'suspended' => 'Suspendido',
      _ => _humanize(status),
    };
  }

  static String availability(bool isOnline) =>
      isOnline ? 'Disponible' : 'Desconectado';

  static String vehicleType(String? type) {
    if (type == null || type.isEmpty) return 'Sin registrar';
    return switch (type.toLowerCase()) {
      'bike' || 'bicycle' => 'Bicicleta',
      'motorcycle' || 'moto' => 'Moto',
      'car' => 'Carro',
      'walking' => 'Caminando',
      _ => _humanize(type),
    };
  }

  static String transportCardStatus(String status) {
    final key = status.toLowerCase();
    return switch (key) {
      'active' => 'Activa',
      'inactive' => 'Inactiva',
      'blocked' => 'Bloqueada',
      'expired' => 'Vencida',
      _ => _humanize(status),
    };
  }

  static String conversationType(String? type) {
    if (type == null || type.isEmpty) return 'Conversación';
    final key = type.toLowerCase().replaceAll('_', '');
    return switch (key) {
      'business' => 'Negocio',
      'family' => 'Familiar',
      'delivery' => 'Domicilio',
      'support' => 'Soporte',
      'open' => 'Abierta',
      _ => _humanize(type),
    };
  }

  static String bookingStatus(String status) {
    final key = status.toLowerCase().replaceAll('_', '');
    return switch (key) {
      'pending' || 'pendingapproval' => 'Pendiente de aprobación',
      'confirmed' || 'approved' => 'Confirmada',
      'cancelled' || 'canceled' => 'Cancelada',
      'completed' => 'Completada',
      'rejected' => 'Rechazada',
      _ => _humanize(status),
    };
  }

  static String membershipStatus(String? status) {
    if (status == null || status.isEmpty) return 'Activo';
    final key = status.toLowerCase().replaceAll('_', '');
    return switch (key) {
      'active' => 'Activo',
      'cancelled' || 'canceled' => 'Cancelado',
      'expired' => 'Vencido',
      'pending' => 'Pendiente',
      _ => _humanize(status),
    };
  }

  static String planName({required String code, String? name}) {
    final trimmed = name?.trim() ?? '';
    if (trimmed.isNotEmpty && !_looksTechnical(trimmed)) return trimmed;
    final key = code.toLowerCase().replaceAll('-', '_');
    return switch (key) {
      'free' => 'Plan Gratuito',
      'basic' || 'plan_basic' || 'plan_basic_active' => 'Plan Básico',
      'plus' || 'silver' => 'Plan Plus',
      'gold' || 'premium' => 'Plan Gold',
      'premium_monthly' => 'Plan Premium Mensual',
      'premium_yearly' => 'Plan Premium Anual',
      'family' || 'family_gold' => 'Plan Familiar Gold',
      'platinum' || 'black' => 'Plan Platinum',
      _ => _titleFromCode(code),
    };
  }

  static String planDescription(String code) {
    final key = code.toLowerCase().replaceAll('-', '_');
    return switch (key) {
      'free' => 'Acceso básico a Ciervo Club sin costo mensual.',
      'basic' ||
      'plan_basic' => 'Ideal para empezar con beneficios esenciales.',
      'plus' ||
      'silver' => 'Más cashback y acceso a promociones seleccionadas.',
      'gold' || 'premium' || 'premium_monthly' =>
        'Beneficios premium, mayor cashback y prioridad en reservas.',
      'family' || 'family_gold' =>
        'Pensado para familias con control parental y beneficios compartidos.',
      'platinum' || 'black' => 'Máximo nivel con beneficios exclusivos.',
      _ => 'Membresía Ciervo Club con ventajas según tu plan.',
    };
  }

  static String notificationPreference(String key) {
    final text = key.toLowerCase();
    if (text.contains('chat') && text.contains('message')) {
      return 'Mensajes de chat';
    }
    if (text.contains('push')) return 'Notificaciones push';
    if (text.contains('email')) return 'Correo electrónico';
    if (text.contains('sms')) return 'Mensajes de texto';
    if (text.contains('wallet')) return 'Movimientos de billetera';
    if (text.contains('payment')) return 'Pagos y cobros';
    if (text.contains('booking') || text.contains('reserv')) {
      return 'Reservas';
    }
    if (text.contains('delivery') || text.contains('order')) {
      return 'Pedidos y domicilios';
    }
    if (text.contains('promo') || text.contains('coupon')) return 'Promociones';
    if (text.contains('reward')) return 'Recompensas';
    if (text.contains('security') || text.contains('kyc')) return 'Seguridad';
    return _humanize(key);
  }

  static String inboxGroup(String group) => switch (group.toLowerCase()) {
    'pagos' || 'wallet' || 'payments' => 'Pagos',
    'chat' || 'messages' || 'mensajes' => 'Chat',
    'compras' || 'delivery' || 'reservas' || 'orders' => 'Compras',
    'seguridad' || 'security' => 'Seguridad',
    'all' || 'todas' => 'Todas',
    _ => notificationPreference(group),
  };

  static String notificationGroup(String group) => switch (group) {
    'Wallet' => 'Billetera',
    'Delivery' => 'Domicilios',
    _ => group,
  };

  static String documentType(String type) => switch (type.toUpperCase()) {
    'CC' => 'Cédula',
    'CE' => 'Cédula de extranjería',
    'PASSPORT' => 'Pasaporte',
    'RC' => 'Registro civil',
    'TI' => 'Tarjeta de identidad',
    'RUN' => 'RUN',
    'RUT' => 'RUT',
    _ => type,
  };

  static String guardianRelationship(dynamic value) {
    final key = int.tryParse('$value');
    return switch (key) {
      1 => 'Madre',
      2 => 'Padre',
      3 => 'Tutor legal',
      4 => 'Familiar',
      5 => 'Otro',
      _ => _humanize('$value'),
    };
  }

  static String membershipLimitLabel(String key) {
    final normalized = key.replaceAll(RegExp(r'[._]'), '').toLowerCase();
    return switch (normalized) {
      'privatechat' => 'Chat privado',
      'favoritesmax' => 'Comercios favoritos',
      'kidsprofilesmax' => 'Perfiles Kids',
      'pointsmultiplier' => 'Multiplicador de puntos',
      'cashbackmultiplier' => 'Multiplicador de cashback',
      'dailypinlimit' => 'Límite diario de PIN',
      'virtualcards' => 'Tarjetas virtuales',
      'physicalcard' => 'Tarjeta física',
      'nfc' => 'Pagos NFC',
      'secondaryusers' => 'Usuarios secundarios',
      'kidslimit' => 'Perfiles Kids',
      'cashbackpercent' => 'Porcentaje de cashback',
      'historydays' => 'Días de historial',
      'prioritysupport' => 'Soporte prioritario',
      'deliverypreferential' => 'Delivery preferencial',
      'doubleadmin' => 'Doble administrador',
      'parentalcontrol' => 'Control parental',
      'geofences' => 'Geo-cercas',
      'kidscards' => 'Tarjetas Kids',
      'premiumtravel' => 'Viajes premium',
      'concierge' => 'Concierge',
      'unlimitedcards' => 'Tarjetas ilimitadas',
      'familymemberslimit' => 'Miembros familiares',
      'sharedwallet' => 'Wallet compartida',
      'familybudget' => 'Presupuesto familiar',
      'approvals' => 'Aprobaciones de pagos',
      'vakuplimaxguests' ||
      'vakuplimaxtotal' ||
      'maxguests' ||
      'maxtotal' => 'Cupos del grupo',
      _ => _humanize(key),
    };
  }

  /// Valor para UI de límites. `vakupli.maxGuests` se muestra como maxTotal
  /// (incluye creador): invitados + 1.
  static String membershipLimitDisplay(String key, dynamic value) {
    final normalized = key.replaceAll(RegExp(r'[._]'), '').toLowerCase();
    if ((normalized == 'vakuplimaxguests' || normalized == 'maxguests') &&
        value is num) {
      return '${value.toInt() + 1}';
    }
    return membershipLimitValue(value);
  }

  static String membershipLimitValue(dynamic value) {
    if (value == null) return 'Sin límite';
    if (value is bool) return value ? 'Incluido' : 'No incluido';
    if (value is num)
      return value == value.roundToDouble()
          ? value.toInt().toString()
          : value.toString();
    final text = '$value'.toLowerCase();
    if (text == 'true') return 'Incluido';
    if (text == 'false') return 'No incluido';
    if (text == 'null' || text.isEmpty) return 'Sin límite';
    return '$value';
  }

  static String membershipFeatureLabel(String key) {
    final normalized = key.trim();
    if (normalized.contains('private_chat')) {
      return 'chat privado con cualquier usuario CIERVO';
    }
    if (normalized.contains('favorites.max')) {
      return 'más comercios favoritos';
    }
    if (normalized.contains('kids.profiles.max')) {
      return 'más perfiles Kids';
    }
    if (normalized.contains('points.multiplier')) {
      return 'más puntos por compra';
    }
    if (normalized.contains('cashback.multiplier')) {
      return 'más cashback';
    }
    return membershipLimitLabel(key).toLowerCase();
  }

  static String membershipLimitDescription(String key, dynamic value) {
    final normalized = key.replaceAll(RegExp(r'[._]'), '').toLowerCase();
    if (normalized == 'privatechat') {
      return value == true || value == 'true'
          ? 'Chat privado con cualquier usuario CIERVO'
          : 'Chat privado no incluido';
    }
    if (normalized == 'favoritesmax') {
      final max = membershipLimitValue(value);
      return max == 'Sin límite'
          ? 'Comercios favoritos ilimitados'
          : 'Hasta $max comercios favoritos';
    }
    if (normalized == 'kidsprofilesmax') {
      final max = membershipLimitValue(value);
      return max == 'Sin límite'
          ? 'Perfiles Kids ilimitados'
          : 'Hasta $max perfiles Kids';
    }
    if (normalized == 'pointsmultiplier') {
      final mult = double.tryParse('$value') ?? 1;
      if (mult <= 1) return 'Puntos estándar';
      if (mult == mult.roundToDouble()) {
        return mult == 2
            ? 'Ganas el doble de puntos'
            : 'Ganas ${mult.toInt()} veces más puntos';
      }
      return 'Multiplicador de puntos ${mult.toStringAsFixed(1)}x';
    }
    if (normalized == 'cashbackmultiplier') {
      final mult = double.tryParse('$value') ?? 1;
      if (mult <= 1) return 'Cashback estándar';
      final extra = ((mult - 1) * 100).round();
      return extra > 0 ? 'Cashback con $extra% extra' : 'Cashback mejorado';
    }
    return '${membershipLimitLabel(key)}: ${membershipLimitValue(value)}';
  }

  static String receiptStatus(String? status) {
    if (status == null || status.isEmpty) return 'Completado';
    final key = status.toLowerCase().replaceAll('_', '');
    return switch (key) {
      'completed' ||
      'complete' ||
      'approved' ||
      'paid' ||
      'succeeded' => 'Completado',
      'pending' => 'Pendiente',
      'failed' || 'rejected' => 'Rechazado',
      'cancelled' || 'canceled' => 'Cancelado',
      _ => _humanize(status),
    };
  }

  static String locationSummary({
    required double? latitude,
    required double? longitude,
  }) {
    if (latitude == null || longitude == null) {
      return 'Sin registrar';
    }
    return '${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}';
  }

  static String sanitizeBackendMessage(String message) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) return 'Revisa los datos e intenta nuevamente.';

    final fieldRequired = RegExp(
      r'(?:the\s+)?(\w+)\s+field\s+is\s+required',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (fieldRequired != null) {
      return _fieldRequiredMessage(fieldRequired.group(1)!);
    }

    if (RegExp(r'is required\.?$', caseSensitive: false).hasMatch(trimmed) &&
        RegExp(r'^[A-Z][a-zA-Z]+$').hasMatch(trimmed.split(' ').first)) {
      return _fieldRequiredMessage(trimmed.split(' ').first);
    }

    if (trimmed.toLowerCase().contains('credential must be set')) {
      return 'El servidor no tiene configuradas las credenciales Firebase Admin. '
          'El equipo backend debe inicializar FirebaseApp en Cloud Run.';
    }

    if (trimmed.toLowerCase().contains('proveedor de correo') ||
        trimmed.toLowerCase().contains('email provider') ||
        trimmed.toLowerCase().contains('mail provider')) {
      return 'El servidor aún no tiene configurado el envío de correos. '
          'Prueba más tarde o contacta soporte.';
    }

    if (trimmed.toLowerCase().contains('idx10206') ||
        trimmed.toLowerCase().contains('unable to validate audience')) {
      return 'El servidor no pudo validar tu sesión Firebase. '
          'El equipo backend debe configurar ValidAudience=ciervoclub-70a3c.';
    }

    if (trimmed.toLowerCase().contains('falta kid en el encabezado') ||
        trimmed.toLowerCase().contains('firebaseidtoken invalido')) {
      return 'El servidor rechazó el token de Firebase. '
          'La app envía un ID token válido; si persiste, el backend debe revisar su verificador JWT.';
    }

    if (trimmed.toLowerCase().contains('value cannot be null') ||
        trimmed.toLowerCase().contains('propertyname')) {
      return 'No pudimos completar la activación. Intenta de nuevo en unos segundos.';
    }

    if (trimmed.contains('could not be translated') ||
        trimmed.contains('string.Format') ||
        trimmed.contains('OrderByDescending') ||
        trimmed.contains('ThenBy') ||
        trimmed.toLowerCase().contains('invalid column name') ||
        trimmed.toLowerCase().contains('sqlexception') ||
        trimmed.contains('SqlException') ||
        trimmed.toLowerCase().contains('business_responded_at') ||
        trimmed.toLowerCase().contains('business_response') ||
        trimmed.contains('Entity Framework') ||
        trimmed.contains('fwlink/?linkid=')) {
      return 'No pudimos cargar esta información porque el servidor necesita '
          'actualizar su base de datos. Intenta nuevamente más tarde.';
    }

    if (trimmed.toLowerCase().contains('no se pudo completar la solicitud')) {
      return 'No se pudo completar la solicitud. Verifica tu conexión e intenta de nuevo.';
    }

    if (_looksTechnical(trimmed)) {
      return 'Revisa los datos ingresados e intenta nuevamente.';
    }

    final lower = trimmed.toLowerCase();
    if (lower.contains('provider') ||
        lower.contains('not found') ||
        lower.contains('dioexception') ||
        lower.contains('null check operator') ||
        lower.contains('stacktrace') ||
        lower.contains('backend define') ||
        lower.contains('backend decide') ||
        lower.contains('endpoint legacy') ||
        lower.contains('mensaje técnico')) {
      return 'No pudimos completar la acción. Intenta nuevamente.';
    }

    return trimmed;
  }

  static String _fieldRequiredMessage(String field) {
    final key = field.toLowerCase();
    return switch (key) {
      'subjectrole' =>
        'Falta información de tu perfil. Cierra sesión, vuelve a entrar e intenta de nuevo.',
      'publiccode' =>
        'No pudimos crear el recurso. Intenta nuevamente en unos segundos.',
      'documenttype' => 'Selecciona el tipo de documento.',
      'documentnumber' => 'Ingresa el número de documento.',
      'vehicletype' => 'Selecciona el tipo de vehículo.',
      'phonenumber' || 'phone' => 'Ingresa tu teléfono.',
      'user' || 'email' => 'Ingresa tu correo electrónico.',
      'birthdate' => 'Selecciona tu fecha de nacimiento.',
      'businessid' =>
        'Elige un comercio primero. Abre Pindunk desde Comercios.',
      _ => 'Completa todos los campos obligatorios.',
    };
  }

  static bool _looksTechnical(String value) {
    if (value.contains('_') && value == value.toLowerCase()) return true;
    if (RegExp(r'^[a-z]+_[a-z0-9_]+$').hasMatch(value)) return true;
    if (RegExp(r'^[A-Z][a-zA-Z]+$').hasMatch(value) &&
        value.length > 2 &&
        !value.contains(' ')) {
      return true;
    }
    return false;
  }

  static String _titleFromCode(String code) {
    final words = code
        .replaceAll('-', '_')
        .split('_')
        .where((w) => w.isNotEmpty)
        .map(
          (w) => w.length <= 3
              ? w.toUpperCase()
              : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}',
        );
    return 'Plan ${words.join(' ')}';
  }

  static String secureShipmentStatus(String? statusName) {
    if (statusName == null || statusName.isEmpty) {
      return 'En preparación';
    }
    final key = statusName.replaceAll('_', '').replaceAll(' ', '');
    return switch (key.toLowerCase()) {
      'created' => 'Creado',
      'pendingacceptance' => 'Esperando aceptación',
      'rejected' => 'Rechazado',
      'accepted' => 'Aceptado',
      'fundsheld' => 'Fondos retenidos',
      'pinsgenerated' => 'PIN listos',
      'pickedup' => 'Recogido',
      'intransit' => 'En tránsito',
      'logisticscenter' => 'En centro logístico',
      'outfordelivery' => 'En reparto',
      'arriveddestination' => 'Llegó al destino',
      'senderpinvalidated' => 'PIN emisor confirmado',
      'receiverpinvalidated' => 'PIN receptor confirmado',
      'deliveryconfirmed' => 'Entrega confirmada',
      'paymentreleased' => 'Pago liberado',
      'completed' => 'Completado',
      'cancelled' => 'Cancelado',
      'expired' => 'Expirado',
      'disputed' => 'En disputa',
      'refunded' => 'Reembolsado',
      'failed' => 'Fallido',
      _ => _humanize(statusName),
    };
  }

  static Color secureShipmentStatusColor(String? statusName) {
    final key = (statusName ?? '').replaceAll('_', '').toLowerCase();
    if (key.contains('pending') || key.contains('accepted')) {
      return const Color(0xFFE6A817);
    }
    if (key.contains('completed') ||
        key.contains('paymentreleased') ||
        key.contains('deliveryconfirmed')) {
      return const Color(0xFF2E7D52);
    }
    if (key.contains('disputed') ||
        key.contains('rejected') ||
        key.contains('failed') ||
        key.contains('cancelled')) {
      return const Color(0xFFC62828);
    }
    if (key.contains('fundsheld') || key.contains('pins')) {
      return const Color(0xFF1565C0);
    }
    return const Color(0xFF757575);
  }

  static String familyCardStatus(String? status) {
    if (status == null || status.isEmpty) return 'Activa';
    final key = status.toLowerCase().replaceAll('_', '');
    return switch (key) {
      'active' || 'verified' || 'approved' => 'Activa',
      'pending' || 'pendingverification' || 'validating' => 'Validando',
      'frozen' => 'Congelada',
      'inactive' || 'disabled' => 'Inactiva',
      'rejected' || 'failed' => 'Rechazada',
      'removed' || 'deleted' => 'Eliminada',
      _ => _humanize(status),
    };
  }

  static String familyPaymentStatus(String? status) {
    if (status == null || status.isEmpty) return 'Pendiente';
    final key = status.toLowerCase().replaceAll('_', '');
    return switch (key) {
      'completed' || 'approved' || 'paid' || 'succeeded' => 'Completado',
      'pending' || 'processing' => 'Pendiente',
      'pendingparent' || 'awaitingapproval' => 'Esperando tutor',
      'rejected' || 'declined' => 'Rechazado',
      'refunded' => 'Reembolsado',
      'failed' => 'Fallido',
      _ => _humanize(status),
    };
  }

  static String familyFundingSource(String? source) {
    if (source == null || source.isEmpty) return 'Wallet Kids';
    final key = source.toLowerCase().replaceAll('_', '');
    return switch (key) {
      'wallet' || 'kidwallet' || 'kidswallet' => 'Wallet Kids',
      'parentcard' || 'familycard' || 'guardiancard' => 'Tarjeta del tutor',
      _ => _humanize(source),
    };
  }

  static String _humanize(String value) {
    if (value.contains('_')) {
      return value
          .split('_')
          .map(
            (part) => part.isEmpty
                ? ''
                : '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}',
          )
          .join(' ');
    }
    if (RegExp(r'^[a-z]+([A-Z][a-z]+)+$').hasMatch(value)) {
      return value.replaceAllMapped(
        RegExp(r'([a-z])([A-Z])'),
        (m) => '${m.group(1)} ${m.group(2)}',
      );
    }
    return value;
  }
}
