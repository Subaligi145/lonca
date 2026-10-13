# Lonca

Discord benzeri topluluk ve oyun sohbet uygulaması (Flutter + Firebase).

## Şu an çalışanlar (v0.1)
- E-posta/şifre ile kayıt, giriş, şifre sıfırlama; görünen ad değiştirme
- Sunucu oluşturma, 8 haneli davet koduyla katılma, ayrılma, silme
- Metin kanalları (sahip ekler/siler), gerçek zamanlı mesajlaşma
- Mesaj kopyalama/silme (yazan ya da sunucu sahibi), üye listesi, sunucu sahibi rozeti
- Geniş ekranda 4 sütun (sunucular | kanallar | sohbet | üyeler), telefonda çekmeceler
- Firestore güvenlik kuralları + 29 emülatör testi (`tool/kural_testi.py`)

## Çalıştırma
Şimdilik gerçek Firebase projesi yok; uygulama yerel emülatöre (`demo-lonca`) bağlanır.

    ./baslat.sh                      # emülatör + Chrome
    python tool/kural_testi.py       # emülatör açıkken kural testleri

## Yol haritası
1. Gerçek Firebase projesi + Hosting (web) yayını
2. Özel mesajlar (DM) ve arkadaş listesi
3. Çevrimiçi durumu, "yazıyor..." göstergesi, okunmamış mesaj sayıları
4. Sesli kanallar (WebRTC; LiveKit gibi bir SFU sunucusu gerekir)
5. Roller/izinler, atma/yasaklama, şikâyet sistemi
6. Görsel/dosya paylaşımı, emoji tepkileri, bildirimler (FCM)
