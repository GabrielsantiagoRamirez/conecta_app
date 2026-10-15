class PersonLookupResult {
  const PersonLookupResult({
    required this.lookup,
    this.displayName,
    this.userId,
    this.username,
    this.ciervoUserCode,
  });

  /// Valor para resolve / transfer (CIERVO ID, @usuario o userId).
  final String lookup;
  final String? displayName;
  final String? userId;
  final String? username;
  final String? ciervoUserCode;

  String get subtitle {
    final parts = <String>[
      if (displayName != null && displayName!.trim().isNotEmpty) displayName!,
      if (ciervoUserCode != null && ciervoUserCode!.trim().isNotEmpty)
        ciervoUserCode!,
      if (username != null && username!.trim().isNotEmpty)
        username!.startsWith('@') ? username! : '@$username!',
    ];
    return parts.toSet().join(' · ');
  }
}
