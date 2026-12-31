import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError('FCM web no configurado.');
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError('Plataforma no soportada para FCM.');
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAUtVD8Zt2DFUpl8cFzEtTTh6jxfW6y86c',
    appId: '1:420721280337:android:f3b3e479cc758b97e97f70',
    messagingSenderId: '420721280337',
    projectId: 'uplipay-ubitt',
    storageBucket: 'uplipay-ubitt.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyAUtVD8Zt2DFUpl8cFzEtTTh6jxfW6y86c',
    appId: '1:420721280337:ios:f3b3e479cc758b97e97f70',
    messagingSenderId: '420721280337',
    projectId: 'uplipay-ubitt',
    storageBucket: 'uplipay-ubitt.firebasestorage.app',
    iosBundleId: 'com.company.ciervoclub',
  );
}
