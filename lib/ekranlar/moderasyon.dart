import 'package:flutter/material.dart';

import '../servis/modeller.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import 'ortak.dart';

// ---------------------------------------------------------------------------
// Atma / yasaklama (onaylı)
// ---------------------------------------------------------------------------

Future<bool> uyeyiAt(
  BuildContext context,
  Sunucu sunucu,
  String hedef,
  String ad,
) async {
  if (!await onayla(
        context,
        baslik: '$ad sunucudan atılsın mı?',
        metin: 'Yeni bir davet koduyla tekrar katılabilir.',
        eylem: 'At',
      ) ||
      !context.mounted) {
    return false;
  }
  final tamam = await dene(
    context,
    () => VeriServisi.ornek.uyeAt(sunucu.id, hedef),
  );
  if (tamam && context.mounted) bildir(context, '$ad sunucudan atıldı.');
  return tamam;
}

Future<bool> uyeyiYasakla(
  BuildContext context,
  Sunucu sunucu,
  String hedef,
  String ad,
) async {
  if (!await onayla(
        context,
        baslik: '$ad yasaklansın mı?',
        metin:
            'Sunucudan atılır ve yasak kaldırılana kadar davet koduyla '
            'geri katılamaz.',
        eylem: 'Yasakla',
      ) ||
      !context.mounted) {
    return false;
  }
  final tamam = await dene(
    context,
    () => VeriServisi.ornek.yasakla(sunucu, hedef),
  );
  if (tamam && context.mounted) bildir(context, '$ad yasaklandı.');
  return tamam;
}

String _kisaZaman(DateTime? t) {
  if (t == null) return '';
  String iki(int n) => n.toString().padLeft(2, '0');
  return '${iki(t.day)}.${iki(t.month)} ${iki(t.hour)}:${iki(t.minute)}';
}

Widget _bosDurum(String metin) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 32),
  child: Center(
    heightFactor: 1,
    child: Text(metin, style: const TextStyle(color: Renk.soluk)),
  ),
);

// ---------------------------------------------------------------------------
// Şikâyetler (moderatör+)
// ---------------------------------------------------------------------------

Future<void> sikayetleriGoster(
  BuildContext context, {
  required Sunucu sunucu,
  required List<Kanal> kanallar,
  required ProfilDeposu profiller,
}) => showDialog(
  context: context,
  builder: (_) => _SikayetDiyalogu(
    sunucu: sunucu,
    kanallar: kanallar,
    profiller: profiller,
  ),
);

class _SikayetDiyalogu extends StatefulWidget {
  final Sunucu sunucu;
  final List<Kanal> kanallar;
  final ProfilDeposu profiller;

  const _SikayetDiyalogu({
    required this.sunucu,
    required this.kanallar,
    required this.profiller,
  });

  @override
  State<_SikayetDiyalogu> createState() => _SikayetDiyaloguState();
}

class _SikayetDiyaloguState extends State<_SikayetDiyalogu> {
  late final _akis = VeriServisi.ornek.sikayetler(widget.sunucu.id);

  String _ad(String uid) => widget.profiller[uid]?.ad ?? '…';

  String _kanalAdi(String kid) {
    for (final k in widget.kanallar) {
      if (k.id == kid) return '#${k.ad}';
    }
    return '#silinmiş-kanal';
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Şikâyetler'),
      contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      content: SizedBox(
        width: 480,
        child: StreamBuilder<List<Sikayet>>(
          stream: _akis,
          builder: (context, durum) {
            if (durum.hasError) return _bosDurum(hataMetni(durum.error!));
            final liste = durum.data;
            if (liste == null) {
              return const SizedBox(
                height: 120,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (liste.isEmpty) return _bosDurum('Açık şikâyet yok.');
            widget.profiller.izle([
              for (final s in liste) ...[s.hedef, s.sikayetEden],
            ]);
            return ListenableBuilder(
              listenable: widget.profiller,
              builder: (context, _) => ListView.separated(
                shrinkWrap: true,
                itemCount: liste.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) => _kart(liste[i]),
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Kapat'),
        ),
      ],
    );
  }

  Widget _kart(Sikayet k) {
    final s = widget.sunucu;
    final servis = VeriServisi.ornek;
    final atilabilir =
        s.uyeler.contains(k.hedef) && s.ustunMu(servis.uid, k.hedef);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      decoration: BoxDecoration(
        color: Renk.yuzey,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(uid: k.hedef, ad: _ad(k.hedef), boyut: 28),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  _ad(k.hedef),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: avatarRengi(k.hedef),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${_kanalAdi(k.kanal)} · ${_kisaZaman(k.zaman)}',
                style: const TextStyle(color: Renk.soluk, fontSize: 12),
              ),
            ],
          ),
          Container(
            margin: const EdgeInsets.symmetric(vertical: 8),
            padding: const EdgeInsets.only(left: 10),
            decoration: const BoxDecoration(
              border: Border(left: BorderSide(color: Renk.cizgi, width: 3)),
            ),
            child: Text(k.metin),
          ),
          Text(
            'Şikâyet eden: ${_ad(k.sikayetEden)}'
            '${k.sebep.isEmpty ? '' : ' · Sebep: ${k.sebep}'}',
            style: const TextStyle(color: Renk.soluk, fontSize: 12),
          ),
          Wrap(
            alignment: WrapAlignment.end,
            children: [
              TextButton(
                onPressed: () => dene(context, () => servis.sikayetKapat(s, k)),
                child: const Text('Yoksay'),
              ),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Renk.tehlike),
                onPressed: () => dene(
                  context,
                  () => servis.sikayetKapat(s, k, mesajiSil: true),
                ),
                child: const Text('Mesajı sil'),
              ),
              if (atilabilir)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Renk.tehlike),
                  onPressed: () => uyeyiAt(context, s, k.hedef, _ad(k.hedef)),
                  child: const Text('Üyeyi at'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Yasaklı üyeler (moderatör+ görür, yönetici+ kaldırır)
// ---------------------------------------------------------------------------

Future<void> yasaklilariGoster(
  BuildContext context, {
  required Sunucu sunucu,
  required ProfilDeposu profiller,
}) => showDialog(
  context: context,
  builder: (_) => _YasakDiyalogu(sunucu: sunucu, profiller: profiller),
);

class _YasakDiyalogu extends StatefulWidget {
  final Sunucu sunucu;
  final ProfilDeposu profiller;

  const _YasakDiyalogu({required this.sunucu, required this.profiller});

  @override
  State<_YasakDiyalogu> createState() => _YasakDiyaloguState();
}

class _YasakDiyaloguState extends State<_YasakDiyalogu> {
  late final _akis = VeriServisi.ornek.yasaklilar(widget.sunucu.id);

  @override
  Widget build(BuildContext context) {
    final kaldirabilir =
        widget.sunucu.rol(VeriServisi.ornek.uid) >= Rol.yonetici;
    return AlertDialog(
      title: const Text('Yasaklı üyeler'),
      content: SizedBox(
        width: 400,
        child: StreamBuilder<List<Yasak>>(
          stream: _akis,
          builder: (context, durum) {
            if (durum.hasError) return _bosDurum(hataMetni(durum.error!));
            final liste = durum.data;
            if (liste == null) {
              return const SizedBox(
                height: 120,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (liste.isEmpty) return _bosDurum('Yasaklı kimse yok.');
            widget.profiller.izle([
              for (final y in liste) ...[y.uid, y.yasaklayan],
            ]);
            return ListenableBuilder(
              listenable: widget.profiller,
              builder: (context, _) => ListView(
                shrinkWrap: true,
                children: [for (final y in liste) _satir(y, kaldirabilir)],
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Kapat'),
        ),
      ],
    );
  }

  Widget _satir(Yasak y, bool kaldirabilir) {
    final ad = widget.profiller[y.uid]?.ad ?? '…';
    final yasaklayan = widget.profiller[y.yasaklayan]?.ad ?? '…';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Avatar(uid: y.uid, ad: ad, boyut: 34),
      title: Text(ad, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '$yasaklayan yasakladı · ${_kisaZaman(y.zaman)}',
        style: const TextStyle(color: Renk.soluk, fontSize: 12),
      ),
      trailing: kaldirabilir
          ? TextButton(
              onPressed: () => dene(
                context,
                () => VeriServisi.ornek.yasagiKaldir(widget.sunucu.id, y.uid),
              ),
              child: const Text('Yasağı kaldır'),
            )
          : null,
    );
  }
}
