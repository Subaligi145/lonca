import 'package:flutter_test/flutter_test.dart';
import 'package:lonca/ekranlar/paneller.dart';
import 'package:lonca/servis/modeller.dart';
import 'package:lonca/servis/veri_servisi.dart';

void main() {
  test('kanal adı Discord biçimine çevrilir', () {
    expect(VeriServisi.kanalAdiDuzelt('  Oyun Sohbet '), 'oyun-sohbet');
    expect(VeriServisi.kanalAdiDuzelt('DUYURULAR!'), 'duyurular');
    expect(VeriServisi.kanalAdiDuzelt('İstek Şarkı'), 'istek-şarkı');
  });

  test('sunucu kısaltması ilk iki kelimeden oluşur', () {
    const s = Sunucu(
      id: 'x',
      ad: 'gece baskını ekibi',
      sahip: 'u',
      davetKodu: 'ABCDEFGH',
      uyeler: ['u'],
    );
    expect(s.kisaltma, 'GB');
  });

  test('okunmamış kanallar okuma işaretine göre bulunur', () {
    final t = DateTime(2026, 10, 13, 20);
    final s = Sunucu(
      id: 's',
      ad: 'x',
      sahip: 'u',
      davetKodu: 'ABCDEFGH',
      uyeler: const ['u'],
      kanalSon: {'okundu': t, 'yeni': t, 'hic': t, 'ayni': t},
    );
    final okunan = {
      's_okundu': t.add(const Duration(seconds: 1)),
      's_yeni': t.subtract(const Duration(seconds: 1)),
      's_ayni': t,
    };
    expect(s.okunmamisKanallar(okunan, (k) => 's_$k'), {'yeni', 'hic'});
  });

  test('roller rütbeye göre sıralanır', () {
    const s = Sunucu(
      id: 's',
      ad: 'x',
      sahip: 'sahip',
      davetKodu: 'ABCDEFGH',
      uyeler: ['sahip', 'yon', 'mod', 'uye'],
      roller: {'yon': 'yonetici', 'mod': 'moderator', 'uye': 'bilinmeyen'},
    );
    expect(s.rol('sahip'), Rol.sahip);
    expect(s.rol('yon'), Rol.yonetici);
    expect(s.rol('mod'), Rol.moderator);
    expect(s.rol('uye'), Rol.uye);
    expect(s.ustunMu('mod', 'uye'), isTrue);
    expect(s.ustunMu('mod', 'yon'), isFalse);
    expect(s.ustunMu('yon', 'yon'), isFalse);
    expect(s.ustunMu('yon', 'sahip'), isFalse);
  });

  test('paneller derlenir', () {
    expect(SunucuRayi, isNotNull);
  });
}
