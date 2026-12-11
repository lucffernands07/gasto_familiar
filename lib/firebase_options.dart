import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError('Plataforma não suportada');
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDq_GMcCXsvskqYgaAZ37BeezGV0KqiPyE',
    appId: '1:170411335258:web:e0586e0828cf1262d5ea85',
    messagingSenderId: '170411335258',
    projectId: 'controle-familiar-b9057',
    authDomain: 'https://firebaseapp.com',
    storageBucket: 'controle-familiar-b9057.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyALnFM1cKm7W0vB2pDnTzhxaHIFoUp-yO8',
    appId: '1:170411335258:android:ab495b9ece7edd5d92c263',
    messagingSenderId: '170411335258',
    projectId: 'controle-familiar-b9057',
    storageBucket: 'controle-familiar-b9057.firebasestorage.app',
  );
}
