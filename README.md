# Lonca

Discord benzeri topluluk ve oyun sohbet uygulaması (Flutter + Firebase).

## Şu an çalışanlar (v0.1)
- E-posta/şifre ile kayıt, giriş, şifre sıfırlama; görünen ad değiştirme
- Sunucu oluşturma, 8 haneli davet koduyla katılma, ayrılma, silme
- Metin kanalları (sahip ekler/siler), gerçek zamanlı mesajlaşma
- Mesaj kopyalama/silme (yazan ya da sunucu sahibi), üye listesi, sunucu sahibi rozeti
- Geniş ekranda 4 sütun (sunucular | kanallar | sohbet | üyeler), telefonda çekmeceler
- Benzersiz kullanıcı adı (@etiket), kayıtta seçilir; eski hesaplara kurulum ekranı
- Arkadaşlık: kullanıcı adıyla ya da üye kartından istek, kabul/ret/geri çekme/çıkarma
- Özel mesajlar (yalnızca arkadaşlar arası), önizleme ve okunmamış noktası
- Çevrimiçi durumu (2 dakikada bir nabız, 3 dakika eşik), üye listesinde çevrimiçi/çevrimdışı
- Okunmamış göstergeleri: kanallarda kalın yazı + çentik, ana sayfa simgesinde rozet
- Firestore güvenlik kuralları + 63 emülatör testi (`tool/kural_testi.py`)

## Çalıştırma
Şimdilik gerçek Firebase projesi yok; uygulama yerel emülatöre (`demo-lonca`) bağlanır.

    ./baslat.sh                      # emülatör + Chrome
    python tool/kural_testi.py       # emülatör açıkken kural testleri
    python tool/ornek_veri.py        # örnek hesaplar/sunucu/DM yükler (hesaplar dosyanın başında)

Not: Emülatör modunda web'de oturum bilinçli olarak saklanmaz, sayfayı
yenileyince yeniden giriş gerekir (bkz. lib/main.dart). Gerçek projede oturum kalır.

## Yol haritası
1. Gerçek Firebase projesi + Hosting (web) yayını
2. "yazıyor..." göstergesi, sunucu simgesinde okunmamış noktası, engelleme
3. Sesli kanallar (WebRTC; LiveKit gibi bir SFU sunucusu gerekir)
4. Roller/izinler, atma/yasaklama, şikâyet sistemi
5. Görsel/dosya paylaşımı, emoji tepkileri, bildirimler (FCM)
