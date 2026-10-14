# Lonca

Discord benzeri topluluk ve oyun sohbet uygulaması (Flutter + Firebase).

Canlı (web): https://lonca-sohbet.web.app

## Şu an çalışanlar
- E-posta/şifre ile kayıt, giriş, şifre sıfırlama; görünen ad değiştirme
- Sunucu oluşturma, 8 haneli davet koduyla katılma, ayrılma, silme
- Metin kanalları (sahip ekler/siler), gerçek zamanlı mesajlaşma
- Mesaj kopyalama/silme (yazan ya da moderatör+), üye listesi ve rol rozetleri
- Geniş ekranda 4 sütun (sunucular | kanallar | sohbet | üyeler), telefonda çekmeceler
- Benzersiz kullanıcı adı (@etiket), kayıtta seçilir; eski hesaplara kurulum ekranı
- Arkadaşlık: kullanıcı adıyla ya da üye kartından istek, kabul/ret/geri çekme/çıkarma
- Özel mesajlar (yalnızca arkadaşlar arası), önizleme ve okunmamış noktası
- Çevrimiçi durumu (2 dakikada bir nabız, 3 dakika eşik), üye listesinde çevrimiçi/çevrimdışı
- Okunmamış göstergeleri: kanallarda kalın yazı + çentik, sunucu simgesinde nokta,
  ana sayfa simgesinde rozet
- "X yazıyor…" göstergesi (kanal ve özel mesajlarda)
- Engelleme: gizli engel listesi, iki yönlü istek/DM engeli, sunucuda mesajları gizleme
- Roller: sahip > yönetici > moderatör > üye (rolü sahip verir, üye kartından)
  - moderatör: mesaj siler, kendinden düşük üyeyi atar, şikâyetleri yönetir
  - yönetici: + kanal ve sunucu adı yönetimi, yasaklama / yasak kaldırma
- Atma (davetle dönebilir) ve yasaklama (davet koduyla dönemez), "Yasaklı üyeler" listesi
- Mesaj şikâyeti: sunucu moderatörlerine gider; yoksay / mesajı sil / üyeyi at
  (özel mesajlarda şikâyet yok, engelleme var)
- Firestore güvenlik kuralları + 141 emülatör testi (`tool/kural_testi.py`)

## Çalıştırma
Geliştirirken uygulama varsayılan olarak yerel emülatöre (`demo-lonca`) bağlanır.

    ./baslat.sh                      # emülatör + Chrome
    python tool/kural_testi.py       # emülatör açıkken kural testleri
    python tool/ornek_veri.py        # örnek hesaplar/sunucu/DM yükler (hesaplar dosyanın başında)

Not: Emülatör modunda web'de oturum bilinçli olarak saklanmaz, sayfayı
yenileyince yeniden giriş gerekir (bkz. lib/main.dart). Gerçek projede oturum kalır.

## Yayınlama
Gerçek proje `lonca-sohbet` (`.firebaserc` içinde `canli` takma adı):

    firebase deploy --only firestore:rules --project canli
    flutter build web --release --dart-define=EMULATOR=false
    firebase deploy --only hosting --project canli

Kuralları değiştirince önce emülatörde `tool/kural_testi.py` çalıştır.

## Yol haritası
1. Sesli kanallar (WebRTC; LiveKit gibi bir SFU sunucusu gerekir)
2. Görsel/dosya paylaşımı, emoji tepkileri, bildirimler (FCM)
3. Android sürümü (gerçek projeye Android uygulaması kaydı)
4. Özel roller (ad/renk/izin seçilebilen), süreli susturma, denetim kaydı
