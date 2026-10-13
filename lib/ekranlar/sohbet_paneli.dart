import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../servis/modeller.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import 'ortak.dart';

class SohbetPaneli extends StatefulWidget {
  final Sunucu sunucu;
  final Kanal? kanal;
  final Profil profil;
  final Map<String, Profil> profiller;

  /// Telefonda başlıktaki menü/üye düğmeleri; geniş ekranda null.
  final VoidCallback? onMenu;
  final VoidCallback? onUyeler;

  const SohbetPaneli({
    super.key,
    required this.sunucu,
    required this.kanal,
    required this.profil,
    required this.profiller,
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

  @override
  void initState() {
    super.initState();
    final kanal = widget.kanal;
    if (kanal != null) {
      _mesajlar = VeriServisi.ornek.mesajlar(widget.sunucu.id, kanal.id);
    }
  }

  @override
  void dispose() {
    _metin.dispose();
    _odak.dispose();
    super.dispose();
  }

  Future<void> _gonder() async {
    final metin = _metin.text.trim();
    final kanal = widget.kanal;
    if (metin.isEmpty || kanal == null) return;
    _metin.clear();
    _odak.requestFocus();
    final tamam = await dene(
      context,
      () => VeriServisi.ornek.mesajGonder(
        widget.sunucu.id,
        kanal.id,
        metin,
        widget.profil.ad,
      ),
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

  Future<void> _mesajMenusu(Mesaj m) async {
    final benim = m.yazar == VeriServisi.ornek.uid;
    final silebilir = benim || widget.sunucu.sahip == VeriServisi.ornek.uid;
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
            if (silebilir)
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
      await dene(
        context,
        () => VeriServisi.ornek.mesajSil(widget.sunucu.id, widget.kanal!.id, m.id),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final kanal = widget.kanal;
    return Column(
      children: [
        _baslik(kanal),
        const Divider(),
        Expanded(
          child: kanal == null
              ? const Center(
                  child: Text(
                    'Bu sunucuda henüz kanal yok.',
                    style: TextStyle(color: Renk.soluk),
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
                    return _liste(kanal, durum.data!);
                  },
                ),
        ),
        if (kanal != null) _yazmaKutusu(kanal),
      ],
    );
  }

  Widget _baslik(Kanal? kanal) {
    return SizedBox(
      height: 52,
      child: Row(
        children: [
          const SizedBox(width: 8),
          if (widget.onMenu != null)
            IconButton(
              tooltip: 'Sunucular ve kanallar',
              icon: const Icon(Icons.menu),
              onPressed: widget.onMenu,
            )
          else
            const SizedBox(width: 8),
          const Icon(Icons.tag, color: Renk.soluk),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              kanal?.ad ?? widget.sunucu.ad,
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

  Widget _liste(Kanal kanal, List<Mesaj> mesajlar) {
    if (mesajlar.isEmpty) {
      return Align(
        alignment: Alignment.bottomLeft,
        child: SingleChildScrollView(child: _KanalBasi(kanal: kanal)),
      );
    }
    // Liste ters çevrili: en yeni mesaj en altta (index 0).
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.only(bottom: 12),
      itemCount: mesajlar.length + 1,
      itemBuilder: (context, i) {
        if (i == mesajlar.length) return _KanalBasi(kanal: kanal);
        final m = mesajlar[i];
        final onceki = i + 1 < mesajlar.length ? mesajlar[i + 1] : null;
        final yeniGun = onceki == null || !_ayniGun(onceki.zaman, m.zaman);
        // Aynı kişinin 5 dk içindeki ardışık mesajları tek blokta toplanır.
        final devam = !yeniGun &&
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

  Widget _yazmaKutusu(Kanal kanal) {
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
                  autofocus: true,
                  minLines: 1,
                  maxLines: 6,
                  maxLength: 2000,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  decoration: InputDecoration(
                    hintText: '#${kanal.ad} kanalına mesaj gönder',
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
  'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
  'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık',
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

class _KanalBasi extends StatelessWidget {
  final Kanal kanal;

  const _KanalBasi({required this.kanal});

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
            decoration: const BoxDecoration(
              color: Renk.yuzey,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.tag, size: 36),
          ),
          const SizedBox(height: 12),
          Text(
            '#${kanal.ad} kanalına hoş geldin!',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            '#${kanal.ad} kanalının başlangıcı burası.',
            style: const TextStyle(color: Renk.soluk),
          ),
        ],
      ),
    );
  }
}
