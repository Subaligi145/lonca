import 'package:flutter/material.dart';

import '../servis/modeller.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import 'ortak.dart';
import 'paneller.dart';
import 'sohbet_paneli.dart';

/// Discord benzeri ana düzen:
/// geniş ekranda  [sunucular | kanallar | sohbet | üyeler],
/// telefonda sohbet tam ekran, sunucu/kanal listesi soldan, üyeler sağdan açılır.
class AnaEkran extends StatefulWidget {
  const AnaEkran({super.key});

  @override
  State<AnaEkran> createState() => _AnaEkranState();
}

class _AnaEkranState extends State<AnaEkran> {
  final _servis = VeriServisi.ornek;
  final _iskelet = GlobalKey<ScaffoldState>();
  late final Stream<Profil> _profil = _servis.profilim();
  late final Stream<List<Sunucu>> _sunucular = _servis.sunucularim();

  String? _seciliSunucu;
  final _seciliKanallar = <String, String>{}; // sunucuId -> kanalId

  // Kanal akışını sunucu değişmedikçe yeniden açmamak için önbellek.
  String? _kanalAkisiSunucu;
  Stream<List<Kanal>>? _kanalAkisi;

  // Üye profilleri, üye listesi değişince yeniden çekilir.
  String? _profilAnahtari;
  Future<Map<String, Profil>>? _profiller;

  Stream<List<Kanal>> _kanallar(String sid) {
    if (_kanalAkisiSunucu != sid) {
      _kanalAkisiSunucu = sid;
      _kanalAkisi = _servis.kanallar(sid);
    }
    return _kanalAkisi!;
  }

  Future<Map<String, Profil>> _uyeProfilleri(Sunucu s) {
    final anahtar = '${s.id}:${s.uyeler.join(',')}';
    if (_profilAnahtari != anahtar) {
      _profilAnahtari = anahtar;
      _profiller = _servis.profiller(s.uyeler);
    }
    return _profiller!;
  }

  void _sunucuSec(String sid) {
    setState(() => _seciliSunucu = sid);
  }

  void _kanalSec(String sid, String kid) {
    setState(() => _seciliKanallar[sid] = kid);
    if (_iskelet.currentState?.isDrawerOpen ?? false) {
      Navigator.pop(context);
    }
  }

  Future<void> _sunucuEkle() async {
    final sid = await sunucuEkle(context);
    if (sid != null) _sunucuSec(sid);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Profil>(
      stream: _profil,
      builder: (context, profilDurum) {
        final profil = profilDurum.data;
        // Kayıttan hemen sonra profil belgesi birkaç an gecikebilir.
        if (profil == null) {
          return const Scaffold(
            backgroundColor: Renk.zemin,
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return StreamBuilder<List<Sunucu>>(
          stream: _sunucular,
          builder: (context, sunucuDurum) {
            final sunucular = sunucuDurum.data ?? const <Sunucu>[];
            Sunucu? aktif;
            for (final s in sunucular) {
              if (s.id == _seciliSunucu) aktif = s;
            }
            aktif ??= sunucular.isEmpty ? null : sunucular.first;
            return _duzen(profil, sunucular, aktif, sunucuDurum.hasData);
          },
        );
      },
    );
  }

  Widget _duzen(
    Profil profil,
    List<Sunucu> sunucular,
    Sunucu? aktif,
    bool yuklendi,
  ) {
    final rayi = SunucuRayi(
      sunucular: sunucular,
      seciliId: aktif?.id,
      onSec: _sunucuSec,
      onEkle: _sunucuEkle,
    );

    if (aktif == null) {
      return Scaffold(
        backgroundColor: Renk.sohbet,
        body: SafeArea(
          child: Row(
            children: [
              rayi,
              Expanded(
                child: yuklendi
                    ? HosGeldin(profil: profil, onEkle: _sunucuEkle)
                    : const Center(child: CircularProgressIndicator()),
              ),
            ],
          ),
        ),
      );
    }

    final sunucu = aktif;
    return StreamBuilder<List<Kanal>>(
      stream: _kanallar(sunucu.id),
      builder: (context, kanalDurum) {
        final kanallar = kanalDurum.data ?? const <Kanal>[];
        Kanal? kanal;
        for (final k in kanallar) {
          if (k.id == _seciliKanallar[sunucu.id]) kanal = k;
        }
        kanal ??= kanallar.isEmpty ? null : kanallar.first;

        return FutureBuilder<Map<String, Profil>>(
          future: _uyeProfilleri(sunucu),
          builder: (context, profilDurum) {
            final uyeler = profilDurum.data ?? const <String, Profil>{};
            final kanalPaneli = KanalPaneli(
              sunucu: sunucu,
              kanallar: kanallar,
              seciliKanalId: kanal?.id,
              profil: profil,
              onKanalSec: (kid) => _kanalSec(sunucu.id, kid),
            );
            final uyePaneli = UyePaneli(sunucu: sunucu, profiller: uyeler);

            return LayoutBuilder(
              builder: (context, olcu) {
                final genis = olcu.maxWidth >= 900;
                final uyeSabit = olcu.maxWidth >= 1250;
                final sohbet = SohbetPaneli(
                  key: ValueKey('${sunucu.id}/${kanal?.id}'),
                  sunucu: sunucu,
                  kanal: kanal,
                  profil: profil,
                  profiller: uyeler,
                  onMenu: genis
                      ? null
                      : () => _iskelet.currentState?.openDrawer(),
                  onUyeler: uyeSabit
                      ? null
                      : () => _iskelet.currentState?.openEndDrawer(),
                );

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
                              children: [rayi, Expanded(child: kanalPaneli)],
                            ),
                          ),
                        ),
                  endDrawer: uyeSabit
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
                        if (genis) ...[
                          rayi,
                          SizedBox(width: 250, child: kanalPaneli),
                        ],
                        Expanded(child: sohbet),
                        if (uyeSabit) SizedBox(width: 240, child: uyePaneli),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
