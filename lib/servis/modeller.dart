import 'package:cloud_firestore/cloud_firestore.dart';

typedef Belge = DocumentSnapshot<Map<String, dynamic>>;

class Profil {
  final String uid;
  final String ad;

  const Profil({required this.uid, required this.ad});

  factory Profil.belgeden(Belge b) =>
      Profil(uid: b.id, ad: (b.data()?['ad'] as String?) ?? 'Bilinmeyen');
}

class Sunucu {
  final String id;
  final String ad;
  final String sahip;
  final String davetKodu;
  final List<String> uyeler;

  const Sunucu({
    required this.id,
    required this.ad,
    required this.sahip,
    required this.davetKodu,
    required this.uyeler,
  });

  factory Sunucu.belgeden(Belge b) {
    final v = b.data()!;
    return Sunucu(
      id: b.id,
      ad: v['ad'] as String,
      sahip: v['sahip'] as String,
      davetKodu: v['davetKodu'] as String,
      uyeler: List<String>.from(v['uyeler'] as List),
    );
  }

  /// Sunucu simgesinde gösterilen kısaltma: "Gece Baskını" -> "GB".
  String get kisaltma {
    final kelimeler = ad.trim().split(RegExp(r'\s+'));
    return kelimeler
        .take(2)
        .map((k) => k.isEmpty ? '' : k.characters.first.toUpperCase())
        .join();
  }
}

class Kanal {
  final String id;
  final String ad;
  final int sira;

  const Kanal({required this.id, required this.ad, required this.sira});

  factory Kanal.belgeden(Belge b) {
    final v = b.data()!;
    return Kanal(id: b.id, ad: v['ad'] as String, sira: v['sira'] as int);
  }
}

class Mesaj {
  final String id;
  final String yazar;
  final String yazarAd;
  final String metin;
  final DateTime zaman;

  const Mesaj({
    required this.id,
    required this.yazar,
    required this.yazarAd,
    required this.metin,
    required this.zaman,
  });

  factory Mesaj.belgeden(Belge b) {
    // Gönderilip sunucuya henüz ulaşmamış mesajda zaman boş gelir.
    final v = b.data()!;
    return Mesaj(
      id: b.id,
      yazar: v['yazar'] as String,
      yazarAd: v['yazarAd'] as String,
      metin: v['metin'] as String,
      zaman: (v['zaman'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

extension on String {
  Iterable<String> get characters => runes.map(String.fromCharCode);
}
