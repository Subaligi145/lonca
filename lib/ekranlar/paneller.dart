import 'package:flutter/material.dart';

import '../servis/modeller.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import 'ortak.dart';

// ---------------------------------------------------------------------------
// Sol kenardaki sunucu simgeleri
// ---------------------------------------------------------------------------

class SunucuRayi extends StatelessWidget {
  final List<Sunucu> sunucular;
  final String? seciliId;
  final ValueChanged<String> onSec;
  final VoidCallback onEkle;

  const SunucuRayi({
    super.key,
    required this.sunucular,
    required this.seciliId,
    required this.onSec,
    required this.onEkle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 72,
      color: Renk.zemin,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          for (final s in sunucular)
            _RaySimgesi(
              ipucu: s.ad,
              secili: s.id == seciliId,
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

  const _RaySimgesi({
    required this.ipucu,
    required this.secili,
    required this.onTap,
    required this.renk,
    required this.child,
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
          // Seçili sunucuyu gösteren sol çubuk.
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 4,
            height: widget.secili ? 36 : (_uzerinde ? 18 : 0),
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
                    color: widget.secili ? widget.renk : widget.renk.withValues(alpha: aktif ? 0.85 : 0.55),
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

enum _SunucuEylemi { davet, kanalEkle, adDegistir, ayril, sil }

class KanalPaneli extends StatelessWidget {
  final Sunucu sunucu;
  final List<Kanal> kanallar;
  final String? seciliKanalId;
  final Profil profil;
  final ValueChanged<String> onKanalSec;

  const KanalPaneli({
    super.key,
    required this.sunucu,
    required this.kanallar,
    required this.seciliKanalId,
    required this.profil,
    required this.onKanalSec,
  });

  bool get _sahip => sunucu.sahip == VeriServisi.ornek.uid;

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
    await dene(context, () => VeriServisi.ornek.kanalOlustur(sunucu.id, ad, sira));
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
              metin: 'Sunucu tüm kanallarıyla birlikte herkes için silinir. '
                  'Bu işlem geri alınamaz.',
              eylem: 'Sunucuyu sil',
            ) &&
            context.mounted) {
          await dene(context, () => servis.sunucuSil(sunucu));
        }
    }
  }

  Future<void> _kanalMenusu(BuildContext context, Kanal k) async {
    if (!_sahip) return;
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
                if (_sahip) ...[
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
                  const PopupMenuItem(
                    value: _SunucuEylemi.sil,
                    child: ListTile(
                      leading: Icon(Icons.delete_outline, color: Renk.tehlike),
                      title: Text(
                        'Sunucuyu sil',
                        style: TextStyle(color: Renk.tehlike),
                      ),
                    ),
                  ),
                ] else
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
                      if (_sahip)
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
  final VoidCallback onTap;
  final VoidCallback onUzunBas;

  const _KanalSatiri({
    required this.kanal,
    required this.secili,
    required this.onTap,
    required this.onUzunBas,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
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
                Icon(
                  Icons.tag,
                  size: 20,
                  color: secili ? Renk.yazi : Renk.soluk,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    kanal.ad,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: secili ? Renk.yazi : Renk.soluk,
                      fontWeight: secili ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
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
          Stack(
            children: [
              Avatar(uid: profil.uid, ad: profil.ad, boyut: 36),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: Renk.cevrim,
                    shape: BoxShape.circle,
                    border: Border.all(color: Renk.panel, width: 2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              profil.ad,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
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
  final Map<String, Profil> profiller;

  const UyePaneli({super.key, required this.sunucu, required this.profiller});

  @override
  Widget build(BuildContext context) {
    final uyeler = sunucu.uyeler.map((u) => profiller[u]).whereType<Profil>().toList()
      ..sort((a, b) {
        if (a.uid == sunucu.sahip) return -1;
        if (b.uid == sunucu.sahip) return 1;
        return a.ad.toLowerCase().compareTo(b.ad.toLowerCase());
      });
    return ColoredBox(
      color: Renk.panel,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
            child: Text(
              'ÜYELER — ${sunucu.uyeler.length}',
              style: const TextStyle(
                color: Renk.soluk,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
          ),
          for (final p in uyeler)
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              leading: Avatar(uid: p.uid, ad: p.ad, boyut: 34),
              title: Text(
                p.ad,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: avatarRengi(p.uid),
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              trailing: p.uid == sunucu.sahip
                  ? const Tooltip(
                      message: 'Sunucu sahibi',
                      child: Icon(
                        Icons.workspace_premium,
                        color: Color(0xFFFFC83D),
                        size: 18,
                      ),
                    )
                  : null,
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Hiç sunucu yokken
// ---------------------------------------------------------------------------

class HosGeldin extends StatelessWidget {
  final Profil profil;
  final VoidCallback onEkle;

  const HosGeldin({super.key, required this.profil, required this.onEkle});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            children: [
              const Icon(Icons.groups_2, size: 72, color: Renk.vurguAcik),
              const SizedBox(height: 16),
              Text(
                'Hoş geldin, ${profil.ad}!',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text(
                'Henüz bir sunucuda değilsin. Kendi loncanı kur ya da '
                'bir arkadaşının davet koduyla katıl.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Renk.soluk, height: 1.4),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: onEkle,
                icon: const Icon(Icons.add),
                label: const Text('Sunucu oluştur ya da katıl'),
              ),
              const SizedBox(height: 16),
              TextButton.icon(
                onPressed: () => VeriServisi.ornek.cikisYap(),
                icon: const Icon(Icons.logout, size: 18),
                label: const Text('Çıkış yap'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
