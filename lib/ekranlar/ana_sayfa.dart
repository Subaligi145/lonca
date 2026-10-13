import 'package:flutter/material.dart';

import '../servis/modeller.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import 'ortak.dart';
import 'paneller.dart';

// ---------------------------------------------------------------------------
// Ana sayfanın sol paneli: "Arkadaşlar" + özel mesaj listesi
// ---------------------------------------------------------------------------

class AnaPaneli extends StatelessWidget {
  final Profil profil;
  final List<Dm> dmler;
  final ProfilDeposu profiller;

  /// null = Arkadaşlar ekranı seçili.
  final String? seciliDm;
  final int bekleyenIstek;
  final VoidCallback onArkadaslar;
  final ValueChanged<String> onDm;

  const AnaPaneli({
    super.key,
    required this.profil,
    required this.dmler,
    required this.profiller,
    required this.seciliDm,
    required this.bekleyenIstek,
    required this.onArkadaslar,
    required this.onDm,
  });

  @override
  Widget build(BuildContext context) {
    final ben = VeriServisi.ornek.uid;
    // Hiç mesajlaşılmamış (yeni açılmış) sohbetler de listede kalsın
    // ama seçili değilse en alta düşsün.
    final liste = dmler
        .where((d) => d.sonZaman != null || d.id == seciliDm)
        .toList();
    return ColoredBox(
      color: Renk.panel,
      child: Column(
        children: [
          const SizedBox(
            height: 52,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Text(
                    'Ana sayfa',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ],
              ),
            ),
          ),
          const Divider(),
          Expanded(
            child: ListenableBuilder(
              listenable: profiller,
              builder: (context, _) => ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 12,
                ),
                children: [
                  _Satir(
                    secili: seciliDm == null,
                    onTap: onArkadaslar,
                    simge: const Icon(Icons.people_alt, color: Renk.yazi),
                    baslik: 'Arkadaşlar',
                    son: bekleyenIstek > 0 ? Rozet(sayi: bekleyenIstek) : null,
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(8, 16, 8, 6),
                    child: Text(
                      'ÖZEL MESAJLAR',
                      style: TextStyle(
                        color: Renk.soluk,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  if (liste.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        'Bir arkadaşına mesaj gönderdiğinde burada görünür.',
                        style: TextStyle(color: Renk.soluk, fontSize: 13),
                      ),
                    ),
                  for (final d in liste) _dmSatiri(d, ben),
                ],
              ),
            ),
          ),
          KullaniciCubugu(profil: profil),
        ],
      ),
    );
  }

  Widget _dmSatiri(Dm d, String ben) {
    final p = profiller[d.diger];
    final ad = p?.ad ?? '…';
    final okunmamis = d.okunmamis(ben) && d.id != seciliDm;
    return _Satir(
      secili: d.id == seciliDm,
      onTap: () => onDm(d.id),
      simge: Avatar(uid: d.diger, ad: ad, boyut: 34, cevrimici: p?.cevrimici),
      baslik: ad,
      kalin: okunmamis,
      alt: (d.sonMesaj ?? '').isEmpty ? null : d.sonMesaj,
      son: okunmamis
          ? Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: Renk.tehlike,
                shape: BoxShape.circle,
              ),
            )
          : null,
    );
  }
}

class _Satir extends StatelessWidget {
  final bool secili;
  final VoidCallback onTap;
  final Widget simge;
  final String baslik;
  final String? alt;
  final Widget? son;
  final bool kalin;

  const _Satir({
    required this.secili,
    required this.onTap,
    required this.simge,
    required this.baslik,
    this.alt,
    this.son,
    this.kalin = false,
  });

  @override
  Widget build(BuildContext context) {
    final parlak = secili || kalin;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: secili ? Renk.yuzey : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          hoverColor: Renk.yuzey.withValues(alpha: 0.6),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: [
                SizedBox(width: 34, height: 34, child: Center(child: simge)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        baslik,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: parlak ? Renk.yazi : Renk.soluk,
                          fontWeight: parlak
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      if (alt != null)
                        Text(
                          alt!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: kalin ? Renk.yazi : Renk.soluk,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                ?son,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Arkadaşlar ekranı
// ---------------------------------------------------------------------------

enum _Sekme { cevrimici, tumu, bekleyen, engellenen, ekle }

class ArkadaslarEkrani extends StatefulWidget {
  final List<Arkadaslik> arkadasliklar;
  final Set<String> engellenenler;
  final ProfilDeposu profiller;
  final ValueChanged<String> onMesaj;
  final VoidCallback onSunucuEkle;
  final bool sunucuYok;
  final VoidCallback? onMenu;

  const ArkadaslarEkrani({
    super.key,
    required this.arkadasliklar,
    this.engellenenler = const {},
    required this.profiller,
    required this.onMesaj,
    required this.onSunucuEkle,
    required this.sunucuYok,
    this.onMenu,
  });

  @override
  State<ArkadaslarEkrani> createState() => _ArkadaslarEkraniState();
}

class _ArkadaslarEkraniState extends State<ArkadaslarEkrani> {
  _Sekme _sekme = _Sekme.cevrimici;
  final _etiket = TextEditingController();
  bool _gonderiliyor = false;
  String? _ekleSonuc;
  bool _ekleHata = false;

  @override
  void dispose() {
    _etiket.dispose();
    super.dispose();
  }

  Future<void> _istekGonder() async {
    final etiket = VeriServisi.etiketDuzelt(_etiket.text);
    if (etiket.isEmpty) return;
    setState(() {
      _gonderiliyor = true;
      _ekleSonuc = null;
    });
    try {
      await VeriServisi.ornek.arkadasEkle(etiket);
      _etiket.clear();
      _ekleSonuc = '@$etiket kişisine arkadaşlık isteği gönderildi.';
      _ekleHata = false;
    } catch (e) {
      _ekleSonuc = hataMetni(e);
      _ekleHata = true;
    }
    if (mounted) setState(() => _gonderiliyor = false);
  }

  @override
  Widget build(BuildContext context) {
    final ben = VeriServisi.ornek.uid;
    final bekleyen = widget.arkadasliklar.where((a) => !a.kabul).toList();
    final gelenSayisi = bekleyen.where((a) => a.gelenIstek(ben)).length;
    return Column(
      children: [
        SizedBox(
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
              const Icon(Icons.people_alt, color: Renk.soluk),
              const SizedBox(width: 8),
              const Text(
                'Arkadaşlar',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _sekmeDugmesi(_Sekme.cevrimici, 'Çevrimiçi'),
                      _sekmeDugmesi(_Sekme.tumu, 'Tümü'),
                      _sekmeDugmesi(
                        _Sekme.bekleyen,
                        'Bekleyen',
                        rozet: gelenSayisi,
                      ),
                      _sekmeDugmesi(_Sekme.engellenen, 'Engellenen'),
                      _sekmeDugmesi(_Sekme.ekle, 'Arkadaş ekle', vurgulu: true),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(),
        Expanded(
          child: ListenableBuilder(
            listenable: widget.profiller,
            builder: (context, _) => _icerik(ben, bekleyen),
          ),
        ),
      ],
    );
  }

  Widget _sekmeDugmesi(
    _Sekme s,
    String metin, {
    int rozet = 0,
    bool vurgulu = false,
  }) {
    final secili = _sekme == s;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: TextButton(
        style: TextButton.styleFrom(
          backgroundColor: vurgulu
              ? (secili
                    ? Colors.transparent
                    : Renk.cevrim.withValues(alpha: 0.9))
              : (secili ? Renk.yuzey : Colors.transparent),
          foregroundColor: vurgulu
              ? (secili ? Renk.cevrim : const Color(0xFF0E2A1E))
              : (secili ? Renk.yazi : Renk.soluk),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          minimumSize: const Size(0, 32),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
        onPressed: () => setState(() => _sekme = s),
        child: Row(
          children: [
            Text(metin, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (rozet > 0) ...[const SizedBox(width: 6), Rozet(sayi: rozet)],
          ],
        ),
      ),
    );
  }

  Widget _icerik(String ben, List<Arkadaslik> bekleyen) {
    if (_sekme == _Sekme.ekle) return _ekleBolumu();
    if (_sekme == _Sekme.engellenen) return _engellenenBolumu();

    final arkadaslar = widget.arkadasliklar.where((a) => a.kabul).toList();
    final List<Arkadaslik> liste;
    final String baslik;
    switch (_sekme) {
      case _Sekme.cevrimici:
        liste = arkadaslar
            .where((a) => widget.profiller[a.diger]?.cevrimici ?? false)
            .toList();
        baslik = 'ÇEVRİMİÇİ — ${liste.length}';
      case _Sekme.tumu:
        liste = arkadaslar;
        baslik = 'TÜM ARKADAŞLAR — ${liste.length}';
      case _Sekme.bekleyen:
      case _Sekme.engellenen:
      case _Sekme.ekle:
        liste = bekleyen;
        baslik = 'BEKLEYEN — ${liste.length}';
    }
    liste.sort((a, b) {
      final x = widget.profiller[a.diger]?.ad ?? '';
      final y = widget.profiller[b.diger]?.ad ?? '';
      return x.toLowerCase().compareTo(y.toLowerCase());
    });

    if (liste.isEmpty) return _bos();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            baslik,
            style: const TextStyle(
              color: Renk.soluk,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
        ),
        for (final a in liste) ...[const Divider(), _kisiSatiri(a, ben)],
      ],
    );
  }

  Widget _kisiSatiri(Arkadaslik a, String ben) {
    final p = widget.profiller[a.diger];
    final ad = p?.ad ?? '…';
    final servis = VeriServisi.ornek;
    final String durum;
    if (a.kabul) {
      durum = (p?.cevrimici ?? false) ? 'Çevrimiçi' : 'Çevrimdışı';
    } else {
      durum = a.gelenIstek(ben)
          ? 'Gelen arkadaşlık isteği'
          : 'Giden arkadaşlık isteği';
    }

    Widget dugme(IconData ikon, String ipucu, VoidCallback f, {Color? renk}) =>
        Padding(
          padding: const EdgeInsets.only(left: 6),
          child: IconButton.filledTonal(
            tooltip: ipucu,
            style: IconButton.styleFrom(backgroundColor: Renk.zemin),
            color: renk ?? Renk.yazi,
            icon: Icon(ikon, size: 20),
            onPressed: f,
          ),
        );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Avatar(
            uid: a.diger,
            ad: ad,
            boyut: 38,
            cevrimici: a.kabul ? p?.cevrimici : null,
            kenar: Renk.sohbet,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: ad,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (p?.etiket != null)
                        TextSpan(
                          text: '  @${p!.etiket}',
                          style: const TextStyle(
                            color: Renk.soluk,
                            fontSize: 13,
                          ),
                        ),
                    ],
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  durum,
                  style: const TextStyle(color: Renk.soluk, fontSize: 12),
                ),
              ],
            ),
          ),
          if (a.kabul) ...[
            dugme(
              Icons.chat_bubble,
              'Mesaj gönder',
              () => widget.onMesaj(a.diger),
            ),
            dugme(Icons.person_remove, 'Arkadaşlıktan çıkar', () async {
              if (await onayla(
                    context,
                    baslik: '$ad arkadaşlıktan çıkarılsın mı?',
                    metin:
                        'Özel mesaj geçmişiniz kalır ama yeni mesaj '
                        'gönderemezsiniz.',
                    eylem: 'Çıkar',
                  ) &&
                  mounted) {
                await dene(context, () => servis.arkadaslikSil(a.id));
              }
            }, renk: Renk.tehlike),
          ] else if (a.gelenIstek(ben)) ...[
            dugme(
              Icons.check,
              'Kabul et',
              () => dene(context, () => servis.istegiKabulEt(a.id)),
              renk: Renk.cevrim,
            ),
            dugme(
              Icons.close,
              'Reddet',
              () => dene(context, () => servis.arkadaslikSil(a.id)),
              renk: Renk.tehlike,
            ),
          ] else
            dugme(
              Icons.close,
              'İsteği geri çek',
              () => dene(context, () => servis.arkadaslikSil(a.id)),
              renk: Renk.tehlike,
            ),
        ],
      ),
    );
  }

  Widget _bos() {
    final String metin;
    switch (_sekme) {
      case _Sekme.cevrimici:
        metin = 'Şu an çevrimiçi arkadaşın yok.';
      case _Sekme.tumu:
        metin =
            'Henüz arkadaşın yok. "Arkadaş ekle" ile kullanıcı adından '
            'istek gönderebilirsin.';
      case _Sekme.bekleyen:
      case _Sekme.engellenen:
      case _Sekme.ekle:
        metin = 'Bekleyen arkadaşlık isteği yok.';
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            children: [
              const Icon(Icons.groups_2, size: 72, color: Renk.vurguAcik),
              const SizedBox(height: 16),
              Text(
                metin,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Renk.soluk, height: 1.4),
              ),
              if (widget.sunucuYok) ...[
                const SizedBox(height: 24),
                const Text(
                  'Henüz bir sunucuda da değilsin. Kendi loncanı kur ya da bir '
                  'arkadaşının davet koduyla katıl.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Renk.soluk, height: 1.4),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: widget.onSunucuEkle,
                  icon: const Icon(Icons.add),
                  label: const Text('Sunucu oluştur ya da katıl'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _engellenenBolumu() {
    final liste = widget.engellenenler.toList()
      ..sort((a, b) {
        final x = widget.profiller[a]?.ad ?? '';
        final y = widget.profiller[b]?.ad ?? '';
        return x.toLowerCase().compareTo(y.toLowerCase());
      });
    if (liste.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Engellediğin kimse yok. Birini engellemek için profil kartını '
            'aç ve "Engelle"ye dokun.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Renk.soluk, height: 1.4),
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'ENGELLENEN — ${liste.length}',
            style: const TextStyle(
              color: Renk.soluk,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
        ),
        for (final uid in liste) ...[
          const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Avatar(
                  uid: uid,
                  ad: widget.profiller[uid]?.ad ?? '…',
                  boyut: 38,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.profiller[uid]?.ad ?? '…',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (widget.profiller[uid]?.etiket case final e?)
                        Text(
                          '@$e',
                          style: const TextStyle(
                            color: Renk.soluk,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                OutlinedButton(
                  onPressed: () =>
                      dene(context, () => VeriServisi.ornek.engeliKaldir(uid)),
                  child: const Text('Engeli kaldır'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _ekleBolumu() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'ARKADAŞ EKLE',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        const SizedBox(height: 6),
        const Text(
          'Arkadaşını kullanıcı adıyla ekleyebilirsin.',
          style: TextStyle(color: Renk.soluk),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Renk.zemin,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _ekleSonuc == null
                  ? Renk.cizgi
                  : (_ekleHata ? Renk.tehlike : Renk.cevrim),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _etiket,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'Kullanıcı adı, ör. gece_kurdu',
                    prefixText: '@',
                    fillColor: Colors.transparent,
                  ),
                  onSubmitted: (_) => _istekGonder(),
                ),
              ),
              FilledButton(
                onPressed: _gonderiliyor ? null : _istekGonder,
                child: const Text('İstek gönder'),
              ),
            ],
          ),
        ),
        if (_ekleSonuc != null) ...[
          const SizedBox(height: 8),
          Text(
            _ekleSonuc!,
            style: TextStyle(color: _ekleHata ? Renk.tehlike : Renk.cevrim),
          ),
        ],
      ],
    );
  }
}
