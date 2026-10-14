import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../servis/modeller.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import 'ortak.dart';

/// Sohbet panelinin kanal mı DM mi olduğunu bilmeden çalışması için.
abstract class SohbetKaynagi {
  /// Kaynak değişince panelin baştan kurulması için anahtar.
  String get anahtar;
  String get baslik;
  Widget get baslikSimgesi;
  String get ipucu;
  Stream<List<Mesaj>> mesajlar();
  Future<void> gonder(String metin, String yazarAd);
  Future<void> sil(String mesajId);
  bool silebilir(Mesaj m);

  /// Moderatörlere şikâyet (yalnızca sunucu kanallarında, başkasının mesajı).
  bool sikayetEdilebilir(Mesaj m);
  Future<void> sikayetEt(Mesaj m, String sebep);
  Future<void> okundu();
  Widget baslangic();

  /// Özel sohbette karşıdaki kişi; kanalda null.
  String? get karsiUid;

  /// "Yazıyor..." göstergesi: uid -> son sinyal zamanı (ben hariç).
  Stream<Map<String, DateTime>> yazanlar();
  Future<void> yaziyorum();
  Future<void> yazmayiBiraktim();
}

class KanalKaynagi implements SohbetKaynagi {
  final Sunucu sunucu;
  final Kanal kanal;

  KanalKaynagi(this.sunucu, this.kanal);

  final _servis = VeriServisi.ornek;

  @override
  String get anahtar => 'kanal/${sunucu.id}/${kanal.id}';
  @override
  String get baslik => kanal.ad;
  @override
  Widget get baslikSimgesi => const Icon(Icons.tag, color: Renk.soluk);
  @override
  String get ipucu => '#${kanal.ad} kanalına mesaj gönder';
  @override
  Stream<List<Mesaj>> mesajlar() => _servis.mesajlar(sunucu.id, kanal.id);
  @override
  Future<void> gonder(String metin, String yazarAd) =>
      _servis.mesajGonder(sunucu.id, kanal.id, metin, yazarAd);
  @override
  Future<void> sil(String mesajId) =>
      _servis.mesajSil(sunucu.id, kanal.id, mesajId);
  @override
  bool silebilir(Mesaj m) =>
      m.yazar == _servis.uid || sunucu.rol(_servis.uid) >= Rol.moderator;
  @override
  bool sikayetEdilebilir(Mesaj m) => m.yazar != _servis.uid;
  @override
  Future<void> sikayetEt(Mesaj m, String sebep) =>
      _servis.sikayetEt(sunucu.id, kanal.id, m, sebep);
  @override
  Future<void> okundu() => _servis.kanalOkundu(sunucu.id, kanal.id);
  @override
  String? get karsiUid => null;
  @override
  Stream<Map<String, DateTime>> yazanlar() =>
      _servis.yazanlar(_servis.kanalYazanlari(sunucu.id, kanal.id));
  @override
  Future<void> yaziyorum() =>
      _servis.yaziyorum(_servis.kanalYazanlari(sunucu.id, kanal.id));
  @override
  Future<void> yazmayiBiraktim() =>
      _servis.yazmayiBiraktim(_servis.kanalYazanlari(sunucu.id, kanal.id));
  @override
  Widget baslangic() => _SohbetBasi(
    simge: const Icon(Icons.tag, size: 36),
    baslik: '#${kanal.ad} kanalına hoş geldin!',
    alt: '#${kanal.ad} kanalının başlangıcı burası.',
  );
}

class DmKaynagi implements SohbetKaynagi {
  final String dmId;
  final String digerUid;
  final String digerAd;
  final bool? cevrimici;

  DmKaynagi({
    required this.dmId,
    required this.digerUid,
    required this.digerAd,
    this.cevrimici,
  });

  final _servis = VeriServisi.ornek;

  @override
  String get anahtar => 'dm/$dmId';
  @override
  String get baslik => digerAd;
  @override
  Widget get baslikSimgesi => Avatar(
    uid: digerUid,
    ad: digerAd,
    boyut: 26,
    cevrimici: cevrimici,
    kenar: Renk.sohbet,
  );
  @override
  String get ipucu => '$digerAd kişisine mesaj gönder';
  @override
  Stream<List<Mesaj>> mesajlar() => _servis.dmMesajlari(dmId);
  @override
  Future<void> gonder(String metin, String yazarAd) =>
      _servis.dmGonder(dmId, metin, yazarAd);
  @override
  Future<void> sil(String mesajId) => _servis.dmMesajSil(dmId, mesajId);
  @override
  bool silebilir(Mesaj m) => m.yazar == _servis.uid;
  // Özel mesajlarda moderatör yok; istenmeyen kişi engellenir.
  @override
  bool sikayetEdilebilir(Mesaj m) => false;
  @override
  Future<void> sikayetEt(Mesaj m, String sebep) =>
      throw UnsupportedError('DM şikâyeti yok');
  @override
  Future<void> okundu() => _servis.dmOkundu(dmId);
  @override
  String? get karsiUid => digerUid;
  @override
  Stream<Map<String, DateTime>> yazanlar() =>
      _servis.yazanlar(_servis.dmYazanlari(dmId));
  @override
  Future<void> yaziyorum() => _servis.yaziyorum(_servis.dmYazanlari(dmId));
  @override
  Future<void> yazmayiBiraktim() =>
      _servis.yazmayiBiraktim(_servis.dmYazanlari(dmId));
  @override
  Widget baslangic() => _SohbetBasi(
    simge: Avatar(uid: digerUid, ad: digerAd, boyut: 64),
    baslik: digerAd,
    alt: '$digerAd ile özel mesajlaşmanın başlangıcı burası.',
  );
}

class SohbetPaneli extends StatefulWidget {
  /// null ise (ör. sunucuda hiç kanal yoksa) boş durum gösterilir.
  final SohbetKaynagi? kaynak;
  final Profil profil;
  final ProfilDeposu profiller;
  final String bosMetin;

  /// Engellediğim kişiler: mesajları gizlenir, "yazıyor" gösterilmez.
  final Set<String> engellenenler;

  /// Telefonda başlıktaki menü/üye düğmeleri; geniş ekranda null.
  final VoidCallback? onMenu;
  final VoidCallback? onUyeler;

  /// Başlığa dokununca (ör. DM'de kişi kartı).
  final VoidCallback? onBaslik;

  /// Mesajdaki avatar ya da ada dokununca (kişi kartı için uid).
  final ValueChanged<String>? onKisi;

  const SohbetPaneli({
    super.key,
    required this.kaynak,
    required this.profil,
    required this.profiller,
    this.bosMetin = 'Bu sunucuda henüz kanal yok.',
    this.engellenenler = const {},
    this.onMenu,
    this.onUyeler,
    this.onBaslik,
    this.onKisi,
  });

  @override
  State<SohbetPaneli> createState() => _SohbetPaneliState();
}

class _SohbetPaneliState extends State<SohbetPaneli> {
  final _metin = TextEditingController();
  final _odak = FocusNode();
  Stream<List<Mesaj>>? _mesajlar;
  String? _isaretlenen; // okundu olarak işaretlenen en yeni mesaj

  /// Engellenen kişilerden olup kullanıcının yine de açtığı mesajlar.
  final _acilanlar = <String>{};

  // "Yazıyor..." göstergesi
  StreamSubscription<Map<String, DateTime>>? _yazanAboneligi;
  Map<String, DateTime> _yazanlar = const {};
  Timer? _yazanSaati;
  DateTime? _sonYaziyor; // en son ne zaman "yazıyorum" sinyali gönderdim

  /// Sinyal en çok bu aralıkla gönderilir; bu sürenin ~2 katı sessiz kalan
  /// kişi artık yazmıyor sayılır (sekme kapanınca işaret silinemeyebilir).
  static const _sinyalAraligi = Duration(seconds: 4);
  static const _yaziyorSuresi = Duration(seconds: 10);

  @override
  void initState() {
    super.initState();
    final kaynak = widget.kaynak;
    _mesajlar = kaynak?.mesajlar();
    if (kaynak != null) {
      _metin.addListener(_metinDegisti);
      _yazanAboneligi = kaynak.yazanlar().listen(
        (y) => setState(() => _yazanlar = y),
        onError: (_) {},
      );
      // Sinyali kesilenler kendiliğinden düşsün.
      _yazanSaati = Timer.periodic(const Duration(seconds: 2), (_) {
        if (_yazanlar.isNotEmpty && mounted) setState(() {});
      });
    }
    // Masaüstü/geniş ekranda sohbet açılınca doğrudan yazılabilsin;
    // telefonda klavye kendiliğinden açılmasın.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          widget.kaynak != null &&
          MediaQuery.sizeOf(context).width >= 900) {
        _odak.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _yazmayiBirak();
    _yazanAboneligi?.cancel();
    _yazanSaati?.cancel();
    _metin.dispose();
    _odak.dispose();
    super.dispose();
  }

  Future<void> _gonder() async {
    final metin = _metin.text.trim();
    final kaynak = widget.kaynak;
    if (metin.isEmpty || kaynak == null) return;
    // "Yazıyor" işaretini mesajla aynı batch siler; ayrıca silmeye gerek yok.
    _sonYaziyor = null;
    _metin.clear();
    _odak.requestFocus();
    final tamam = await dene(
      context,
      () => kaynak.gonder(metin, widget.profil.ad),
    );
    // Gönderilemezse yazılanı kaybettirme.
    if (!tamam && _metin.text.isEmpty) _metin.text = metin;
  }

  void _metinDegisti() {
    final kaynak = widget.kaynak;
    if (kaynak == null) return;
    if (_metin.text.trim().isEmpty) {
      _yazmayiBirak();
      return;
    }
    final simdi = DateTime.now();
    final son = _sonYaziyor;
    if (son == null || simdi.difference(son) >= _sinyalAraligi) {
      _sonYaziyor = simdi;
      kaynak.yaziyorum().catchError((_) {});
    }
  }

  void _yazmayiBirak() {
    if (_sonYaziyor == null) return;
    _sonYaziyor = null;
    widget.kaynak?.yazmayiBiraktim().catchError((_) {});
  }

  /// Enter gönderir, Shift+Enter alt satıra geçer.
  KeyEventResult _tus(FocusNode _, KeyEvent olay) {
    if (olay is KeyDownEvent &&
        olay.logicalKey == LogicalKeyboardKey.enter &&
        !HardwareKeyboard.instance.isShiftPressed) {
      _gonder();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Ekrandaki en yeni mesaj değiştikçe okuma işaretini ilerletir.
  void _okunduIsaretle(List<Mesaj> mesajlar) {
    final kaynak = widget.kaynak;
    if (kaynak == null || mesajlar.isEmpty) return;
    final enYeni = mesajlar.first.id;
    if (enYeni == _isaretlenen) return;
    _isaretlenen = enYeni;
    kaynak.okundu().catchError((_) {});
  }

  Future<void> _mesajMenusu(Mesaj m) async {
    final kaynak = widget.kaynak!;
    final secim = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Renk.panel,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.copy),
              title: const Text('Metni kopyala'),
              onTap: () => Navigator.pop(context, 'kopyala'),
            ),
            if (kaynak.sikayetEdilebilir(m))
              ListTile(
                leading: const Icon(Icons.flag_outlined, color: Renk.tehlike),
                title: const Text(
                  'Mesajı şikâyet et',
                  style: TextStyle(color: Renk.tehlike),
                ),
                onTap: () => Navigator.pop(context, 'sikayet'),
              ),
            if (kaynak.silebilir(m))
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Renk.tehlike),
                title: const Text(
                  'Mesajı sil',
                  style: TextStyle(color: Renk.tehlike),
                ),
                onTap: () => Navigator.pop(context, 'sil'),
              ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (secim == 'kopyala') {
      await Clipboard.setData(ClipboardData(text: m.metin));
      if (mounted) bildir(context, 'Kopyalandı.');
    } else if (secim == 'sil') {
      await dene(context, () => kaynak.sil(m.id));
    } else if (secim == 'sikayet') {
      final sebep = await metinSor(
        context,
        baslik: 'Mesajı şikâyet et',
        ipucu: 'Sebep (isteğe bağlı)',
        onay: 'Şikâyet et',
        enAz: 0,
        enCok: 300,
      );
      if (sebep == null || !mounted) return;
      if (await dene(context, () => kaynak.sikayetEt(m, sebep)) && mounted) {
        bildir(context, 'Şikâyetin sunucu moderatörlerine iletildi.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final kaynak = widget.kaynak;
    return Column(
      children: [
        _baslik(kaynak),
        const Divider(),
        Expanded(
          child: kaynak == null
              ? Center(
                  child: Text(
                    widget.bosMetin,
                    style: const TextStyle(color: Renk.soluk),
                  ),
                )
              : StreamBuilder<List<Mesaj>>(
                  stream: _mesajlar,
                  builder: (context, durum) {
                    if (durum.hasError) {
                      return Center(
                        child: Text(
                          hataMetni(durum.error!),
                          style: const TextStyle(color: Renk.soluk),
                        ),
                      );
                    }
                    if (!durum.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final mesajlar = durum.data!;
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => _okunduIsaretle(mesajlar),
                    );
                    return ListenableBuilder(
                      listenable: widget.profiller,
                      builder: (context, _) => _liste(kaynak, mesajlar),
                    );
                  },
                ),
        ),
        if (kaynak != null)
          if (kaynak.karsiUid case final k?
              when widget.engellenenler.contains(k))
            _engelliUyarisi(k)
          else ...[
            _yazmaKutusu(kaynak),
            _yaziyorSatiri(),
          ],
      ],
    );
  }

  Widget _yaziyorSatiri() {
    final simdi = DateTime.now();
    final adlar = [
      for (final MapEntry(key: uid, value: zaman) in _yazanlar.entries)
        if (simdi.difference(zaman) < _yaziyorSuresi &&
            !widget.engellenenler.contains(uid))
          widget.profiller[uid]?.ad ?? '…',
    ];
    final metin = switch (adlar) {
      [] => '',
      [final a] => '$a yazıyor…',
      [final a, final b] => '$a ve $b yazıyor…',
      _ => 'Birkaç kişi yazıyor…',
    };
    return SizedBox(
      height: 24,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            metin,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Renk.soluk,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _engelliUyarisi(String uid) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      decoration: BoxDecoration(
        color: Renk.yuzey,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.block, color: Renk.soluk, size: 20),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Bu kullanıcıyı engelledin. Mesaj gönderemezsin.',
              style: TextStyle(color: Renk.soluk),
            ),
          ),
          TextButton(
            onPressed: () =>
                dene(context, () => VeriServisi.ornek.engeliKaldir(uid)),
            child: const Text('Engeli kaldır'),
          ),
        ],
      ),
    );
  }

  Widget _baslik(SohbetKaynagi? kaynak) {
    return SizedBox(
      height: 52,
      child: Row(
        children: [
          const SizedBox(width: 8),
          if (widget.onMenu != null)
            IconButton(
              tooltip: 'Menü',
              icon: const Icon(Icons.menu),
              onPressed: widget.onMenu,
            )
          else
            const SizedBox(width: 8),
          if (kaynak != null) ...[
            kaynak.baslikSimgesi,
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: InkWell(
                onTap: widget.onBaslik,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  child: Text(
                    kaynak?.baslik ?? '',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (widget.onUyeler != null)
            IconButton(
              tooltip: 'Üyeler',
              icon: const Icon(Icons.people_alt_outlined),
              onPressed: widget.onUyeler,
            ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }

  Widget _liste(SohbetKaynagi kaynak, List<Mesaj> mesajlar) {
    if (mesajlar.isEmpty) {
      return Align(
        alignment: Alignment.bottomLeft,
        child: SingleChildScrollView(child: kaynak.baslangic()),
      );
    }
    // Liste ters çevrili: en yeni mesaj en altta (index 0).
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.only(bottom: 12),
      itemCount: mesajlar.length + 1,
      itemBuilder: (context, i) {
        if (i == mesajlar.length) return kaynak.baslangic();
        final m = mesajlar[i];
        final onceki = i + 1 < mesajlar.length ? mesajlar[i + 1] : null;
        final yeniGun = onceki == null || !_ayniGun(onceki.zaman, m.zaman);
        // Aynı kişinin 5 dk içindeki ardışık mesajları tek blokta toplanır.
        final devam =
            !yeniGun &&
            onceki.yazar == m.yazar &&
            m.zaman.difference(onceki.zaman).inMinutes < 5;
        final ad = widget.profiller[m.yazar]?.ad ?? m.yazarAd;
        final gizli =
            widget.engellenenler.contains(m.yazar) &&
            !_acilanlar.contains(m.id);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (yeniGun) _GunAyirici(tarih: m.zaman),
            if (gizli)
              _EngelliMesaj(
                onGoster: () => setState(() => _acilanlar.add(m.id)),
              )
            else
              _MesajSatiri(
                mesaj: m,
                ad: ad,
                devam: devam,
                onMenu: () => _mesajMenusu(m),
                onKisi: widget.onKisi == null
                    ? null
                    : () => widget.onKisi!(m.yazar),
              ),
          ],
        );
      },
    );
  }

  Widget _yazmaKutusu(SohbetKaynagi kaynak) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        decoration: BoxDecoration(
          color: Renk.yuzey,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Focus(
                onKeyEvent: _tus,
                child: TextField(
                  controller: _metin,
                  focusNode: _odak,
                  minLines: 1,
                  maxLines: 6,
                  maxLength: 2000,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  decoration: InputDecoration(
                    hintText: kaynak.ipucu,
                    counterText: '',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Gönder',
              color: Renk.vurguAcik,
              icon: const Icon(Icons.send_rounded),
              onPressed: _gonder,
            ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}

bool _ayniGun(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _ikiHane(int n) => n.toString().padLeft(2, '0');

String _saat(DateTime t) => '${_ikiHane(t.hour)}:${_ikiHane(t.minute)}';

const _aylar = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];

String _zamanEtiketi(DateTime t) {
  final simdi = DateTime.now();
  if (_ayniGun(t, simdi)) return 'Bugün ${_saat(t)}';
  if (_ayniGun(t, simdi.subtract(const Duration(days: 1)))) {
    return 'Dün ${_saat(t)}';
  }
  return '${_ikiHane(t.day)}.${_ikiHane(t.month)}.${t.year} ${_saat(t)}';
}

class _GunAyirici extends StatelessWidget {
  final DateTime tarih;

  const _GunAyirici({required this.tarih});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              '${tarih.day} ${_aylar[tarih.month - 1]} ${tarih.year}',
              style: const TextStyle(
                color: Renk.soluk,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }
}

class _MesajSatiri extends StatefulWidget {
  final Mesaj mesaj;
  final String ad;
  final bool devam;
  final VoidCallback onMenu;
  final VoidCallback? onKisi;

  const _MesajSatiri({
    required this.mesaj,
    required this.ad,
    required this.devam,
    required this.onMenu,
    this.onKisi,
  });

  @override
  State<_MesajSatiri> createState() => _MesajSatiriState();
}

class _MesajSatiriState extends State<_MesajSatiri> {
  bool _uzerinde = false;

  Widget _tiklanir(Widget w) {
    final onKisi = widget.onKisi;
    if (onKisi == null) return w;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(onTap: onKisi, child: w),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.mesaj;
    final metin = SelectableText(
      m.metin,
      style: const TextStyle(fontSize: 15, height: 1.4),
    );
    return MouseRegion(
      onEnter: (_) => setState(() => _uzerinde = true),
      onExit: (_) => setState(() => _uzerinde = false),
      child: GestureDetector(
        onLongPress: widget.onMenu,
        onSecondaryTap: widget.onMenu,
        child: Container(
          color: _uzerinde ? Colors.black.withValues(alpha: 0.12) : null,
          padding: EdgeInsets.fromLTRB(16, widget.devam ? 2 : 12, 8, 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 40,
                child: widget.devam
                    ? (_uzerinde
                          ? Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                _saat(m.zaman),
                                style: const TextStyle(
                                  color: Renk.soluk,
                                  fontSize: 10,
                                ),
                              ),
                            )
                          : null)
                    : _tiklanir(Avatar(uid: m.yazar, ad: widget.ad)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: widget.devam
                    ? metin
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Flexible(
                                child: _tiklanir(
                                  Text(
                                    widget.ad,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: avatarRengi(m.yazar),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _zamanEtiketi(m.zaman),
                                style: const TextStyle(
                                  color: Renk.soluk,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          metin,
                        ],
                      ),
              ),
              // Masaüstünde fareyle üzerine gelince menü düğmesi.
              SizedBox(
                width: 32,
                child: _uzerinde
                    ? IconButton(
                        tooltip: 'Diğer',
                        iconSize: 18,
                        visualDensity: VisualDensity.compact,
                        color: Renk.soluk,
                        icon: const Icon(Icons.more_horiz),
                        onPressed: widget.onMenu,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Engellenen kişinin mesajı yerine gösterilen tek satır.
class _EngelliMesaj extends StatelessWidget {
  final VoidCallback onGoster;

  const _EngelliMesaj({required this.onGoster});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(70, 4, 16, 4),
      child: Row(
        children: [
          const Icon(Icons.block, size: 14, color: Renk.soluk),
          const SizedBox(width: 6),
          const Flexible(
            child: Text(
              'Engellediğin bir kullanıcının mesajı',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Renk.soluk, fontSize: 13),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              textStyle: const TextStyle(fontSize: 13),
            ),
            onPressed: onGoster,
            child: const Text('Göster'),
          ),
        ],
      ),
    );
  }
}

class _SohbetBasi extends StatelessWidget {
  final Widget simge;
  final String baslik;
  final String alt;

  const _SohbetBasi({
    required this.simge,
    required this.baslik,
    required this.alt,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Renk.yuzey,
              shape: BoxShape.circle,
            ),
            child: simge,
          ),
          const SizedBox(height: 12),
          Text(
            baslik,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(alt, style: const TextStyle(color: Renk.soluk)),
        ],
      ),
    );
  }
}
