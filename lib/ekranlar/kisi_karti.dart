import 'package:flutter/material.dart';

import '../servis/modeller.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import 'ortak.dart';

/// Üye listesinden (ya da DM başlığından) bir kişiye dokununca açılan kart:
/// arkadaşlık durumu, "Mesaj gönder" / "Arkadaş ekle" ve engelleme.
Future<void> kisiKartiGoster(
  BuildContext context, {
  required Profil profil,
  required Arkadaslik? iliski,
  required bool engelli,
  required ValueChanged<String> onMesaj,
}) {
  return showDialog(
    context: context,
    builder: (context) => _KisiKarti(
      profil: profil,
      iliski: iliski,
      engelli: engelli,
      onMesaj: (uid) {
        Navigator.pop(context);
        onMesaj(uid);
      },
    ),
  );
}

class _KisiKarti extends StatelessWidget {
  final Profil profil;
  final Arkadaslik? iliski;
  final bool engelli;
  final ValueChanged<String> onMesaj;

  const _KisiKarti({
    required this.profil,
    required this.iliski,
    required this.engelli,
    required this.onMesaj,
  });

  Future<void> _engelle(BuildContext context) async {
    final servis = VeriServisi.ornek;
    if (!await onayla(
          context,
          baslik: '${profil.ad} engellensin mi?',
          metin:
              'Arkadaşlığınız ve bekleyen istekler silinir, birbirinize '
              'istek ve özel mesaj gönderemezsiniz. Sunuculardaki mesajları '
              'senin için gizlenir. Engellendiği kendisine bildirilmez.',
          eylem: 'Engelle',
        ) ||
        !context.mounted) {
      return;
    }
    if (await dene(
          context,
          () => servis.engelle(profil.uid, iliskiId: iliski?.id),
        ) &&
        context.mounted) {
      bildir(context, '${profil.ad} engellendi.');
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ben = VeriServisi.ornek.uid;
    final kendim = profil.uid == ben;
    final i = iliski;
    return Dialog(
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(height: 72, color: avatarRengi(profil.uid)),
                Positioned(
                  left: 16,
                  top: 30,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Renk.panel,
                      shape: BoxShape.circle,
                    ),
                    child: Avatar(
                      uid: profil.uid,
                      ad: profil.ad,
                      boyut: 76,
                      cevrimici: profil.cevrimici,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 50),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profil.ad,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (profil.etiket != null)
                    Text(
                      '@${profil.etiket}',
                      style: const TextStyle(color: Renk.soluk),
                    ),
                  const SizedBox(height: 6),
                  Text(
                    profil.cevrimici ? 'Çevrimiçi' : 'Çevrimdışı',
                    style: TextStyle(
                      color: profil.cevrimici ? Renk.cevrim : Renk.soluk,
                      fontSize: 13,
                    ),
                  ),
                  if (!kendim && engelli) ...[
                    const SizedBox(height: 18),
                    const Text(
                      'Bu kullanıcıyı engelledin.',
                      style: TextStyle(color: Renk.soluk),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        if (await dene(
                              context,
                              () => VeriServisi.ornek.engeliKaldir(profil.uid),
                            ) &&
                            context.mounted) {
                          Navigator.pop(context);
                        }
                      },
                      icon: const Icon(Icons.lock_open),
                      label: const Text('Engeli kaldır'),
                    ),
                  ] else if (!kendim) ...[
                    const SizedBox(height: 18),
                    if (i != null && i.kabul)
                      FilledButton.icon(
                        onPressed: () => onMesaj(profil.uid),
                        icon: const Icon(Icons.chat_bubble_outline),
                        label: const Text('Mesaj gönder'),
                      )
                    else if (i != null && i.gelenIstek(ben))
                      FilledButton.icon(
                        onPressed: () async {
                          if (await dene(
                                context,
                                () => VeriServisi.ornek.istegiKabulEt(i.id),
                              ) &&
                              context.mounted) {
                            Navigator.pop(context);
                          }
                        },
                        icon: const Icon(Icons.check),
                        label: const Text('Arkadaşlık isteğini kabul et'),
                      )
                    else if (i != null)
                      const OutlinedButton(
                        onPressed: null,
                        child: Text('Arkadaşlık isteği gönderildi'),
                      )
                    else
                      FilledButton.icon(
                        onPressed: () async {
                          if (await dene(
                                context,
                                () => VeriServisi.ornek.istekGonder(profil.uid),
                              ) &&
                              context.mounted) {
                            bildir(context, 'Arkadaşlık isteği gönderildi.');
                            Navigator.pop(context);
                          }
                        },
                        icon: const Icon(Icons.person_add_alt),
                        label: const Text('Arkadaş ekle'),
                      ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: Renk.tehlike,
                      ),
                      onPressed: () => _engelle(context),
                      icon: const Icon(Icons.block, size: 18),
                      label: const Text('Engelle'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
