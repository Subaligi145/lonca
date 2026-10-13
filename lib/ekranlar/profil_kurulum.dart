import 'package:flutter/material.dart';

import '../servis/modeller.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';

/// Profili ya da kullanıcı adı olmayan hesaplar için tek seferlik kurulum.
/// (Kayıt sırasında ad başkası tarafından kapıldıysa da buraya düşülür.)
class ProfilKurulum extends StatefulWidget {
  final Profil? mevcut;

  const ProfilKurulum({super.key, this.mevcut});

  @override
  State<ProfilKurulum> createState() => _ProfilKurulumState();
}

class _ProfilKurulumState extends State<ProfilKurulum> {
  final _form = GlobalKey<FormState>();
  late final _ad = TextEditingController(text: widget.mevcut?.ad ?? '');
  final _etiket = TextEditingController();
  bool _bekliyor = false;
  String? _hata;

  @override
  void dispose() {
    _ad.dispose();
    _etiket.dispose();
    super.dispose();
  }

  Future<void> _kaydet() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _bekliyor = true;
      _hata = null;
    });
    try {
      await VeriServisi.ornek.profilTamamla(
        _ad.text.trim(),
        VeriServisi.etiketDuzelt(_etiket.text),
      );
    } catch (e) {
      if (mounted) setState(() => _hata = hataMetni(e));
    } finally {
      if (mounted) setState(() => _bekliyor = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Renk.zemin,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: Renk.panel,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Renk.cizgi),
              ),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(
                      Icons.alternate_email,
                      size: 48,
                      color: Renk.vurguAcik,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Kullanıcı adını seç',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Arkadaşların seni bu adla bulup ekleyecek. '
                      'Sonradan değiştirilemez.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Renk.soluk),
                    ),
                    const SizedBox(height: 22),
                    TextFormField(
                      controller: _ad,
                      maxLength: 32,
                      decoration: const InputDecoration(
                        hintText: 'Görünen ad',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                      validator: (v) => (v ?? '').trim().length < 2
                          ? 'En az 2 karakter'
                          : null,
                    ),
                    const SizedBox(height: 4),
                    KullaniciAdiAlani(denetleyici: _etiket),
                    const SizedBox(height: 16),
                    if (_hata != null) ...[
                      Text(
                        _hata!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Renk.tehlike),
                      ),
                      const SizedBox(height: 12),
                    ],
                    FilledButton(
                      onPressed: _bekliyor ? null : _kaydet,
                      child: const Text('Devam et'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => VeriServisi.ornek.cikisYap(),
                      child: const Text('Çıkış yap'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Kayıt ve kurulum ekranlarında ortak "@kullanıcı adı" alanı.
class KullaniciAdiAlani extends StatelessWidget {
  final TextEditingController denetleyici;

  const KullaniciAdiAlani({super.key, required this.denetleyici});

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: denetleyici,
      maxLength: 20,
      autocorrect: false,
      decoration: const InputDecoration(
        hintText: 'kullanici_adi',
        prefixIcon: Icon(Icons.alternate_email),
        helperText: 'Küçük harf, rakam, _ ve . kullanılabilir',
        helperStyle: TextStyle(color: Renk.soluk),
      ),
      validator: (v) =>
          VeriServisi.etiketHatasi(VeriServisi.etiketDuzelt(v ?? '')),
    );
  }
}
