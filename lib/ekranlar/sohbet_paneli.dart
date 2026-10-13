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
  Future<void> okundu();
  Widget baslangic();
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
      m.yazar == _servis.uid || sunucu.sahip == _servis.uid;
  @override
  Future<void> okundu() => _servis.kanalOkundu(sunucu.id, kanal.id);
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
  @override
  Future<void> okundu() => _servis.dmOkundu(dmId);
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

  /// Telefonda başlıktaki menü/üye düğmeleri; geniş ekranda null.
  final VoidCallback? onMenu;
  final VoidCallback? onUyeler;

  const SohbetPaneli({
    super.key,
    required this.kaynak,
    required this.profil,
    required this.profiller,
    this.bosMetin = 'Bu sunucuda henüz kanal yok.',
    this.onMenu,
    this.onUyeler,
  });

  @override
  State<SohbetPaneli> createState() => _SohbetPaneliState();
}

class _SohbetPaneliState extends State<SohbetPaneli> {
  final _metin = TextEditingController();
  final _odak = FocusNode();
  Stream<List<Mesaj>>? _mesajlar;
  String? _isaretlenen; // okundu olarak işaretlenen en yeni mesaj

  @override
  void initState() {
    super.initState();
    _mesajlar = widget.kaynak?.mesajlar();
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
    _metin.dispose();
    _odak.dispose();
    super.dispose();
  }

  Future<void> _gonder() async {
    final metin = _metin.text.trim();
    final kaynak = widget.kaynak;
    if (metin.isEmpty || kaynak == null) return;
    _metin.clear();
    _odak.requestFocus();
    final tamam = await dene(
      context,
      () => kaynak.gonder(metin, widget.profil.ad),
    );
    // Gönderilemezse yazılanı kaybettirme.
    if (!tamam && _metin.text.isEmpty) _metin.text = metin;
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
        if (kaynak != null) _yazmaKutusu(kaynak),
      ],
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
            child: Text(
              kaynak?.baslik ?? '',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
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
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (yeniGun) _GunAyirici(tarih: m.zaman),
            _MesajSatiri(
              mesaj: m,
              ad: ad,
              devam: devam,
              onMenu: () => _mesajMenusu(m),
            ),
          ],
        );
      },
    );
  }

  Widget _yazmaKutusu(SohbetKaynagi kaynak) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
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

  const _MesajSatiri({
    required this.mesaj,
    required this.ad,
    required this.devam,
    required this.onMenu,
  });

  @override
  State<_MesajSatiri> createState() => _MesajSatiriState();
}

class _MesajSatiriState extends State<_MesajSatiri> {
  bool _uzerinde = false;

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
                    : Avatar(uid: m.yazar, ad: widget.ad),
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
                                child: Text(
                                  widget.ad,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: avatarRengi(m.yazar),
                                    fontWeight: FontWeight.w700,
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
