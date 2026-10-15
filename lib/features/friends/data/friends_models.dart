class FriendProfile {
  const FriendProfile({
    required this.userId,
    required this.displayName,
    this.username,
    this.ciervoUserCode,
    this.photoUrl,
    this.country,
    this.city,
    this.relation = 'adult',
    this.friendshipStatus = 'none',
    this.friendshipId,
    this.canAddFriend = false,
    this.canMessage = false,
    this.isInternational = false,
  });

  factory FriendProfile.fromJson(Map<String, dynamic> json) => FriendProfile(
    userId: '${json['userId'] ?? json['id'] ?? ''}',
    displayName:
        '${json['displayName'] ?? json['fullName'] ?? json['name'] ?? 'Usuario'}'
            .trim(),
    username: _opt(json['username'] ?? json['userName']),
    ciervoUserCode: _opt(json['ciervoUserCode'] ?? json['ciervoId']),
    photoUrl: _opt(json['photoUrl'] ?? json['profilePhotoUrl']),
    country: _opt(json['country']),
    city: _opt(json['city']),
    relation: _opt(json['relation']) ?? 'adult',
    friendshipStatus: (_opt(json['friendshipStatus'] ?? json['status']) ?? 'none')
        .toLowerCase(),
    friendshipId: _int(json['friendshipId']),
    canAddFriend: json['canAddFriend'] == true,
    canMessage: json['canMessage'] == true,
    isInternational: json['isInternational'] == true,
  );

  final String userId;
  final String displayName;
  final String? username;
  final String? ciervoUserCode;
  final String? photoUrl;
  final String? country;
  final String? city;
  final String relation;
  final String friendshipStatus;
  final int? friendshipId;
  final bool canAddFriend;
  final bool canMessage;
  final bool isInternational;

  bool get isPendingOut =>
      friendshipStatus == 'pending' && !canAddFriend && !canMessage;
  bool get isPendingIn =>
      friendshipStatus == 'pending_in' ||
      (friendshipStatus == 'pending' && friendshipId != null && canAddFriend);
  bool get needsTutor => friendshipStatus.contains('tutor');

  static String? _opt(dynamic value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty || text.toLowerCase() == 'null') {
      return null;
    }
    return text;
  }

  static int? _int(dynamic value) {
    if (value is int) return value;
    return int.tryParse('$value');
  }
}

class FriendListPage {
  const FriendListPage({
    required this.items,
    this.page = 1,
    this.pageSize = 24,
    this.total = 0,
    this.internationalEnabled = false,
    this.strangerSearchEnabled = false,
  });

  factory FriendListPage.fromJson(Map<String, dynamic> json) {
    final raw = json['items'] ?? json['friends'] ?? json['value'];
    final list = raw is List ? raw : const [];
    return FriendListPage(
      items: list
          .whereType<Map>()
          .map((item) => FriendProfile.fromJson(Map<String, dynamic>.from(item)))
          .where((item) => item.userId.isNotEmpty)
          .toList(),
      page: FriendProfile._int(json['page']) ?? 1,
      pageSize: FriendProfile._int(json['pageSize']) ?? 24,
      total: FriendProfile._int(json['total']) ?? 0,
      internationalEnabled: json['internationalEnabled'] == true,
      strangerSearchEnabled: json['strangerSearchEnabled'] == true,
    );
  }

  final List<FriendProfile> items;
  final int page;
  final int pageSize;
  final int total;
  final bool internationalEnabled;
  final bool strangerSearchEnabled;
}

class SocialPrivacySettings {
  const SocialPrivacySettings({
    this.app = 'ciervo',
    this.whoCanContact = 'RequireApproval',
    this.allowMessagesBeforeAccept = false,
    this.allowStrangerSearch = false,
    this.allowInternationalSearch = false,
  });

  factory SocialPrivacySettings.fromJson(Map<String, dynamic> json) =>
      SocialPrivacySettings(
        app: '${json['app'] ?? 'ciervo'}',
        whoCanContact: '${json['whoCanContact'] ?? 'RequireApproval'}',
        allowMessagesBeforeAccept: json['allowMessagesBeforeAccept'] == true,
        allowStrangerSearch: json['allowStrangerSearch'] == true,
        allowInternationalSearch: json['allowInternationalSearch'] == true,
      );

  final String app;
  final String whoCanContact;
  final bool allowMessagesBeforeAccept;
  final bool allowStrangerSearch;
  final bool allowInternationalSearch;
}

class PhoneContactMatch {
  const PhoneContactMatch({
    required this.phoneMasked,
    required this.status,
    this.displayName,
    this.userId,
    this.username,
    this.ciervoUserCode,
    this.photoUrl,
    this.canAddFriend = false,
    this.canMessage = false,
    this.inviteUrl,
  });

  factory PhoneContactMatch.fromJson(Map<String, dynamic> json) =>
      PhoneContactMatch(
        phoneMasked: '${json['phoneMasked'] ?? ''}',
        status: '${json['status'] ?? 'invite'}',
        displayName: FriendProfile._opt(json['displayName'] ?? json['name']),
        userId: FriendProfile._int(json['userId'])?.toString(),
        username: FriendProfile._opt(json['username']),
        ciervoUserCode: FriendProfile._opt(json['ciervoUserCode']),
        photoUrl: FriendProfile._opt(json['photoUrl']),
        canAddFriend: json['canAddFriend'] == true,
        canMessage: json['canMessage'] == true,
        inviteUrl: FriendProfile._opt(json['inviteUrl']),
      );

  final String phoneMasked;
  final String status;
  final String? displayName;
  final String? userId;
  final String? username;
  final String? ciervoUserCode;
  final String? photoUrl;
  final bool canAddFriend;
  final bool canMessage;
  final String? inviteUrl;
}

class PhoneContactSyncResult {
  const PhoneContactSyncResult({
    required this.onCiervo,
    required this.invite,
  });

  factory PhoneContactSyncResult.fromJson(Map<String, dynamic> json) =>
      PhoneContactSyncResult(
        onCiervo: _list(json['onCiervo']),
        invite: _list(json['invite']),
      );

  final List<PhoneContactMatch> onCiervo;
  final List<PhoneContactMatch> invite;

  static List<PhoneContactMatch> _list(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((item) => PhoneContactMatch.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }
}
