import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../servis/modeller.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';

class Avatar extends StatelessWidget {
  final String uid;
  final String ad;
  final double boyut;

  /// Verilirse sağ altta çevrimiçi/çevrimdışı noktası çizilir.
  final bool? cevrimici;
  final Color kenar;

  const Avatar({
    super.key,
    required this.uid,
    required this.ad,
    this.boyut = 40,
    this.cevrimici,
    this.kenar = Renk.panel,
  });

  @override
  Widget build(BuildContext context) {
    final harf = ad.isEmpty ? '?' : String.fromCharCode(ad.runes.first);
    final daire = CircleAvatar(
      radius: boyut / 2,
      backgroundColor: avatarRengi(uid),
      child: Text(
        harf.toUpperCase(),
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: boyut * 0.42,
        ),
      ),
    );
    final durum = cevrimici;
    if (durum == null) return daire;
    final nokta = (boyut * 0.32).clamp(10.0, 18.0);
    return SizedBox(
      width: boyut,
      height: boyut,
      child: Stack(
        children: [
          daire,
          Positioned(
            right: -1,
            bottom: -1,
            child: Tooltip(
              message: durum ? 'Çevrimiçi' : 'Çevrimdışı',
              child: Container(
                width: nokta,
                height: nokta,
                decoration: BoxDecoration(
                  color: durum ? Renk.cevrim : Renk.soluk,
                  shape: BoxShape.circle,
                  border: Border.all(color: kenar, width: 2.5),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Okunmamış sayısı rozeti (Discord'daki kırmızı yuvarlak).
class Rozet extends StatelessWidget {
  final int sayi;

  const Rozet({super.key, required this.sayi});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 18),
      height: 18,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: Renk.tehlike,
        borderRadius: BorderRadius.circular(9),
      ),
      // widthFactor: geniş alanda (ör. ListTile trailing) yayılmasın.
      child: Center(
        widthFactor: 1,
        child: Text(
          sayi > 99 ? '99+' : '$sayi',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

/// Üye adının yanındaki rol simgesi; sıradan üyede boş.
class RolRozeti extends StatelessWidget {
  final Rol rol;
  final double boyut;

  const RolRozeti({super.key, required this.rol, this.boyut = 18});

  static (IconData, Color)? _gorunum(Rol rol) => switch (rol) {
    Rol.sahip => (Icons.workspace_premium, const Color(0xFFFFC83D)),
    Rol.yonetici => (Icons.shield, const Color(0xFF4FB3FF)),
    Rol.moderator => (Icons.gavel, const Color(0xFFFF8A5C)),
    Rol.uye => null,
  };

  @override
  Widget build(BuildContext context) {
    final g = _gorunum(rol);
    if (g == null) return const SizedBox.shrink();
    return Tooltip(
      message: rol.ad,
      child: Icon(g.$1, color: g.$2, size: boyut),
    );
  }
}

void bildir(BuildContext context, String metin, {bool hata = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(metin),
      backgroundColor: hata ? Renk.tehlike : null,
      behavior: SnackBarBehavior.floating,
    ),
  );
}

/// İşlemi çalıştırır, hata olursa kullanıcıya Türkçe gösterir.
Future<bool> dene(BuildContext context, Future<void> Function() islem) async {
  try {
    await islem();
    return true;
  } catch (e) {
    if (context.mounted) bildir(context, hataMetni(e), hata: true);
    return false;
  }
}

Future<String?> metinSor(
  BuildContext context, {
  required String baslik,
  required String ipucu,
  String ilkDeger = '',
  String onay = 'Kaydet',
  int enAz = 1,
  int enCok = 40,
  String Function(String)? duzelt,
}) {
  final c = TextEditingController(text: ilkDeger);
  return showDialog<String>(
    context: context,
    builder: (context) {
      void bitir() {
        var v = c.text.trim();
        if (duzelt != null) v = duzelt(v);
        if (v.length >= enAz) Navigator.pop(context, v);
      }

      return AlertDialog(
        title: Text(baslik),
        content: SizedBox(
          width: 360,
          child: TextField(
            controller: c,
            autofocus: true,
            maxLength: enCok,
            decoration: InputDecoration(hintText: ipucu),
            onSubmitted: (_) => bitir(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Vazgeç'),
          ),
          FilledButton(onPressed: bitir, child: Text(onay)),
        ],
      );
    },
  );
}

Future<bool> onayla(
  BuildContext context, {
  required String baslik,
  required String metin,
  required String eylem,
}) async {
  final sonuc = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(baslik),
      content: Text(metin),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Renk.tehlike),
          onPressed: () => Navigator.pop(context, true),
          child: Text(eylem),
        ),
      ],
    ),
  );
  return sonuc ?? false;
}

Future<void> davetGoster(BuildContext context, String sunucuAdi, String kod) {
  return showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('$sunucuAdi sunucusuna davet et'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Arkadaşın bu kodu "Sunucuya katıl" ekranına yazsın:',
            style: TextStyle(color: Renk.soluk),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Renk.zemin,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Expanded(
                  child: SelectableText(
                    kod,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 4,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Kopyala',
                  icon: const Icon(Icons.copy),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: kod));
                    bildir(context, 'Davet kodu kopyalandı.');
                  },
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Tamam'),
        ),
      ],
    ),
  );
}

/// "Sunucu oluştur" ya da "Sunucuya katıl"; işlem bitince sunucu kimliğini döner.
Future<String?> sunucuEkle(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (_) => const _SunucuEkleDiyalogu(),
  );
}

class _SunucuEkleDiyalogu extends StatefulWidget {
  const _SunucuEkleDiyalogu();

  @override
  State<_SunucuEkleDiyalogu> createState() => _SunucuEkleDiyaloguState();
}

class _SunucuEkleDiyaloguState extends State<_SunucuEkleDiyalogu> {
  final _ad = TextEditingController();
  final _kod = TextEditingController();
  bool _katil = false;
  bool _bekliyor = false;
  String? _hata;

  @override
  void dispose() {
    _ad.dispose();
    _kod.dispose();
    super.dispose();
  }

  Future<void> _gonder() async {
    final servis = VeriServisi.ornek;
    if (!_katil && _ad.text.trim().length < 2) {
      setState(() => _hata = 'Sunucu adı en az 2 karakter olmalı.');
      return;
    }
    setState(() {
      _bekliyor = true;
      _hata = null;
    });
    try {
      final sid = _katil
          ? await servis.davetleKatil(_kod.text)
          : await servis.sunucuOlustur(_ad.text.trim());
      if (mounted) Navigator.pop(context, sid);
    } catch (e) {
      if (mounted) {
        setState(() {
          _hata = hataMetni(e);
          _bekliyor = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_katil ? 'Sunucuya katıl' : 'Sunucunu oluştur'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  label: Text('Oluştur'),
                  icon: Icon(Icons.add),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('Katıl'),
                  icon: Icon(Icons.login),
                ),
              ],
              selected: {_katil},
              onSelectionChanged: (s) => setState(() {
                _katil = s.first;
                _hata = null;
              }),
            ),
            const SizedBox(height: 18),
            Text(
              _katil
                  ? 'Arkadaşından aldığın 8 haneli davet kodunu yaz.'
                  : 'Arkadaşların ve takımın için bir yer aç. '
                        'İlk metin kanalı otomatik oluşur.',
              style: const TextStyle(color: Renk.soluk),
            ),
            const SizedBox(height: 12),
            if (_katil)
              TextField(
                key: const ValueKey('kod'),
                controller: _kod,
                autofocus: true,
                maxLength: 8,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(hintText: 'Örn. K7M2QX9A'),
                onSubmitted: (_) => _gonder(),
              )
            else
              TextField(
                key: const ValueKey('ad'),
                controller: _ad,
                autofocus: true,
                maxLength: 40,
                decoration: const InputDecoration(hintText: 'Sunucu adı'),
                onSubmitted: (_) => _gonder(),
              ),
            if (_hata != null)
              Text(_hata!, style: const TextStyle(color: Renk.tehlike)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: _bekliyor ? null : _gonder,
          child: Text(_katil ? 'Katıl' : 'Oluştur'),
        ),
      ],
    );
  }
}
