import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'ekranlar/ana_ekran.dart';
import 'ekranlar/giris_ekrani.dart';
import 'firebase_options.dart';
import 'tema.dart';

/// Gerçek Firebase projesi açılana kadar varsayılan olarak yerel emülatöre
/// bağlanır. Gerçek projeye geçince `--dart-define=EMULATOR=false` ya da
/// varsayılanı değiştirmek yeterli.
const _emulator = bool.fromEnvironment('EMULATOR', defaultValue: true);
const _emulatorAdresi = String.fromEnvironment(
  'EMULATOR_HOST',
  defaultValue: '127.0.0.1',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (_emulator) {
    await FirebaseAuth.instance.useAuthEmulator(_emulatorAdresi, 9099);
    // Web'de kayıtlı oturum, emülatöre yönlenmeden önce gerçek Google
    // sunucusunda doğrulanmaya çalışılıyor; başarısız olunca emülatör
    // bağlantısı da kurulamıyor. Test modunda oturumu hiç saklamayarak bu
    // yarışı önlüyoruz (gerçek projede oturum normal şekilde kalır).
    if (kIsWeb) await FirebaseAuth.instance.setPersistence(Persistence.NONE);
    FirebaseFirestore.instance.useFirestoreEmulator(_emulatorAdresi, 8188);
  }
  runApp(const LoncaUygulamasi());
}

class LoncaUygulamasi extends StatelessWidget {
  const LoncaUygulamasi({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: uygulamaAdi,
      debugShowCheckedModeBanner: false,
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: temaOlustur(),
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, durum) {
          if (durum.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              backgroundColor: Renk.zemin,
              body: Center(child: CircularProgressIndicator()),
            );
          }
          return durum.data == null
              ? const GirisEkrani()
              : AnaEkran(key: ValueKey(durum.data!.uid));
        },
      ),
    );
  }
}
