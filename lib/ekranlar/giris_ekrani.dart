import 'package:flutter/material.dart';

import '../servis/veri_servisi.dart';
import '../tema.dart';
import 'profil_kurulum.dart';

class GirisEkrani extends StatefulWidget {
  const GirisEkrani({super.key});

  @override
  State<GirisEkrani> createState() => _GirisEkraniState();
}

class _GirisEkraniState extends State<GirisEkrani> {
  final _form = GlobalKey<FormState>();
  final _ad = TextEditingController();
  final _eposta = TextEditingController();
  final _sifre = TextEditingController();
  final _etiket = TextEditingController();
  bool _kayit = false;
  bool _bekliyor = false;
  String? _hata;

  @override
  void dispose() {
    _ad.dispose();
    _eposta.dispose();
    _sifre.dispose();
    _etiket.dispose();
    super.dispose();
  }

  Future<void> _gonder() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _bekliyor = true;
      _hata = null;
    });
    try {
      final servis = VeriServisi.ornek;
      if (_kayit) {
        await servis.kayitOl(
          _eposta.text.trim(),
          _sifre.text,
          _ad.text.trim(),
          VeriServisi.etiketDuzelt(_etiket.text),
        );
      } else {
        await servis.girisYap(_eposta.text.trim(), _sifre.text);
      }
    } catch (e) {
      if (mounted) setState(() => _hata = hataMetni(e));
    } finally {
      if (mounted) setState(() => _bekliyor = false);
    }
  }

  Future<void> _sifremiUnuttum() async {
    final eposta = _eposta.text.trim();
    if (!eposta.contains('@')) {
      setState(() => _hata = 'Önce e-posta adresini yaz.');
      return;
    }
    try {
      await VeriServisi.ornek.sifreSifirla(eposta);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Şifre sıfırlama bağlantısı gönderildi.')),
      );
    } catch (e) {
      setState(() => _hata = hataMetni(e));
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
                    const _Logo(),
                    const SizedBox(height: 20),
                    Text(
                      _kayit ? 'Hesap oluştur' : 'Tekrar hoş geldin!',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _kayit
                          ? 'Loncana katıl, sohbete başla.'
                          : 'Arkadaşların seni bekliyor.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Renk.soluk),
                    ),
                    const SizedBox(height: 24),
                    if (_kayit) ...[
                      TextFormField(
                        controller: _ad,
                        decoration: const InputDecoration(
                          hintText: 'Görünen ad',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        maxLength: 32,
                        validator: (v) => (v ?? '').trim().length < 2
                            ? 'En az 2 karakter'
                            : null,
                      ),
                      const SizedBox(height: 4),
                      KullaniciAdiAlani(denetleyici: _etiket),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      controller: _eposta,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(
                        hintText: 'E-posta',
                        prefixIcon: Icon(Icons.alternate_email),
                      ),
                      validator: (v) => (v ?? '').contains('@')
                          ? null
                          : 'Geçerli bir e-posta yaz',
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _sifre,
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      decoration: const InputDecoration(
                        hintText: 'Şifre',
                        prefixIcon: Icon(Icons.lock_outline),
                      ),
                      validator: (v) =>
                          (v ?? '').length < 6 ? 'En az 6 karakter' : null,
                      onFieldSubmitted: (_) => _gonder(),
                    ),
                    if (!_kayit)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _sifremiUnuttum,
                          child: const Text('Şifremi unuttum'),
                        ),
                      )
                    else
                      const SizedBox(height: 16),
                    if (_hata != null) ...[
                      Text(
                        _hata!,
                        style: const TextStyle(color: Renk.tehlike),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                    ],
                    FilledButton(
                      onPressed: _bekliyor ? null : _gonder,
                      child: _bekliyor
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_kayit ? 'Kayıt ol' : 'Giriş yap'),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () => setState(() {
                        _kayit = !_kayit;
                        _hata = null;
                      }),
                      child: Text(
                        _kayit
                            ? 'Zaten hesabın var mı? Giriş yap'
                            : 'Hesabın yok mu? Kayıt ol',
                      ),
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

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Renk.vurgu, Color(0xFF4FB3FF)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Icon(Icons.shield_moon, color: Colors.white, size: 36),
        ),
        const SizedBox(height: 10),
        const Text(
          uygulamaAdi,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
          ),
        ),
      ],
    );
  }
}
