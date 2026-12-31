import 'package:flutter/material.dart';

import '../../features/users/domain/entities/user_search_result.dart';
import '../../features/users/presentation/pages/user_search_page.dart';
import '../../features/wallet/presentation/bloc/transfer_directory_bloc.dart';
import '../../features/wallet/presentation/widgets/transfer_directory_actions.dart';
import '../../features/wallet/presentation/widgets/transfer_directory_list_sheet.dart';
import '../widgets/ciervo_id_qr_scanner_page.dart';
import 'person_lookup_result.dart';

enum PersonDirectoryFocus { ciervoId, username }

class PersonDirectoryOutcome {
  const PersonDirectoryOutcome.picked(this.person) : focus = null;
  const PersonDirectoryOutcome.focus(this.focus) : person = null;

  final PersonLookupResult? person;
  final PersonDirectoryFocus? focus;
}

/// Misma grilla que Transferir dinero: buscar, CIERVO ID, @, contactos, QR, etc.
abstract final class PersonDirectoryLookup {
  static Future<PersonDirectoryOutcome?> handle(
    BuildContext context,
    TransferDirectoryAction action,
  ) async {
    switch (action) {
      case TransferDirectoryAction.search:
        final picked = await Navigator.of(context).push<UserSearchResult>(
          MaterialPageRoute(
            builder: (_) => const UserSearchPage(pickRecipient: true),
          ),
        );
        if (picked == null) return null;
        return PersonDirectoryOutcome.picked(_fromSearch(picked));
      case TransferDirectoryAction.ciervoId:
        return const PersonDirectoryOutcome.focus(
          PersonDirectoryFocus.ciervoId,
        );
      case TransferDirectoryAction.username:
        return const PersonDirectoryOutcome.focus(
          PersonDirectoryFocus.username,
        );
      case TransferDirectoryAction.contacts:
        return _fromSheet(
          context,
          'Contactos Trans Conecta',
          TransferDirectorySource.contacts,
        );
      case TransferDirectoryAction.favorites:
        return _fromSheet(
          context,
          'Favoritos',
          TransferDirectorySource.favorites,
        );
      case TransferDirectoryAction.scanQr:
        final code = await Navigator.of(context).push<String>(
          MaterialPageRoute(builder: (_) => const CiervoIdQrScannerPage()),
        );
        if (code == null || code.trim().isEmpty) return null;
        return PersonDirectoryOutcome.picked(
          PersonLookupResult(lookup: code.trim(), ciervoUserCode: code.trim()),
        );
      case TransferDirectoryAction.recent:
        return _fromSheet(
          context,
          'Transferencias recientes',
          TransferDirectorySource.recent,
        );
    }
  }

  static Future<PersonDirectoryOutcome?> _fromSheet(
    BuildContext context,
    String title,
    TransferDirectorySource source,
  ) async {
    final entry = await showTransferDirectoryListSheet(
      context,
      title: title,
      source: source,
      showFavoriteToggle: true,
    );
    if (entry == null) return null;
    return PersonDirectoryOutcome.picked(
      PersonLookupResult(
        lookup: entry.lookup,
        displayName: entry.displayName,
        userId: entry.userId,
        username: entry.username,
        ciervoUserCode: entry.ciervoUserCode,
      ),
    );
  }

  static PersonLookupResult _fromSearch(UserSearchResult picked) {
    final lookup = picked.ciervoUserCode?.trim().isNotEmpty == true
        ? picked.ciervoUserCode!
        : (picked.username?.trim().isNotEmpty == true
              ? (picked.username!.startsWith('@')
                    ? picked.username!
                    : '@${picked.username!}')
              : picked.userId);
    return PersonLookupResult(
      lookup: lookup,
      displayName: picked.fullName,
      userId: picked.userId,
      username: picked.username,
      ciervoUserCode: picked.ciervoUserCode,
    );
  }
}
