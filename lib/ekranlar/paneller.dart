import 'package:flutter/material.dart';

import '../servis/modeller.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import 'moderasyon.dart';
import 'ortak.dart';

// ---------------------------------------------------------------------------
// Sol kenardaki sunucu simgeleri
// ---------------------------------------------------------------------------

class SunucuRayi extends StatelessWidget {
  final List<Sunucu> sunucular;

  /// null = ana sayfa (arkadaşlar ve özel mesajlar) seçili.
  final String? seciliId;
  final ValueChanged<String> onSec;
  final VoidCallback onAna;
  final VoidCallback onEkle;

  /// Okunmamış DM + bekleyen arkadaşlık isteği sayısı.
  final int anaRozet;

  /// Okunmamış mesajı olan sunucuların kimlikleri (soldaki beyaz nokta).
  final Set<String> okunmamis;

  const SunucuRayi({
    super.key,
    required this.sunucular,
    required this.seciliId,
    required this.onSec,
    required this.onAna,
    required this.onEkle,
    this.anaRozet = 0,
    this.okunmamis = const {},
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 72,
      color: Renk.zemin,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              _RaySimgesi(
                ipucu: 'Arkadaşlar ve özel mesajlar',
                secili: seciliId == null,
                onTap: onAna,
                renk: Renk.vurgu,
                child: const Icon(Icons.shield_moon, color: Colors.white),
              ),
              if (anaRozet > 0)
                Positioned(
                  right: 8,
                  bottom: 2,
                  child: IgnorePointer(child: Rozet(sayi: anaRozet)),
                ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 22, vertical: 6),
            child: Divider(thickness: 2),
          ),
          for (final s in sunucular)
            _RaySimgesi(
              ipucu: s.ad,
              secili: s.id == seciliId,
              okunmamis: okunmamis.contains(s.id),
              onTap: () => onSec(s.id),
              renk: avatarRengi(s.id),
              child: Text(
                s.kisaltma,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
          if (sunucular.isNotEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 22, vertical: 6),
              child: Divider(thickness: 2),
            ),
          _RaySimgesi(
            ipucu: 'Sunucu ekle',
            secili: false,
            onTap: onEkle,
            renk: Renk.yuzey,
            child: const Icon(Icons.add, color: Renk.cevrim),
          ),
        ],
      ),
    );
  }
}

class _RaySimgesi extends StatefulWidget {
  final String ipucu;
  final bool secili;
  final VoidCallback onTap;
  final Color renk;
  final Widget child;
  final bool okunmamis;

  const _RaySimgesi({
    required this.ipucu,
    required this.secili,
    required this.onTap,
    required this.renk,
    required this.child,
    this.okunmamis = false,
  });

  @override
  State<_RaySimgesi> createState() => _RaySimgesiState();
}

class _RaySimgesiState extends State<_RaySimgesi> {
  bool _uzerinde = false;

  @override
  Widget build(BuildContext context) {
    final aktif = widget.secili || _uzerinde;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          // Sol çubuk: seçili = uzun, üzerinde = orta, okunmamış = nokta.
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 4,
            height: widget.secili
                ? 36
                : (_uzerinde ? 18 : (widget.okunmamis ? 8 : 0)),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.horizontal(right: Radius.circular(4)),
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: widget.ipucu,
            preferBelow: false,
            child: MouseRegion(
              onEnter: (_) => setState(() => _uzerinde = true),
              onExit: (_) => setState(() => _uzerinde = false),
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: widget.onTap,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: widget.secili
                        ? widget.renk
                        : widget.renk.withValues(alpha: aktif ? 0.85 : 0.55),
                    borderRadius: BorderRadius.circular(aktif ? 16 : 24),
                  ),
                  child: widget.child,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Kanal listesi + alttaki kullanıcı çubuğu
// ---------------------------------------------------------------------------

enum _SunucuEylemi {
  davet,
  kanalEkle,
  adDegistir,
  sikayetler,
  yasaklar,
  ayril,
  sil,
}

class KanalPaneli extends StatelessWidget {
  final Sunucu sunucu;
  final List<Kanal> kanallar;
  final String? seciliKanalId;
  final Profil profil;
  final ValueChanged<String> onKanalSec;

  /// Okunmamış mesajı olan kanalların kimlikleri.
  final Set<String> okunmamis;

  /// Açık şikâyet sayısı (yalnızca moderatör+ için dolu).
  final int sikayetSayisi;
  final ProfilDeposu profiller;

  const KanalPaneli({
    super.key,
    required this.sunucu,
    required this.kanallar,
    required this.seciliKanalId,
    required this.profil,
    required this.onKanalSec,
    required this.profiller,
    this.okunmamis = const {},
    this.sikayetSayisi = 0,
  });

  Rol get _rol => sunucu.rol(VeriServisi.ornek.uid);
  bool get _yonetici => _rol >= Rol.yonetici;

  Future<void> _kanalEkle(BuildContext context) async {
    final ad = await metinSor(
      context,
      baslik: 'Metin kanalı oluştur',
      ipucu: 'yeni-kanal',
      onay: 'Oluştur',
      enCok: 32,
      duzelt: VeriServisi.kanalAdiDuzelt,
    );
    if (ad == null || !context.mounted) return;
    final sira = kanallar.isEmpty ? 0 : kanallar.last.sira + 1;
    await dene(
      context,
      () => VeriServisi.ornek.kanalOlustur(sunucu.id, ad, sira),
    );
  }

  Future<void> _eylem(BuildContext context, _SunucuEylemi e) async {
    final servis = VeriServisi.ornek;
    switch (e) {
      case _SunucuEylemi.davet:
        await davetGoster(context, sunucu.ad, sunucu.davetKodu);
      case _SunucuEylemi.kanalEkle:
        await _kanalEkle(context);
      case _SunucuEylemi.adDegistir:
        final ad = await metinSor(
          context,
          baslik: 'Sunucu adı',
          ipucu: 'Sunucu adı',
          ilkDeger: sunucu.ad,
          enAz: 2,
        );
        if (ad != null && context.mounted) {
          await dene(context, () => servis.sunucuAdiDegistir(sunucu.id, ad));
        }
      case _SunucuEylemi.sikayetler:
        await sikayetleriGoster(
          context,
          sunucu: sunucu,
          kanallar: kanallar,
          profiller: profiller,
        );
      case _SunucuEylemi.yasaklar:
        await yasaklilariGoster(context, sunucu: sunucu, profiller: profiller);
      case _SunucuEylemi.ayril:
        if (await onayla(
              context,
              baslik: '${sunucu.ad} sunucusundan ayrıl',
              metin: 'Tekrar katılmak için yeni bir davet kodu gerekir.',
              eylem: 'Ayrıl',
            ) &&
            context.mounted) {
          await dene(context, () => servis.sunucudanAyril(sunucu.id));
        }
      case _SunucuEylemi.sil:
        if (await onayla(
              context,
              baslik: '${sunucu.ad} sunucusunu sil',
              metin:
                  'Sunucu tüm kanallarıyla birlikte herkes için silinir. '
                  'Bu işlem geri alınamaz.',
              eylem: 'Sunucuyu sil',
            ) &&
            context.mounted) {
          await dene(context, () => servis.sunucuSil(sunucu));
        }
    }
  }

  Future<void> _kanalMenusu(BuildContext context, Kanal k) async {
    if (!_yonetici) return;
    if (await onayla(
          context,
          baslik: '#${k.ad} kanalını sil',
          metin: 'Kanal herkes için kaldırılır.',
          eylem: 'Kanalı sil',
        ) &&
        context.mounted) {
      await dene(context, () => VeriServisi.ornek.kanalSil(sunucu.id, k.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Renk.panel,
      child: Column(
        children: [
          // Sunucu başlığı ve menüsü
          SizedBox(
            height: 52,
            child: PopupMenuButton<_SunucuEylemi>(
              tooltip: 'Sunucu menüsü',
              color: Renk.zemin,
              position: PopupMenuPosition.under,
              onSelected: (e) => _eylem(context, e),
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: _SunucuEylemi.davet,
                  child: ListTile(
                    leading: Icon(Icons.person_add_alt, color: Renk.vurguAcik),
                    title: Text('Arkadaş davet et'),
                  ),
                ),
                if (_yonetici) ...[
                  const PopupMenuItem(
                    value: _SunucuEylemi.kanalEkle,
                    child: ListTile(
                      leading: Icon(Icons.add_circle_outline),
                      title: Text('Kanal oluştur'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: _SunucuEylemi.adDegistir,
                    child: ListTile(
                      leading: Icon(Icons.edit_outlined),
                      title: Text('Sunucu adını değiştir'),
                    ),
                  ),
                ],
                if (_rol >= Rol.moderator) ...[
                  PopupMenuItem(
                    value: _SunucuEylemi.sikayetler,
                    child: ListTile(
                      leading: const Icon(Icons.flag_outlined),
                      title: const Text('Şikâyetler'),
                      trailing: sikayetSayisi > 0
                          ? Rozet(sayi: sikayetSayisi)
                          : null,
                    ),
                  ),
                  const PopupMenuItem(
                    value: _SunucuEylemi.yasaklar,
                    child: ListTile(
                      leading: Icon(Icons.gpp_bad_outlined),
                      title: Text('Yasaklı üyeler'),
                    ),
                  ),
                ],
                if (_rol == Rol.sahip)
                  const PopupMenuItem(
                    value: _SunucuEylemi.sil,
                    child: ListTile(
                      leading: Icon(Icons.delete_outline, color: Renk.tehlike),
                      title: Text(
                        'Sunucuyu sil',
                        style: TextStyle(color: Renk.tehlike),
                      ),
                    ),
                  )
                else
                  const PopupMenuItem(
                    value: _SunucuEylemi.ayril,
                    child: ListTile(
                      leading: Icon(Icons.logout, color: Renk.tehlike),
                      title: Text(
                        'Sunucudan ayrıl',
                        style: TextStyle(color: Renk.tehlike),
                      ),
                    ),
                  ),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        sunucu.ad,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    if (sikayetSayisi > 0) ...[
                      Rozet(sayi: sikayetSayisi),
                      const SizedBox(width: 4),
                    ],
                    const Icon(Icons.expand_more, color: Renk.soluk),
                  ],
                ),
              ),
            ),
          ),
          const Divider(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 8, bottom: 4),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'METİN KANALLARI',
                          style: TextStyle(
                            color: Renk.soluk,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      if (_yonetici)
                        IconButton(
                          tooltip: 'Kanal oluştur',
                          visualDensity: VisualDensity.compact,
                          iconSize: 18,
                          color: Renk.soluk,
                          icon: const Icon(Icons.add),
                          onPressed: () => _kanalEkle(context),
                        ),
                    ],
                  ),
                ),
                for (final k in kanallar)
                  _KanalSatiri(
                    kanal: k,
                    secili: k.id == seciliKanalId,
                    okunmamis: okunmamis.contains(k.id),
                    onTap: () => onKanalSec(k.id),
                    onUzunBas: () => _kanalMenusu(context, k),
                  ),
              ],
            ),
          ),
          KullaniciCubugu(profil: profil),
        ],
      ),
    );
  }
}

class _KanalSatiri extends StatelessWidget {
  final Kanal kanal;
  final bool secili;
  final bool okunmamis;
  final VoidCallback onTap;
  final VoidCallback onUzunBas;

  const _KanalSatiri({
    required this.kanal,
    required this.secili,
    required this.okunmamis,
    required this.onTap,
    required this.onUzunBas,
  });

  @override
  Widget build(BuildContext context) {
    final parlak = secili || okunmamis;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Stack(
        alignment: Alignment.centerLeft,
        clipBehavior: Clip.none,
        children: [
          _satir(parlak),
          // Okunmamış kanalın solunda Discord'daki gibi küçük beyaz çentik.
          if (okunmamis && !secili)
            Positioned(
              left: -8,
              child: Container(
                width: 4,
                height: 8,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.horizontal(
                    right: Radius.circular(4),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _satir(bool parlak) {
    return Material(
      color: secili ? Renk.yuzey : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        hoverColor: Renk.yuzey.withValues(alpha: 0.6),
        onTap: onTap,
        onLongPress: onUzunBas,
        onSecondaryTap: onUzunBas,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: [
              Icon(Icons.tag, size: 20, color: parlak ? Renk.yazi : Renk.soluk),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  kanal.ad,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: parlak ? Renk.yazi : Renk.soluk,
                    fontWeight: parlak ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class KullaniciCubugu extends StatelessWidget {
  final Profil profil;

  const KullaniciCubugu({super.key, required this.profil});

  Future<void> _ayarlar(BuildContext context) async {
    final servis = VeriServisi.ornek;
    final secim = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Renk.panel,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: const Text('Görünen adı değiştir'),
              onTap: () => Navigator.pop(context, 'ad'),
            ),
            ListTile(
              leading: const Icon(Icons.logout, color: Renk.tehlike),
              title: const Text(
                'Çıkış yap',
                style: TextStyle(color: Renk.tehlike),
              ),
              onTap: () => Navigator.pop(context, 'cikis'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    if (secim == 'ad') {
      final ad = await metinSor(
        context,
        baslik: 'Görünen ad',
        ipucu: 'Adın',
        ilkDeger: profil.ad,
        enAz: 2,
        enCok: 32,
      );
      if (ad != null && context.mounted) {
        await dene(context, () => servis.adDegistir(ad));
      }
    } else if (secim == 'cikis') {
      await servis.cikisYap();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,
      color: Renk.zemin.withValues(alpha: 0.6),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          Avatar(
            uid: profil.uid,
            ad: profil.ad,
            boyut: 36,
            cevrimici: true,
            kenar: Renk.zemin,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profil.ad,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (profil.etiket != null)
                  Text(
                    '@${profil.etiket}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Renk.soluk, fontSize: 12),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Kullanıcı ayarları',
            color: Renk.soluk,
            icon: const Icon(Icons.settings),
            onPressed: () => _ayarlar(context),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Üye listesi
// ---------------------------------------------------------------------------

class UyePaneli extends StatelessWidget {
  final Sunucu sunucu;
  final ProfilDeposu profiller;
  final ValueChanged<Profil> onKisi;

  const UyePaneli({
    super.key,
    required this.sunucu,
    required this.profiller,
    required this.onKisi,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: profiller,
      builder: (context, _) {
        final uyeler =
            sunucu.uyeler.map((u) => profiller[u]).whereType<Profil>().toList()
              ..sort((a, b) {
                // Önce rütbe (sahip, yönetici, moderatör), sonra ad.
                final r = sunucu.rol(b.uid).index - sunucu.rol(a.uid).index;
                if (r != 0) return r;
                return a.ad.toLowerCase().compareTo(b.ad.toLowerCase());
              });
        final cevrimici = uyeler.where((p) => p.cevrimici).toList();
        final cevrimdisi = uyeler.where((p) => !p.cevrimici).toList();
        return ColoredBox(
          color: Renk.panel,
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              if (cevrimici.isNotEmpty) ...[
                _bolum('ÇEVRİMİÇİ — ${cevrimici.length}'),
                for (final p in cevrimici) _uye(p),
              ],
              if (cevrimdisi.isNotEmpty) ...[
                _bolum('ÇEVRİMDIŞI — ${cevrimdisi.length}'),
                for (final p in cevrimdisi) _uye(p),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _bolum(String metin) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 10, 8, 6),
    child: Text(
      metin,
      style: const TextStyle(
        color: Renk.soluk,
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.5,
      ),
    ),
  );

  Widget _uye(Profil p) {
    return Opacity(
      opacity: p.cevrimici ? 1 : 0.5,
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        hoverColor: Renk.yuzey.withValues(alpha: 0.6),
        onTap: () => onKisi(p),
        leading: Avatar(
          uid: p.uid,
          ad: p.ad,
          boyut: 34,
          cevrimici: p.cevrimici,
        ),
        title: Text(
          p.ad,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: avatarRengi(p.uid),
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        trailing: sunucu.rol(p.uid) == Rol.uye
            ? null
            : RolRozeti(rol: sunucu.rol(p.uid)),
      ),
    );
  }
}
