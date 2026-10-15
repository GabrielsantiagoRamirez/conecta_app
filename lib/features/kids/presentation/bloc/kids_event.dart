import 'dart:async';

sealed class KidsEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class KidsLoadChildren extends KidsEvent {}

final class KidsLoadChild extends KidsEvent {
  KidsLoadChild(this.childId);

  final String childId;
}

final class KidsSaveChild extends KidsEvent {
  KidsSaveChild({this.childId, required this.data});

  final String? childId;
  final Map<String, dynamic> data;
}

final class KidsDeleteChild extends KidsEvent {
  KidsDeleteChild(this.childId);

  final String childId;
}

final class KidsSaveAllowedBusinesses extends KidsEvent {
  KidsSaveAllowedBusinesses(this.childId, this.businessIds);

  final String childId;
  final List<String> businessIds;
}

final class KidsLoadBusinessCandidates extends KidsEvent {
  KidsLoadBusinessCandidates(
    this.childId, {
    this.query,
    this.city,
    this.categoryId,
  });

  final String childId;
  final String? query;
  final String? city;
  final int? categoryId;
}

final class KidsLoadCategoryCandidates extends KidsEvent {
  KidsLoadCategoryCandidates(this.childId);

  final String childId;
}

final class KidsLoadAllowedCategories extends KidsEvent {
  KidsLoadAllowedCategories(this.childId);

  final String childId;
}

final class KidsSaveAllowedCategories extends KidsEvent {
  KidsSaveAllowedCategories(this.childId, this.categoryIds);

  final String childId;
  final List<int> categoryIds;
}

final class KidsLinkChild extends KidsEvent {
  KidsLinkChild({required this.kidsPublicId, required this.relationshipType});

  final String kidsPublicId;
  final int relationshipType;
}

final class KidsUploadChildPhoto extends KidsEvent {
  KidsUploadChildPhoto({
    required this.childId,
    required this.path,
    required this.fileName,
  });

  final String childId;
  final String path;
  final String fileName;
}

final class KidsCreateKidAccount extends KidsEvent {
  KidsCreateKidAccount({
    required this.childId,
    required this.username,
    required this.pin,
  });

  final String childId;
  final String username;
  final String pin;
}

final class KidsUpdateKidPin extends KidsEvent {
  KidsUpdateKidPin({required this.childId, required this.pin});

  final String childId;
  final String pin;
}
