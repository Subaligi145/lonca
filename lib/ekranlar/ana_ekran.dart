import 'dart:async';

import 'package:flutter/material.dart';

import '../servis/modeller.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import 'ana_sayfa.dart';
import 'kisi_karti.dart';
import 'ortak.dart';
import 'paneller.dart';
import 'profil_kurulum.dart';
import 'sohbet_paneli.dart';

/// Discord benzeri ana düzen:
/// geniş ekranda  [sunucular | kanallar/DM'ler | sohbet | üyeler],
/// telefonda sohbet tam ekran, sol liste soldan, üyeler sağdan açılır.
class AnaEkran extends StatefulWidget {
  const AnaEkran({super.key});

  @override
  State<AnaEkran> createState() => _AnaEkranState();
}

class _AnaEkranState extends State<AnaEkran> {
  final _servis = VeriServisi.ornek;
  final _iskelet = GlobalKey<ScaffoldState>();
  final _depo = ProfilDeposu();
  final _abonelikler = <StreamSubscription<Object?>>[];

  // Canlı veriler
  Profil? _profil;
  bool _profilGeldi = false;
  List<Sunucu>? _sunucular;
  List<Arkadaslik> _arkadasliklar = const [];
  List<Dm> _dmler = const [];
  Map<String, DateTime> _okunan = const {};
  Set<String> _engellenen = const {};

  // Seçili sunucunun kanalları
  String? _kanalSunucusu;
  StreamSubscription<List<Kanal>>? _kanalAboneligi;
  List<Kanal>? _kanallar;

  // Seçili sunucunun açık şikâyetleri (yalnızca moderatör+ izler)
  String? _sikayetSunucusu;
  StreamSubscription<List<Sikayet>>? _sikayetAboneligi;
  int _sikayetSayisi = 0;

  // Seçim
  bool _anaSayfa = false;
  String? _seciliSunucu;
  final _seciliKanallar = <String, String>{}; // sunucuId -> kanalId
  String? _seciliDm;

  Timer? _saat;
  int _tik = 0;
  late final AppLifecycleListener _yasam;

  @override
  void initState() {
    super.initState();
    void dinle<T>(Stream<T> akis, void Function(T) f) {
      _abonelikler.add(
        akis.listen(
          (v) => setState(() => f(v)),
          onError: (Object e) {
            debugPrint('Akış hatası: $e');
          },
        ),
      );
    }

    dinle(_servis.profilim(), (p) {
      _profil = p;
      _profilGeldi = true;
    });
    dinle(_servis.sunucularim(), (s) => _sunucular = s);
    dinle(_servis.arkadasliklar(), (a) => _arkadasliklar = a);
    dinle(_servis.dmler(), (d) => _dmler = d);
    dinle(_servis.okunanlar(), (o) => _okunan = o);
    dinle(_servis.engellenenler(), (e) => _engellenen = e);
    _depo.addListener(_yenile);

    // Her dakika: çevrimiçi göstergelerini tazele; iki dakikada bir nabız.
    _nabiz();
    _saat = Timer.periodic(const Duration(minutes: 1), (_) {
      if (++_tik % 2 == 0) _nabiz();
      _yenile();
    });
    _yasam = AppLifecycleListener(onResume: _nabiz);
  }

  void _yenile() {
    if (mounted) setState(() {});
  }

  void _nabiz() {
    // Profil henüz yoksa güncelleme reddedilir; sessizce geç.
    _servis.nabiz().catchError((_) {});
  }

  @override
  void dispose() {
    for (final a in _abonelikler) {
      a.cancel();
    }
    _kanalAboneligi?.cancel();
    _sikayetAboneligi?.cancel();
    _saat?.cancel();
    _yasam.dispose();
    _depo
      ..removeListener(_yenile)
      ..dispose();
    super.dispose();
  }

  void _kanallariIzle(String sid) {
    if (_kanalSunucusu == sid) return;
    _kanalSunucusu = sid;
    _kanallar = null;
    _kanalAboneligi?.cancel();
    _kanalAboneligi = _servis
        .kanallar(sid)
        .listen((k) => setState(() => _kanallar = k), onError: (_) {});
  }

  /// [sid] null ise (sunucu yok ya da yetkim yok) izleme bırakılır.
  void _sikayetleriIzle(String? sid) {
    if (_sikayetSunucusu == sid) return;
    _sikayetSunucusu = sid;
    _sikayetSayisi = 0;
    _sikayetAboneligi?.cancel();
    _sikayetAboneligi = sid == null
        ? null
        : _servis
              .sikayetler(sid)
              .listen(
                (l) => setState(() => _sikayetSayisi = l.length),
                onError: (_) {},
              );
  }

  // ---------- Seçim ----------

  void _cekmeceyiKapat() {
    if (_iskelet.currentState?.isDrawerOpen ?? false) Navigator.pop(context);
  }

  void _sunucuSec(String sid) => setState(() {
    _anaSayfa = false;
    _seciliSunucu = sid;
  });

  void _anaSayfayaGec() => setState(() => _anaSayfa = true);

  void _kanalSec(String sid, String kid) {
    setState(() => _seciliKanallar[sid] = kid);
    _cekmeceyiKapat();
  }

  void _dmSec(String? id) {
    setState(() => _seciliDm = id);
    _cekmeceyiKapat();
  }

  Future<void> _mesajAt(String uid) async {
    try {
      final id = await _servis.dmAc(uid);
      if (!mounted) return;
      setState(() {
        _anaSayfa = true;
        _seciliDm = id;
      });
      _cekmeceyiKapat();
    } catch (e) {
      if (mounted) bildir(context, hataMetni(e), hata: true);
    }
  }

  Future<void> _sunucuEkle() async {
    final sid = await sunucuEkle(context);
    if (sid != null) _sunucuSec(sid);
  }

  /// [sunucu] verilirse kartta rol ve yönetim düğmeleri de çıkar.
  void _kisiGoster(Profil p, {Sunucu? sunucu}) {
    Arkadaslik? iliski;
    for (final a in _arkadasliklar) {
      if (a.diger == p.uid) iliski = a;
    }
    kisiKartiGoster(
      context,
      profil: p,
      iliski: iliski,
      engelli: _engellenen.contains(p.uid),
      onMesaj: _mesajAt,
      sunucu: sunucu,
    );
  }

  /// Bir sunucunun okunmamış kanalları (okuma işaretlerine göre).
  Set<String> _okunmamisKanallar(Sunucu s) => s.okunmamisKanallar(
    _okunan,
    (kid) => VeriServisi.kanalAnahtari(s.id, kid),
  );

  // ---------- Çizim ----------

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: _servis.kayitSuruyor,
      builder: (context, kayit, _) {
        final profil = _profil;
        if (kayit || !_profilGeldi) return _yukleniyor();
        if (profil == null || profil.etiket == null) {
          return ProfilKurulum(mevcut: profil);
        }
        return _duzen(profil);
      },
    );
  }

  Widget _yukleniyor() => const Scaffold(
    backgroundColor: Renk.zemin,
    body: Center(child: CircularProgressIndicator()),
  );

  Widget _duzen(Profil profil) {
    final sunucular = _sunucular;
    if (sunucular == null) return _yukleniyor();
    final ben = _servis.uid;

    // Hangi sunucu seçili? Seçili olan silindiyse/ayrıldıysak ilkine düş.
    Sunucu? aktif;
    if (!_anaSayfa) {
      for (final s in sunucular) {
        if (s.id == _seciliSunucu) aktif = s;
      }
      aktif ??= sunucular.isEmpty ? null : sunucular.first;
    }

    // İzlenecek profiller: üyeler + arkadaşlar + DM karşıları.
    _depo.izle([
      ben,
      ...?aktif?.uyeler,
      for (final a in _arkadasliklar) a.diger,
      for (final d in _dmler) d.diger,
      ..._engellenen,
    ]);

    final gelenIstek = _arkadasliklar.where((a) => a.gelenIstek(ben)).length;
    final okunmamisDm = _dmler
        .where(
          (d) =>
              d.okunmamis(ben) &&
              !_engellenen.contains(d.diger) &&
              !(aktif == null && d.id == _seciliDm),
        )
        .length;
    // Seçili sunucunun noktası gösterilmez; okunmamışlar kanal listesinde.
    final okunmamisSunucular = {
      for (final s in sunucular)
        if (s.id != aktif?.id && _okunmamisKanallar(s).isNotEmpty) s.id,
    };

    final rayi = SunucuRayi(
      sunucular: sunucular,
      seciliId: aktif?.id,
      onSec: _sunucuSec,
      onAna: _anaSayfayaGec,
      onEkle: _sunucuEkle,
      anaRozet: gelenIstek + okunmamisDm,
      okunmamis: okunmamisSunucular,
    );

    return LayoutBuilder(
      builder: (context, olcu) {
        final genis = olcu.maxWidth >= 900;
        final uyeSabit = olcu.maxWidth >= 1250;
        final VoidCallback? menu = genis
            ? null
            : () => _iskelet.currentState?.openDrawer();

        final Widget solPanel;
        final Widget orta;
        Widget? uyePaneli;

        _sikayetleriIzle(
          aktif != null && aktif.rol(ben) >= Rol.moderator ? aktif.id : null,
        );

        if (aktif == null) {
          // Ana sayfa: arkadaşlar + özel mesajlar
          solPanel = AnaPaneli(
            profil: profil,
            dmler: _dmler,
            profiller: _depo,
            seciliDm: _seciliDm,
            bekleyenIstek: gelenIstek,
            onArkadaslar: () => _dmSec(null),
            onDm: _dmSec,
          );
          final dmId = _seciliDm;
          if (dmId == null) {
            orta = ArkadaslarEkrani(
              arkadasliklar: _arkadasliklar,
              engellenenler: _engellenen,
              profiller: _depo,
              onMesaj: _mesajAt,
              onSunucuEkle: _sunucuEkle,
              sunucuYok: sunucular.isEmpty,
              onMenu: menu,
            );
          } else {
            final diger = dmId
                .split('_')
                .firstWhere((u) => u != ben, orElse: () => ben);
            final p = _depo[diger];
            final kaynak = DmKaynagi(
              dmId: dmId,
              digerUid: diger,
              digerAd: p?.ad ?? '…',
              cevrimici: p?.cevrimici,
            );
            orta = SohbetPaneli(
              key: ValueKey(kaynak.anahtar),
              kaynak: kaynak,
              profil: profil,
              profiller: _depo,
              engellenenler: _engellenen,
              onMenu: menu,
              onBaslik: p == null ? null : () => _kisiGoster(p),
              onKisi: (uid) {
                if (_depo[uid] case final k?) _kisiGoster(k);
              },
            );
          }
        } else {
          final sunucu = aktif;
          _kanallariIzle(sunucu.id);
          final kanallar = _kanallar ?? const <Kanal>[];
          Kanal? kanal;
          for (final k in kanallar) {
            if (k.id == _seciliKanallar[sunucu.id]) kanal = k;
          }
          kanal ??= kanallar.isEmpty ? null : kanallar.first;

          final okunmamis = _okunmamisKanallar(sunucu)..remove(kanal?.id);

          solPanel = KanalPaneli(
            sunucu: sunucu,
            kanallar: kanallar,
            seciliKanalId: kanal?.id,
            profil: profil,
            profiller: _depo,
            okunmamis: okunmamis,
            sikayetSayisi: _sikayetSayisi,
            onKanalSec: (kid) => _kanalSec(sunucu.id, kid),
          );
          final kaynak = kanal == null ? null : KanalKaynagi(sunucu, kanal);
          orta = SohbetPaneli(
            key: ValueKey(kaynak?.anahtar ?? 'bos/${sunucu.id}'),
            kaynak: _kanallar == null ? null : kaynak,
            bosMetin: _kanallar == null ? '' : 'Bu sunucuda henüz kanal yok.',
            profil: profil,
            profiller: _depo,
            engellenenler: _engellenen,
            onMenu: menu,
            onUyeler: uyeSabit
                ? null
                : () => _iskelet.currentState?.openEndDrawer(),
            onKisi: (uid) {
              if (_depo[uid] case final k?) _kisiGoster(k, sunucu: sunucu);
            },
          );
          uyePaneli = UyePaneli(
            sunucu: sunucu,
            profiller: _depo,
            onKisi: (p) => _kisiGoster(p, sunucu: sunucu),
          );
        }

        return Scaffold(
          key: _iskelet,
          backgroundColor: Renk.sohbet,
          drawer: genis
              ? null
              : Drawer(
                  width: 72 + 260,
                  backgroundColor: Renk.panel,
                  shape: const RoundedRectangleBorder(),
                  child: SafeArea(
                    child: Row(
                      children: [
                        rayi,
                        Expanded(child: solPanel),
                      ],
                    ),
                  ),
                ),
          endDrawer: uyeSabit || uyePaneli == null
              ? null
              : Drawer(
                  width: 260,
                  backgroundColor: Renk.panel,
                  shape: const RoundedRectangleBorder(),
                  child: SafeArea(child: uyePaneli),
                ),
          body: SafeArea(
            child: Row(
              children: [
                if (genis) ...[rayi, SizedBox(width: 250, child: solPanel)],
                Expanded(child: orta),
                if (uyeSabit && uyePaneli != null)
                  SizedBox(width: 240, child: uyePaneli),
              ],
            ),
          ),
        );
      },
    );
  }
}
