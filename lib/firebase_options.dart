import 'package:firebase_core/firebase_core.dart';

/// Firebase ayarları. Yerel geliştirmede emülatör ("demo-lonca"), yayında
/// gerçek proje ("lonca-sohbet", yalnızca web uygulaması kayıtlı) kullanılır.
/// Web API anahtarı gizli değildir; erişimi firestore.rules korur.
class DefaultFirebaseOptions {
  static const FirebaseOptions emulator = FirebaseOptions(
    apiKey: 'demo-anahtar',
    appId: '1:000000000000:web:0000000000000000',
    messagingSenderId: '000000000000',
    projectId: 'demo-lonca',
  );

  static const FirebaseOptions gercek = FirebaseOptions(
    apiKey: 'AIzaSyC-CLxEAYkY8E1Jf7Jf03E9OHnsy4sAmLI',
    appId: '1:338939266703:web:efac3f4fc2d692da2192fa',
    messagingSenderId: '338939266703',
    projectId: 'lonca-sohbet',
    authDomain: 'lonca-sohbet.firebaseapp.com',
    storageBucket: 'lonca-sohbet.firebasestorage.app',
  );
}
