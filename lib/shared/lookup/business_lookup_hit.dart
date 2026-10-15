class BusinessLookupHit {
  const BusinessLookupHit({
    required this.id,
    required this.name,
    this.city,
    this.address,
  });

  final String id;
  final String name;
  final String? city;
  final String? address;

  String get subtitle {
    final bits = <String>[
      'ID $id',
      if (city != null && city!.trim().isNotEmpty) city!,
      if (address != null && address!.trim().isNotEmpty) address!,
    ];
    return bits.join(' · ');
  }
}
