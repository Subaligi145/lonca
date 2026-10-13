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

  test('paneller derlenir', () {
    expect(SunucuRayi, isNotNull);
  });
}
