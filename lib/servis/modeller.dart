import 'package:cloud_firestore/cloud_firestore.dart';

typedef Belge = DocumentSnapshot<Map<String, dynamic>>;

DateTime? _zaman(Object? v) => (v as Timestamp?)?.toDate();

/// { anahtar: Timestamp } haritasını okur; bekleyen (null) değerleri atlar.
Map<String, DateTime> _zamanHaritasi(Object? v) {
  final sonuc = <String, DateTime>{};
  (v as Map<String, dynamic>? ?? const {}).forEach((k, z) {
    final t = _zaman(z);
    if (t != null) sonuc[k] = t;
  });
  return sonuc;
}

/// Son nabızdan bu yana bu süre geçmediyse kullanıcı çevrimiçi sayılır.
const cevrimiciEsigi = Duration(minutes: 3);

class Profil {
  final String uid;
  final String ad;

  /// Benzersiz kullanıcı adı (@etiket). Eski hesaplarda boş olabilir.
  final String? etiket;
  final DateTime? sonGorulme;

  const Profil({
    required this.uid,
    required this.ad,
    this.etiket,
    this.sonGorulme,
  });

  factory Profil.belgeden(Belge b) {
    final v = b.data() ?? const {};
    return Profil(
      uid: b.id,
      ad: (v['ad'] as String?) ?? 'Bilinmeyen',
      etiket: v['etiket'] as String?,
      sonGorulme: _zaman(v['sonGorulme']),
    );
  }

  bool get cevrimici {
    final s = sonGorulme;
    return s != null && DateTime.now().difference(s) < cevrimiciEsigi;
  }
}

class Sunucu {
  final String id;
  final String ad;
  final String sahip;
  final String davetKodu;
  final List<String> uyeler;

  /// Kanal kimliği -> o kanala yazılan son mesajın zamanı (okunmamış için).
  final Map<String, DateTime> kanalSon;

  const Sunucu({
    required this.id,
    required this.ad,
    required this.sahip,
    required this.davetKodu,
    required this.uyeler,
    this.kanalSon = const {},
  });

  factory Sunucu.belgeden(Belge b) {
    final v = b.data()!;
    return Sunucu(
      id: b.id,
      ad: v['ad'] as String,
      sahip: v['sahip'] as String,
      davetKodu: v['davetKodu'] as String,
      uyeler: List<String>.from(v['uyeler'] as List),
      kanalSon: _zamanHaritasi(v['kanalSon']),
    );
  }

  /// Okuma işaretlerine göre okunmamış mesajı olan kanallar.
  /// [anahtar] kanal kimliğinden okuma işareti anahtarını üretir.
  Set<String> okunmamisKanallar(
    Map<String, DateTime> okunan,
    String Function(String kid) anahtar,
  ) => {
    for (final MapEntry(key: kid, value: son) in kanalSon.entries)
      if (okunan[anahtar(kid)] case final okuma
          when okuma == null || son.isAfter(okuma))
        kid,
  };

  /// Sunucu simgesinde gösterilen kısaltma: "Gece Baskını" -> "GB".
  String get kisaltma {
    final kelimeler = ad.trim().split(RegExp(r'\s+'));
    return kelimeler
        .take(2)
        .map(
          (k) =>
              k.isEmpty ? '' : String.fromCharCode(k.runes.first).toUpperCase(),
        )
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
      zaman: _zaman(v['zaman']) ?? DateTime.now(),
    );
  }
}

/// İki kişi arasındaki belgelerin ortak kimliği: küçük uid önce.
String ciftKimligi(String a, String b) =>
    a.compareTo(b) < 0 ? '${a}_$b' : '${b}_$a';

class Arkadaslik {
  final String id;
  final String diger;
  final String gonderen;
  final bool kabul;

  const Arkadaslik({
    required this.id,
    required this.diger,
    required this.gonderen,
    required this.kabul,
  });

  factory Arkadaslik.belgeden(Belge b, String ben) {
    final v = b.data()!;
    final uyeler = List<String>.from(v['uyeler'] as List);
    return Arkadaslik(
      id: b.id,
      diger: uyeler.firstWhere((u) => u != ben, orElse: () => ben),
      gonderen: v['gonderen'] as String,
      kabul: v['durum'] == 'kabul',
    );
  }

  /// Bana gelen, henüz yanıtlamadığım istek.
  bool gelenIstek(String ben) => !kabul && gonderen != ben;
}

class Dm {
  final String id;
  final String diger;
  final String? sonMesaj;
  final DateTime? sonZaman;
  final Map<String, DateTime> okundu;

  const Dm({
    required this.id,
    required this.diger,
    this.sonMesaj,
    this.sonZaman,
    this.okundu = const {},
  });

  factory Dm.belgeden(Belge b, String ben) {
    final v = b.data()!;
    final uyeler = List<String>.from(v['uyeler'] as List);
    return Dm(
      id: b.id,
      diger: uyeler.firstWhere((u) => u != ben, orElse: () => ben),
      sonMesaj: v['sonMesaj'] as String?,
      sonZaman: _zaman(v['sonZaman']),
      okundu: _zamanHaritasi(v['okundu']),
    );
  }

  bool okunmamis(String ben) {
    final son = sonZaman;
    if (son == null) return false;
    final okuma = okundu[ben];
    return okuma == null || son.isAfter(okuma);
  }
}
