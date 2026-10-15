import 'package:nfc_manager/nfc_manager.dart';

abstract final class PaymentEngineNfc {
  static Future<bool> writePayload(String payload) async {
    final available = await NfcManager.instance.isAvailable();
    if (!available) return false;
    var wrote = false;
    await NfcManager.instance.startSession(
      onDiscovered: (tag) async {
        final ndef = Ndef.from(tag);
        if (ndef == null || !ndef.isWritable) {
          await NfcManager.instance.stopSession(
            errorMessage: 'Esta etiqueta NFC no se puede escribir.',
          );
          return;
        }
        final uri = Uri.tryParse(payload);
        final record = uri != null && uri.hasScheme
            ? NdefRecord.createUri(uri)
            : NdefRecord.createText(payload);
        await ndef.write(NdefMessage([record]));
        wrote = true;
        await NfcManager.instance.stopSession();
      },
    );
    return wrote;
  }
}
