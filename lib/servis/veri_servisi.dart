import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'modeller.dart';

/// Firestore ile konuşan tek yer. Ekranlar doğrudan Firestore'a dokunmaz.
class VeriServisi {
  VeriServisi._();
  static final ornek = VeriServisi._();

  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String get uid => _auth.currentUser!.uid;

  /// Kayıt sırasında profil belgesi yazılana kadar "kullanıcı adı seç"
  /// ekranının bir anlığına görünmesini engeller.
  final kayitSuruyor = ValueNotifier(false);

  CollectionReference<Map<String, dynamic>> get _kullanicilar =>
      _db.collection('kullanicilar');

  CollectionReference<Map<String, dynamic>> get _sunucular =>
      _db.collection('sunucular');

  CollectionReference<Map<String, dynamic>> _kanallar(String sid) =>
      _sunucular.doc(sid).collection('kanallar');

  CollectionReference<Map<String, dynamic>> _mesajlar(String sid, String kid) =>
      _kanallar(sid).doc(kid).collection('mesajlar');

  CollectionReference<Map<String, dynamic>> get _arkadasliklar =>
      _db.collection('arkadasliklar');

  CollectionReference<Map<String, dynamic>> get _dmler =>
      _db.collection('dmler');

  // ---------- Hesap ----------

  static final _etiketKalibi = RegExp(r'^[a-z0-9_.]{3,20}$');

  /// Kullanıcı adını küçük harfe çevirip denetler; hatalıysa açıklama döner.
  static String? etiketHatasi(String etiket) {
    if (etiket.length < 3) return 'En az 3 karakter';
    if (etiket.length > 20) return 'En fazla 20 karakter';
    if (!_etiketKalibi.hasMatch(etiket)) {
      return 'Sadece a-z, 0-9, alt çizgi ve nokta';
    }
    return null;
  }

  static String etiketDuzelt(String girdi) =>
      girdi.trim().replaceFirst('@', '').toLowerCase();

  Future<bool> _etiketBos(String etiket) async =>
      !(await _db.collection('kullaniciAdlari').doc(etiket).get()).exists;

  Future<void> kayitOl(
    String eposta,
    String sifre,
    String ad,
    String etiket,
  ) async {
    if (!await _etiketBos(etiket)) {
      throw const LoncaHatasi('Bu kullanıcı adı alınmış.');
    }
    kayitSuruyor.value = true;
    try {
      await _auth.createUserWithEmailAndPassword(
        email: eposta,
        password: sifre,
      );
      await profilTamamla(ad, etiket);
    } finally {
      kayitSuruyor.value = false;
    }
  }

  /// Profili (ad + benzersiz kullanıcı adı) tek batch'te yazar.
  /// Yeni kayıtta ve kullanıcı adı olmayan eski hesaplarda kullanılır.
  Future<void> profilTamamla(String ad, String etiket) async {
    final profilRef = _kullanicilar.doc(uid);
    final mevcut = await profilRef.get();
    final batch = _db.batch()
      ..set(_db.collection('kullaniciAdlari').doc(etiket), {'uid': uid});
    if (mevcut.exists) {
      batch.update(profilRef, {'ad': ad, 'etiket': etiket});
    } else {
      batch.set(profilRef, {
        'ad': ad,
        'etiket': etiket,
        'olusturma': FieldValue.serverTimestamp(),
      });
    }
    try {
      await batch.commit();
    } on FirebaseException catch (e) {
      // Biri aynı anda aynı adı aldıysa kurallar reddeder.
      if (e.code == 'permission-denied') {
        throw const LoncaHatasi('Bu kullanıcı adı alınmış.');
      }
      rethrow;
    }
  }

  Future<void> girisYap(String eposta, String sifre) =>
      _auth.signInWithEmailAndPassword(email: eposta, password: sifre);

  Future<void> sifreSifirla(String eposta) =>
      _auth.sendPasswordResetEmail(email: eposta);

  Future<void> cikisYap() => _auth.signOut();

  /// Profil belgesi henüz yoksa null döner.
  Stream<Profil?> profilim() => _kullanicilar
      .doc(uid)
      .snapshots()
      .map((b) => b.exists ? Profil.belgeden(b) : null);

  Stream<Profil?> profil(String kimin) => _kullanicilar
      .doc(kimin)
      .snapshots()
      .map((b) => b.exists ? Profil.belgeden(b) : null);

  Future<void> adDegistir(String ad) =>
      _kullanicilar.doc(uid).update({'ad': ad});

  /// Çevrimiçi göstergesi için "buradayım" sinyali.
  Future<void> nabiz() => _kullanicilar.doc(uid).update({
    'sonGorulme': FieldValue.serverTimestamp(),
  });

  // ---------- Sunucular ----------

  Stream<List<Sunucu>> sunucularim() =>
      _sunucular.where('uyeler', arrayContains: uid).snapshots().map((s) {
        final liste = s.docs.map(Sunucu.belgeden).toList();
        liste.sort((a, b) => a.ad.toLowerCase().compareTo(b.ad.toLowerCase()));
        return liste;
      });

  static const _kodHarfleri = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  String _yeniKod() {
    final r = Random.secure();
    return List.generate(
      8,
      (_) => _kodHarfleri[r.nextInt(_kodHarfleri.length)],
    ).join();
  }

  /// Sunucuyu, davet kodunu ve ilk "genel" kanalını tek seferde açar.
  Future<String> sunucuOlustur(String ad) async {
    final sunucuRef = _sunucular.doc();
    final kod = _yeniKod();
    final batch = _db.batch()
      ..set(sunucuRef, {
        'ad': ad,
        'sahip': uid,
        'davetKodu': kod,
        'uyeler': [uid],
        'olusturma': FieldValue.serverTimestamp(),
      })
      ..set(_db.collection('davetler').doc(kod), {'sunucuId': sunucuRef.id})
      ..set(_kanallar(sunucuRef.id).doc(), {
        'ad': 'genel',
        'sira': 0,
        'olusturma': FieldValue.serverTimestamp(),
      });
    await batch.commit();
    return sunucuRef.id;
  }

  /// Davet koduyla katılır, katılınan sunucunun kimliğini döner.
  Future<String> davetleKatil(String kodGirdisi) async {
    final kod = kodGirdisi.trim().toUpperCase();
    if (kod.length != 8) {
      throw const LoncaHatasi('Davet kodu 8 karakter olmalı.');
    }
    final davet = await _db.collection('davetler').doc(kod).get();
    if (!davet.exists) throw const LoncaHatasi('Bu davet kodu geçersiz.');
    final sid = davet.data()!['sunucuId'] as String;
    try {
      await _sunucular.doc(sid).update({
        'uyeler': FieldValue.arrayUnion([uid]),
        'sonKod': kod,
      });
    } on FirebaseException catch (e) {
      // Zaten üyeyse kural reddeder; sunucu okunabiliyorsa sorun yok.
      if (e.code != 'permission-denied') rethrow;
      if ((await _yasaklar(sid).doc(uid).get()).exists) {
        throw const LoncaHatasi('Bu sunucudan yasaklandın.');
      }
      final b = await _sunucular.doc(sid).get();
      if (!b.exists) throw const LoncaHatasi('Sunucu artık yok.');
    }
    return sid;
  }

  Future<void> sunucuAdiDegistir(String sid, String ad) =>
      _sunucular.doc(sid).update({'ad': ad});

  /// Ayrılırken varsa rolüm de silinir (kurallar bunu ister).
  Future<void> sunucudanAyril(String sid) => _sunucular.doc(sid).update({
    'uyeler': FieldValue.arrayRemove([uid]),
    FieldPath(['roller', uid]): FieldValue.delete(),
  });

  /// Sahibin sunucuyu silmesi: kanallar, yasaklar, şikâyetler, davet ve
  /// sunucu belgesi gider.
  Future<void> sunucuSil(Sunucu s) async {
    final alt = await Future.wait([
      _kanallar(s.id).get(),
      _yasaklar(s.id).get(),
      _sikayetler(s.id).get(),
    ]);
    final batch = _db.batch();
    for (final b in alt.expand((q) => q.docs)) {
      batch.delete(b.reference);
    }
    batch
      ..delete(_db.collection('davetler').doc(s.davetKodu))
      ..delete(_sunucular.doc(s.id));
    await batch.commit();
  }

  // ---------- Roller ve moderasyon ----------

  CollectionReference<Map<String, dynamic>> _yasaklar(String sid) =>
      _sunucular.doc(sid).collection('yasaklar');

  CollectionReference<Map<String, dynamic>> _sikayetler(String sid) =>
      _sunucular.doc(sid).collection('sikayetler');

  /// Yalnızca sahip; [Rol.uye] rolü kaldırır.
  Future<void> rolVer(String sid, String hedef, Rol rol) =>
      _sunucular.doc(sid).update({
        FieldPath(['roller', hedef]): switch (rol) {
          Rol.yonetici || Rol.moderator => rol.name,
          Rol.uye || Rol.sahip => FieldValue.delete(),
        },
      });

  Map<Object, Object> _atmaVerisi(String hedef) => {
    'uyeler': FieldValue.arrayRemove([hedef]),
    FieldPath(['roller', hedef]): FieldValue.delete(),
    'sonAtilan': hedef,
  };

  /// Moderatör+: kendinden düşük rütbeli üyeyi çıkarır (davetle dönebilir).
  Future<void> uyeAt(String sid, String hedef) =>
      _sunucular.doc(sid).update(_atmaVerisi(hedef));

  /// Yönetici+: yasaklar ve üyeyse aynı batch'te atar.
  Future<void> yasakla(Sunucu s, String hedef) {
    final batch = _db.batch()
      ..set(_yasaklar(s.id).doc(hedef), {
        'yasaklayan': uid,
        'zaman': FieldValue.serverTimestamp(),
      });
    if (s.uyeler.contains(hedef)) {
      batch.update(_sunucular.doc(s.id), _atmaVerisi(hedef));
    }
    return batch.commit();
  }

  Future<void> yasagiKaldir(String sid, String hedef) =>
      _yasaklar(sid).doc(hedef).delete();

  /// Moderatör+ görebilir.
  Stream<List<Yasak>> yasaklilar(String sid) =>
      _yasaklar(sid)
          .snapshots()
          .map((s) => s.docs.map(Yasak.belgeden).toList());

  /// Kanal mesajını moderatörlere şikâyet eder. Aynı mesaj bir kez
  /// şikâyet edilebilir (belge kimliği sabit, kurallar üzerine yazdırmaz).
  Future<void> sikayetEt(String sid, String kid, Mesaj m, String sebep) async {
    try {
      await _sikayetler(sid).doc('${kid}_${m.id}_$uid').set({
        'sikayetEden': uid,
        'kanal': kid,
        'mesaj': m.id,
        'hedef': m.yazar,
        'metin': m.metin,
        'sebep': sebep,
        'zaman': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw const LoncaHatasi(
          'Şikâyet gönderilemedi: bu mesajı zaten şikâyet etmiş olabilirsin.',
        );
      }
      rethrow;
    }
  }

  /// Moderatör+ görebilir; en yeni önce.
  Stream<List<Sikayet>> sikayetler(String sid) =>
      _sikayetler(sid)
          .orderBy('zaman', descending: true)
          .snapshots()
          .map((s) => s.docs.map(Sikayet.belgeden).toList());

  /// Şikâyeti kapatır; [mesajiSil] ise şikâyet edilen mesaj da silinir.
  Future<void> sikayetKapat(
    Sunucu s,
    Sikayet k, {
    bool mesajiSil = false,
  }) async {
    final sikayet = _sikayetler(s.id).doc(k.id);
    if (mesajiSil) {
      try {
        await (_db.batch()
              ..delete(sikayet)
              ..delete(_mesajlar(s.id, k.kanal).doc(k.mesaj)))
            .commit();
        return;
      } on FirebaseException catch (e) {
        // Mesaj zaten silinmişse kurallar olmayan belgeyi silmeye izin
        // vermez; o durumda yalnızca şikâyeti kapat.
        if (e.code != 'permission-denied') rethrow;
      }
    }
    await sikayet.delete();
  }

  // ---------- Kanallar ----------

  Stream<List<Kanal>> kanallar(String sid) =>
      _kanallar(sid)
          .orderBy('sira')
          .snapshots()
          .map((s) => s.docs.map(Kanal.belgeden).toList());

  Future<void> kanalOlustur(String sid, String ad, int sira) => _kanallar(sid)
      .add({'ad': ad, 'sira': sira, 'olusturma': FieldValue.serverTimestamp()});

  /// Kanalı ve sunucudaki son mesaj kaydını birlikte siler.
  Future<void> kanalSil(String sid, String kid) =>
      (_db.batch()
            ..delete(_kanallar(sid).doc(kid))
            ..update(_sunucular.doc(sid), {
              FieldPath(['kanalSon', kid]): FieldValue.delete(),
            }))
          .commit();

  /// Kanal adlarını Discord gibi küçük harf ve tireli yapar: "Oyun Sohbet" -> "oyun-sohbet".
  static String kanalAdiDuzelt(String ad) => ad
      .trim()
      .replaceAll('I', 'ı')
      .replaceAll('İ', 'i')
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), '-')
      .replaceAll(RegExp(r'[^a-z0-9çğıöşü\-_]'), '');

  /// Kanal okuma işaretlerim: "sunucuId_kanalId" -> son okuma zamanı.
  Stream<Map<String, DateTime>> okunanlar() =>
      _kullanicilar.doc(uid).collection('okunan').snapshots().map((s) {
        final sonuc = <String, DateTime>{};
        for (final b in s.docs) {
          final z = b.data()['zaman'] as Timestamp?;
          // Bekleyen yazımda zaman boş: "şimdi okundu" say.
          sonuc[b.id] = z?.toDate() ?? DateTime.now();
        }
        return sonuc;
      });

  static String kanalAnahtari(String sid, String kid) => '${sid}_$kid';

  Future<void> kanalOkundu(String sid, String kid) => _kullanicilar
      .doc(uid)
      .collection('okunan')
      .doc(kanalAnahtari(sid, kid))
      .set({'zaman': FieldValue.serverTimestamp()});

  // ---------- Kanal mesajları ----------

  Stream<List<Mesaj>> _mesajAkisi(Query<Map<String, dynamic>> q, int adet) => q
      .orderBy('zaman', descending: true)
      .limit(adet)
      .snapshots()
      .map((s) => s.docs.map(Mesaj.belgeden).toList());

  Map<String, dynamic> _mesajVerisi(String metin, String yazarAd) => {
    'yazar': uid,
    'yazarAd': yazarAd,
    'metin': metin,
    'zaman': FieldValue.serverTimestamp(),
  };

  Stream<List<Mesaj>> mesajlar(String sid, String kid, {int adet = 100}) =>
      _mesajAkisi(_mesajlar(sid, kid), adet);

  /// Mesajı yazar ve sunucudaki kanalSon zamanını günceller (bu sayede
  /// diğer üyeler sunucu simgesinde okunmamış noktasını görür).
  Future<void> mesajGonder(
    String sid,
    String kid,
    String metin,
    String yazarAd,
  ) =>
      (_db.batch()
            ..set(_mesajlar(sid, kid).doc(), _mesajVerisi(metin, yazarAd))
            ..update(_sunucular.doc(sid), {
              'sonKanal': kid,
              FieldPath(['kanalSon', kid]): FieldValue.serverTimestamp(),
            })
            ..delete(_kanallar(sid).doc(kid).collection('yazanlar').doc(uid)))
          .commit();

  Future<void> mesajSil(String sid, String kid, String mid) =>
      _mesajlar(sid, kid).doc(mid).delete();

  // ---------- Yazıyor göstergesi ----------

  CollectionReference<Map<String, dynamic>> kanalYazanlari(
    String sid,
    String kid,
  ) => _kanallar(sid).doc(kid).collection('yazanlar');

  CollectionReference<Map<String, dynamic>> dmYazanlari(String id) =>
      _dmler.doc(id).collection('yazanlar');

  /// Bu sohbette yazmakta olanlar (ben hariç): uid -> son "yazıyorum" zamanı.
  Stream<Map<String, DateTime>> yazanlar(
    CollectionReference<Map<String, dynamic>> ref,
  ) => ref.snapshots().map(
    (s) => {
      for (final b in s.docs)
        if (b.id != uid)
          b.id: (b.data()['zaman'] as Timestamp?)?.toDate() ?? DateTime.now(),
    },
  );

  Future<void> yaziyorum(CollectionReference<Map<String, dynamic>> ref) =>
      ref.doc(uid).set({'zaman': FieldValue.serverTimestamp()});

  Future<void> yazmayiBiraktim(CollectionReference<Map<String, dynamic>> ref) =>
      ref.doc(uid).delete();

  // ---------- Arkadaşlar ----------

  Stream<List<Arkadaslik>> arkadasliklar() => _arkadasliklar
      .where('uyeler', arrayContains: uid)
      .snapshots()
      .map((s) => s.docs.map((b) => Arkadaslik.belgeden(b, uid)).toList());

  /// Kullanıcı adıyla arkadaşlık isteği gönderir.
  Future<void> arkadasEkle(String etiketGirdisi) async {
    final etiket = etiketDuzelt(etiketGirdisi);
    final b = await _db.collection('kullaniciAdlari').doc(etiket).get();
    if (!b.exists) {
      throw LoncaHatasi('@$etiket adında bir kullanıcı bulunamadı.');
    }
    await istekGonder(b.data()!['uid'] as String);
  }

  Future<void> istekGonder(String hedef) async {
    if (hedef == uid) throw const LoncaHatasi('Kendine istek gönderemezsin.');
    final uyeler = [uid, hedef]..sort();
    try {
      await _arkadasliklar.doc(ciftKimligi(uid, hedef)).set({
        'uyeler': uyeler,
        'gonderen': uid,
        'durum': 'bekliyor',
        'olusturma': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      // Belge zaten varsa "set" güncelleme sayılır ve kurallar reddeder.
      if (e.code == 'permission-denied') {
        throw const LoncaHatasi(
          'İstek gönderilemedi: zaten arkadaşsınız, bekleyen bir istek var '
          'ya da engelleme söz konusu.',
        );
      }
      rethrow;
    }
  }

  Future<void> istegiKabulEt(String id) =>
      _arkadasliklar.doc(id).update({'durum': 'kabul'});

  /// Reddetme, geri çekme ve arkadaşlıktan çıkarma.
  Future<void> arkadaslikSil(String id) => _arkadasliklar.doc(id).delete();

  // ---------- Engelleme ----------

  CollectionReference<Map<String, dynamic>> get _engellenen =>
      _kullanicilar.doc(uid).collection('engellenen');

  /// Engellediğim kişilerin uid'leri. Liste yalnızca bana görünür.
  Stream<Set<String>> engellenenler() =>
      _engellenen.snapshots().map((s) => {for (final b in s.docs) b.id});

  /// Engeller; varsa arkadaşlığı ya da bekleyen isteği de aynı anda siler.
  /// [iliskiId] yalnızca aramızda bir arkadaşlık belgesi varsa verilmeli
  /// (olmayan belgeyi silmeye kurallar izin vermez).
  Future<void> engelle(String hedef, {String? iliskiId}) {
    if (hedef == uid) throw const LoncaHatasi('Kendini engelleyemezsin.');
    final batch = _db.batch()
      ..set(_engellenen.doc(hedef), {'zaman': FieldValue.serverTimestamp()});
    if (iliskiId != null) batch.delete(_arkadasliklar.doc(iliskiId));
    return batch.commit();
  }

  Future<void> engeliKaldir(String hedef) => _engellenen.doc(hedef).delete();

  // ---------- Özel mesajlar ----------

  Stream<List<Dm>> dmler() =>
      _dmler.where('uyeler', arrayContains: uid).snapshots().map((s) {
        final liste = s.docs.map((b) => Dm.belgeden(b, uid)).toList();
        final eski = DateTime(2000);
        liste.sort(
          (a, b) => (b.sonZaman ?? eski).compareTo(a.sonZaman ?? eski),
        );
        return liste;
      });

  /// Arkadaşla özel sohbeti açar (yoksa oluşturur), kimliğini döner.
  Future<String> dmAc(String diger) async {
    final id = ciftKimligi(uid, diger);
    final ref = _dmler.doc(id);
    try {
      if ((await ref.get()).exists) return id;
    } on FirebaseException catch (e) {
      // Belge yoksa okuma kuralı "resource" bulamaz ve reddeder.
      if (e.code != 'permission-denied') rethrow;
    }
    try {
      await ref.set({
        'uyeler': [uid, diger]..sort(),
        'sonMesaj': '',
        'sonZaman': null,
        'okundu': <String, dynamic>{},
      });
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw const LoncaHatasi('Özel mesaj için önce arkadaş olmalısınız.');
      }
      rethrow;
    }
    return id;
  }

  CollectionReference<Map<String, dynamic>> _dmMesajlari(String id) =>
      _dmler.doc(id).collection('mesajlar');

  Stream<List<Mesaj>> dmMesajlari(String id, {int adet = 100}) =>
      _mesajAkisi(_dmMesajlari(id), adet);

  Future<void> dmGonder(String id, String metin, String yazarAd) {
    final onizleme = metin.length > 120
        ? '${metin.substring(0, 117)}...'
        : metin;
    return (_db.batch()
          ..set(_dmMesajlari(id).doc(), _mesajVerisi(metin, yazarAd))
          ..update(_dmler.doc(id), {
            'sonMesaj': onizleme,
            'sonZaman': FieldValue.serverTimestamp(),
            FieldPath(['okundu', uid]): FieldValue.serverTimestamp(),
          })
          ..delete(dmYazanlari(id).doc(uid)))
        .commit();
  }

  Future<void> dmOkundu(String id) => _dmler.doc(id).update({
    FieldPath(['okundu', uid]): FieldValue.serverTimestamp(),
  });

  Future<void> dmMesajSil(String id, String mid) =>
      _dmMesajlari(id).doc(mid).delete();
}

/// Kullanıcıya olduğu gibi gösterilebilecek hata.
class LoncaHatasi implements Exception {
  final String mesaj;
  const LoncaHatasi(this.mesaj);
  @override
  String toString() => mesaj;
}

/// Firebase hata kodlarını Türkçe, anlaşılır metne çevirir.
String hataMetni(Object e) {
  if (e is LoncaHatasi) return e.mesaj;
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'invalid-email':
        return 'E-posta adresi geçersiz.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'E-posta veya şifre hatalı.';
      case 'email-already-in-use':
        return 'Bu e-posta ile zaten bir hesap var.';
      case 'weak-password':
        return 'Şifre en az 6 karakter olmalı.';
      case 'too-many-requests':
        return 'Çok fazla deneme yapıldı, biraz sonra tekrar dene.';
      case 'network-request-failed':
        return 'İnternet bağlantısı yok.';
    }
    return e.message ?? 'Bir hata oluştu.';
  }
  if (e is FirebaseException) {
    if (e.code == 'permission-denied') return 'Bu işlem için yetkin yok.';
    if (e.code == 'unavailable') return 'Sunucuya ulaşılamıyor.';
    return e.message ?? 'Bir hata oluştu.';
  }
  return 'Beklenmeyen bir hata oluştu.';
}

/// Birden çok kişinin profilini canlı izler (çevrimiçi durumu, ad değişikliği).
/// Ekranlar `izle` ile ihtiyaç duydukları uid'leri bildirir.
class ProfilDeposu extends ChangeNotifier {
  final _abonelikler = <String, StreamSubscription<Profil?>>{};
  final _profiller = <String, Profil>{};

  Profil? operator [](String uid) => _profiller[uid];

  void izle(Iterable<String> uidler) {
    for (final u in uidler) {
      if (_abonelikler.containsKey(u)) continue;
      _abonelikler[u] = VeriServisi.ornek.profil(u).listen((p) {
        if (p == null) return;
        _profiller[u] = p;
        notifyListeners();
      }, onError: (_) {});
    }
  }

  @override
  void dispose() {
    for (final a in _abonelikler.values) {
      a.cancel();
    }
    super.dispose();
  }
}
