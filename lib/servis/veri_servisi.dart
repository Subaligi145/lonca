import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'modeller.dart';

/// Firestore ile konuşan tek yer. Ekranlar doğrudan Firestore'a dokunmaz.
class VeriServisi {
  VeriServisi._();
  static final ornek = VeriServisi._();

  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String get uid => _auth.currentUser!.uid;

  CollectionReference<Map<String, dynamic>> get _sunucular =>
      _db.collection('sunucular');

  CollectionReference<Map<String, dynamic>> _kanallar(String sid) =>
      _sunucular.doc(sid).collection('kanallar');

  CollectionReference<Map<String, dynamic>> _mesajlar(String sid, String kid) =>
      _kanallar(sid).doc(kid).collection('mesajlar');

  // ---------- Hesap ----------

  Future<void> kayitOl(String eposta, String sifre, String ad) async {
    final sonuc = await _auth.createUserWithEmailAndPassword(
      email: eposta,
      password: sifre,
    );
    await _db.collection('kullanicilar').doc(sonuc.user!.uid).set({
      'ad': ad,
      'olusturma': FieldValue.serverTimestamp(),
    });
  }

  Future<void> girisYap(String eposta, String sifre) =>
      _auth.signInWithEmailAndPassword(email: eposta, password: sifre);

  Future<void> sifreSifirla(String eposta) =>
      _auth.sendPasswordResetEmail(email: eposta);

  Future<void> cikisYap() => _auth.signOut();

  Stream<Profil> profilim() => _db
      .collection('kullanicilar')
      .doc(uid)
      .snapshots()
      .where((b) => b.exists)
      .map(Profil.belgeden);

  Future<void> adDegistir(String ad) =>
      _db.collection('kullanicilar').doc(uid).update({'ad': ad});

  /// Üye listesindeki profilleri getirir (Firestore "in" sorgusu 30'luk parçalar).
  Future<Map<String, Profil>> profiller(List<String> uidler) async {
    final sonuc = <String, Profil>{};
    for (var i = 0; i < uidler.length; i += 30) {
      final parca = uidler.sublist(i, min(i + 30, uidler.length));
      final s = await _db
          .collection('kullanicilar')
          .where(FieldPath.documentId, whereIn: parca)
          .get();
      for (final b in s.docs) {
        sonuc[b.id] = Profil.belgeden(b);
      }
    }
    return sonuc;
  }

  // ---------- Sunucular ----------

  Stream<List<Sunucu>> sunucularim() => _sunucular
      .where('uyeler', arrayContains: uid)
      .snapshots()
      .map((s) {
        final liste = s.docs.map(Sunucu.belgeden).toList();
        liste.sort((a, b) => a.ad.toLowerCase().compareTo(b.ad.toLowerCase()));
        return liste;
      });

  Stream<Sunucu?> sunucu(String sid) => _sunucular
      .doc(sid)
      .snapshots()
      .map((b) => b.exists ? Sunucu.belgeden(b) : null)
      // Sunucudan çıkınca okuma izni kalkar; hatayı "yok" say.
      .handleError((_) {});

  static const _kodHarfleri = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  String _yeniKod() {
    final r = Random.secure();
    return List.generate(8, (_) => _kodHarfleri[r.nextInt(_kodHarfleri.length)])
        .join();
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
    if (kod.length != 8) throw const LoncaHatasi('Davet kodu 8 karakter olmalı.');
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
      final b = await _sunucular.doc(sid).get();
      if (!b.exists) throw const LoncaHatasi('Sunucu artık yok.');
    }
    return sid;
  }

  Future<void> sunucuAdiDegistir(String sid, String ad) =>
      _sunucular.doc(sid).update({'ad': ad});

  Future<void> sunucudanAyril(String sid) => _sunucular.doc(sid).update({
        'uyeler': FieldValue.arrayRemove([uid]),
      });

  /// Sahibin sunucuyu silmesi: kanallar, davet ve sunucu belgesi gider.
  Future<void> sunucuSil(Sunucu s) async {
    final kanallar = await _kanallar(s.id).get();
    final batch = _db.batch();
    for (final k in kanallar.docs) {
      batch.delete(k.reference);
    }
    batch
      ..delete(_db.collection('davetler').doc(s.davetKodu))
      ..delete(_sunucular.doc(s.id));
    await batch.commit();
  }

  // ---------- Kanallar ----------

  Stream<List<Kanal>> kanallar(String sid) =>
      _kanallar(sid).orderBy('sira').snapshots().map(
            (s) => s.docs.map(Kanal.belgeden).toList(),
          );

  Future<void> kanalOlustur(String sid, String ad, int sira) =>
      _kanallar(sid).add({
        'ad': ad,
        'sira': sira,
        'olusturma': FieldValue.serverTimestamp(),
      });

  Future<void> kanalSil(String sid, String kid) =>
      _kanallar(sid).doc(kid).delete();

  /// Kanal adlarını Discord gibi küçük harf ve tireli yapar: "Oyun Sohbet" -> "oyun-sohbet".
  static String kanalAdiDuzelt(String ad) => ad
      .trim()
      .replaceAll('I', 'ı')
      .replaceAll('İ', 'i')
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), '-')
      .replaceAll(RegExp(r'[^a-z0-9çğıöşü\-_]'), '');

  // ---------- Mesajlar ----------

  Stream<List<Mesaj>> mesajlar(String sid, String kid, {int adet = 100}) =>
      _mesajlar(sid, kid)
          .orderBy('zaman', descending: true)
          .limit(adet)
          .snapshots()
          .map((s) => s.docs.map(Mesaj.belgeden).toList());

  Future<void> mesajGonder(
    String sid,
    String kid,
    String metin,
    String yazarAd,
  ) =>
      _mesajlar(sid, kid).add({
        'yazar': uid,
        'yazarAd': yazarAd,
        'metin': metin,
        'zaman': FieldValue.serverTimestamp(),
      });

  Future<void> mesajSil(String sid, String kid, String mid) =>
      _mesajlar(sid, kid).doc(mid).delete();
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
