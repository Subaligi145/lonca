"""Firestore güvenlik kurallarını emülatörde dener.

Önce: firebase.exe emulators:start --only auth,firestore --project demo-lonca
Sonra: python tool/kural_testi.py
"""
import json
import sys
import urllib.error
import urllib.request

PROJE = "demo-lonca"
AUTH = "http://127.0.0.1:9099"
FS = "http://127.0.0.1:8188"
KOK = f"projects/{PROJE}/databases/(default)/documents"


def istek(yontem, url, govde=None, token=None):
    veri = json.dumps(govde).encode() if govde is not None else None
    r = urllib.request.Request(url, data=veri, method=yontem)
    r.add_header("Content-Type", "application/json")
    if token:
        r.add_header("Authorization", f"Bearer {token}")
    try:
        with urllib.request.urlopen(r) as y:
            return y.status, json.loads(y.read() or b"{}")
    except urllib.error.HTTPError as h:
        return h.code, json.loads(h.read() or b"{}")


SAHTE_ZAMAN = object()  # sunucu saati yerine elle yazılmış eski bir tarih


def deger(v):
    if v is None:
        return {"nullValue": None}
    if v is SAHTE_ZAMAN:
        return {"timestampValue": "2020-01-01T00:00:00Z"}
    if isinstance(v, dict):
        return {"mapValue": {"fields": alanlar(v)}}
    if isinstance(v, bool):
        return {"booleanValue": v}
    if isinstance(v, int):
        return {"integerValue": str(v)}
    if isinstance(v, str):
        return {"stringValue": v}
    if isinstance(v, list):
        return {"arrayValue": {"values": [deger(x) for x in v]}}
    raise TypeError(v)


def alanlar(d):
    return {k: deger(v) for k, v in d.items()}


def kullanici(eposta):
    _, y = istek("POST", f"{AUTH}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=x",
                 {"email": eposta, "password": "sifre123", "returnSecureToken": True})
    return y["localId"], y["idToken"]


def yaz(token, yollar_ve_veri, sunucu_zamani=(), dizi_ekle=None, guncelle=False, sil=(),
        guncellenecek=(), maske=None):
    """Tek bir commit (batch) gönderir; HTTP durum kodunu döner.
    guncelle=True hepsini, guncellenecek=[yol] yalnızca o belgeleri günceller.
    maske={yol: [alan]} güncelleme maskesini elle verir (ör. harita anahtarı silmek)."""
    yazimlar = []
    for yol, veri in yollar_ve_veri:
        guncelle_bu = guncelle or yol in guncellenecek
        w = {"update": {"name": f"{KOK}/{yol}", "fields": alanlar(veri)}}
        donusum = [{"fieldPath": a, "setToServerValue": "REQUEST_TIME"}
                   for (y2, a) in sunucu_zamani if y2 == yol]
        if dizi_ekle and dizi_ekle[0] == yol:
            donusum.append({"fieldPath": dizi_ekle[1],
                            "appendMissingElements": {"values": [deger(dizi_ekle[2])]}})
        if donusum:
            w["updateTransforms"] = donusum
        if guncelle_bu:
            w["updateMask"] = {"fieldPaths": (maske or {}).get(yol, list(veri.keys()))}
            w["currentDocument"] = {"exists": True}
        yazimlar.append(w)
    for yol in sil:
        yazimlar.append({"delete": f"{KOK}/{yol}"})
    s, _ = istek("POST", f"{FS}/v1/projects/{PROJE}/databases/(default)/documents:commit",
                 {"writes": yazimlar}, token)
    return s


def oku(token, yol):
    s, _ = istek("GET", f"{FS}/v1/{KOK}/{yol}", token=token)
    return s


def sorgu(token, koleksiyon, alan, op, v, ust=""):
    govde = {"structuredQuery": {
        "from": [{"collectionId": koleksiyon}],
        "where": {"fieldFilter": {"field": {"fieldPath": alan}, "op": op, "value": deger(v)}},
    }}
    yol = f"{FS}/v1/{KOK}{'/' + ust if ust else ''}:runQuery"
    s, _ = istek("POST", yol, govde, token)
    return s


sonuclar = []


def bekle(ad, durum, izinli):
    tamam = (durum == 200) == izinli
    sonuclar.append(tamam)
    print(("GEÇTİ " if tamam else "KALDI ") + ad + f" (HTTP {durum})")


def main():
    istek("DELETE", f"{FS}/emulator/v1/projects/{PROJE}/databases/(default)/documents")
    istek("DELETE", f"{AUTH}/emulator/v1/projects/{PROJE}/accounts")

    ali, t_ali = kullanici("ali@test.com")
    ayse, t_ayse = kullanici("ayse@test.com")
    kotu, t_kotu = kullanici("kotu@test.com")

    bekle("profil oluşturma (kendi)",
          yaz(t_ali, [(f"kullanicilar/{ali}", {"ad": "Ali"})]), True)
    bekle("başkasının profilini yazma",
          yaz(t_kotu, [(f"kullanicilar/{ali}", {"ad": "Hack"})]), False)
    yaz(t_ayse, [(f"kullanicilar/{ayse}", {"ad": "Ayşe"})])
    yaz(t_kotu, [(f"kullanicilar/{kotu}", {"ad": "Kötü"})])

    kod = "K7M2QX9A"
    sunucu = {"ad": "Gece Baskını", "sahip": ali, "davetKodu": kod, "uyeler": [ali]}
    bekle("sunucu + davet + kanal tek batch",
          yaz(t_ali, [("sunucular/s1", sunucu),
                      (f"davetler/{kod}", {"sunucuId": "s1"}),
                      ("sunucular/s1/kanallar/k1", {"ad": "genel", "sira": 0})]), True)
    bekle("başkası adına sunucu açma",
          yaz(t_kotu, [("sunucular/s2", {**sunucu, "sahip": ali})]), False)
    bekle("başka sunucuya sahte davet kodu bağlama",
          yaz(t_kotu, [("davetler/ZZZZZZZZ", {"sunucuId": "s1"})]), False)

    bekle("üye olmayan sunucuyu okuyamaz", oku(t_ayse, "sunucular/s1"), False)
    bekle("üye olmayan kanalları okuyamaz", oku(t_ayse, "sunucular/s1/kanallar/k1"), False)
    bekle("davet kodunu bilen okuyabilir", oku(t_ayse, f"davetler/{kod}"), True)
    bekle("davetleri listeleyemez", sorgu(t_ayse, "davetler", "sunucuId", "EQUAL", "s1"), False)

    bekle("yanlış kodla katılamaz",
          yaz(t_kotu, [("sunucular/s1", {"sonKod": "YANLIS00"})],
              dizi_ekle=("sunucular/s1", "uyeler", kotu), guncelle=True), False)
    bekle("doğru kodla katılır",
          yaz(t_ayse, [("sunucular/s1", {"sonKod": kod})],
              dizi_ekle=("sunucular/s1", "uyeler", ayse), guncelle=True), True)
    bekle("üye sunucuyu okur", oku(t_ayse, "sunucular/s1"), True)
    bekle("üye 'sunucularım' sorgusu",
          sorgu(t_ayse, "sunucular", "uyeler", "ARRAY_CONTAINS", ayse), True)
    bekle("başkasının sunucularını sorgulayamaz",
          sorgu(t_kotu, "sunucular", "uyeler", "ARRAY_CONTAINS", ali), False)

    bekle("üye mesaj yazar",
          yaz(t_ayse, [("sunucular/s1/kanallar/k1/mesajlar/m1",
                        {"yazar": ayse, "yazarAd": "Ayşe", "metin": "selam"})],
              sunucu_zamani=[("sunucular/s1/kanallar/k1/mesajlar/m1", "zaman")]), True)
    bekle("başkası adına mesaj yazamaz",
          yaz(t_ayse, [("sunucular/s1/kanallar/k1/mesajlar/m2",
                        {"yazar": ali, "yazarAd": "Ali", "metin": "ben aliyim"})],
              sunucu_zamani=[("sunucular/s1/kanallar/k1/mesajlar/m2", "zaman")]), False)
    bekle("sahte görünen adla mesaj yazamaz",
          yaz(t_ayse, [("sunucular/s1/kanallar/k1/mesajlar/m3",
                        {"yazar": ayse, "yazarAd": "Ali", "metin": "x"})],
              sunucu_zamani=[("sunucular/s1/kanallar/k1/mesajlar/m3", "zaman")]), False)
    bekle("üye olmayan mesaj yazamaz",
          yaz(t_kotu, [("sunucular/s1/kanallar/k1/mesajlar/m4",
                        {"yazar": kotu, "yazarAd": "Kötü", "metin": "spam"})],
              sunucu_zamani=[("sunucular/s1/kanallar/k1/mesajlar/m4", "zaman")]), False)
    bekle("2000 karakterden uzun mesaj reddedilir",
          yaz(t_ayse, [("sunucular/s1/kanallar/k1/mesajlar/m5",
                        {"yazar": ayse, "yazarAd": "Ayşe", "metin": "a" * 2001})],
              sunucu_zamani=[("sunucular/s1/kanallar/k1/mesajlar/m5", "zaman")]), False)
    bekle("üye olmayan mesajları okuyamaz",
          sorgu(t_kotu, "mesajlar", "yazar", "EQUAL", ayse, "sunucular/s1/kanallar/k1"), False)

    bekle("üye kanal açamaz",
          yaz(t_ayse, [("sunucular/s1/kanallar/k2", {"ad": "benim", "sira": 1})]), False)
    bekle("sahip kanal açar",
          yaz(t_ali, [("sunucular/s1/kanallar/k2", {"ad": "oyun", "sira": 1})]), True)
    bekle("üye sunucu adını değiştiremez",
          yaz(t_ayse, [("sunucular/s1", {"ad": "Benim"})], guncelle=True), False)
    bekle("üye kendini sahip yapamaz",
          yaz(t_ayse, [("sunucular/s1", {"sahip": ayse})], guncelle=True), False)
    bekle("sahip mesajı silebilir (moderasyon)",
          yaz(t_ali, [], sil=["sunucular/s1/kanallar/k1/mesajlar/m1"]), True)
    bekle("üye sunucudan ayrılır",
          yaz(t_ayse, [("sunucular/s1", {"uyeler": [ali]})], guncelle=True), True)
    bekle("ayrılan artık okuyamaz", oku(t_ayse, "sunucular/s1"), False)
    bekle("üye olmayan sunucuyu silemez", yaz(t_kotu, [], sil=["sunucular/s1"]), False)
    bekle("sahip sunucuyu siler",
          yaz(t_ali, [], sil=["sunucular/s1/kanallar/k1", "sunucular/s1/kanallar/k2",
                              f"davetler/{kod}", "sunucular/s1"]), True)

    # ---------- Kullanıcı adları ----------
    can, t_can = kullanici("can@test.com")
    bekle("profil + kullanıcı adı tek batch",
          yaz(t_can, [(f"kullanicilar/{can}", {"ad": "Can", "etiket": "can_42"}),
                      ("kullaniciAdlari/can_42", {"uid": can})]), True)
    bekle("başkasının kullanıcı adını kapamaz",
          yaz(t_kotu, [(f"kullanicilar/{kotu}", {"etiket": "can_42"}),
                       ("kullaniciAdlari/can_42", {"uid": kotu})], guncellenecek=[f"kullanicilar/{kotu}"]), False)
    bekle("profile işlenmeyen kullanıcı adı açılamaz",
          yaz(t_kotu, [("kullaniciAdlari/bosta", {"uid": kotu})]), False)
    bekle("geçersiz karakterli kullanıcı adı reddedilir",
          yaz(t_kotu, [(f"kullanicilar/{kotu}", {"etiket": "Büyük Harf"}),
                       ("kullaniciAdlari/Büyük Harf", {"uid": kotu})], guncellenecek=[f"kullanicilar/{kotu}"]), False)
    bekle("eski hesap kullanıcı adını sonradan seçer",
          yaz(t_ayse, [(f"kullanicilar/{ayse}", {"etiket": "ayse"}),
                       ("kullaniciAdlari/ayse", {"uid": ayse})], guncellenecek=[f"kullanicilar/{ayse}"]), True)
    bekle("kullanıcı adı bir kez seçildikten sonra değişmez",
          yaz(t_ayse, [(f"kullanicilar/{ayse}", {"etiket": "ayse2"}),
                       ("kullaniciAdlari/ayse2", {"uid": ayse})], guncellenecek=[f"kullanicilar/{ayse}"]), False)
    bekle("girişsiz biri ad uygunluğunu sorgulayabilir",
          oku(None, "kullaniciAdlari/can_42"), True)

    # ---------- Çevrimiçi ve okunmamış ----------
    bekle("nabız (sunucu saati) yazılır",
          yaz(t_can, [(f"kullanicilar/{can}", {})], guncelle=True,
              sunucu_zamani=[(f"kullanicilar/{can}", "sonGorulme")]), True)
    bekle("sahte 'son görülme' yazılamaz",
          yaz(t_can, [(f"kullanicilar/{can}", {"sonGorulme": SAHTE_ZAMAN})], guncelle=True), False)

    yaz(t_ali, [("sunucular/s3", {**sunucu, "davetKodu": "QQQQ2222"}),
                ("davetler/QQQQ2222", {"sunucuId": "s3"}),
                ("sunucular/s3/kanallar/k1", {"ad": "genel", "sira": 0})])
    yaz(t_can, [("sunucular/s3", {"sonKod": "QQQQ2222"})],
        dizi_ekle=("sunucular/s3", "uyeler", can), guncelle=True)
    def kanal_mesaji(token, uid, ad, mid, kanal="k1", sunucu_kanal=None):
        """Mesaj + sunucunun kanalSon zamanı tek batch (istemcinin yaptığı gibi)."""
        sk = sunucu_kanal or kanal
        return yaz(token, [(f"sunucular/s3/kanallar/{kanal}/mesajlar/{mid}",
                            {"yazar": uid, "yazarAd": ad, "metin": "selam"}),
                           ("sunucular/s3", {"sonKanal": sk})],
                   guncellenecek=["sunucular/s3"],
                   maske={"sunucular/s3": ["sonKanal", f"kanalSon.{sk}"]},
                   sunucu_zamani=[(f"sunucular/s3/kanallar/{kanal}/mesajlar/{mid}", "zaman"),
                                  ("sunucular/s3", f"kanalSon.{sk}")])

    bekle("üye mesajla birlikte sunucunun kanalSon'unu günceller",
          kanal_mesaji(t_can, can, "Can", "m1"), True)
    bekle("var olmayan kanal için kanalSon yazılamaz",
          kanal_mesaji(t_can, can, "Can", "m2", sunucu_kanal="yok"), False)
    bekle("kanalSon'a elle (eski) zaman yazılamaz",
          yaz(t_can, [("sunucular/s3", {"sonKanal": "k1", "kanalSon": {"k1": SAHTE_ZAMAN}})],
              guncelle=True), False)
    bekle("üye kanalSon kılıfıyla sunucu adını değiştiremez",
          yaz(t_can, [("sunucular/s3", {"sonKanal": "k1", "ad": "hack"})],
              guncelle=True, sunucu_zamani=[("sunucular/s3", "kanalSon.k1")]), False)
    bekle("üye olmayan kanalSon'u oynatamaz",
          yaz(t_kotu, [("sunucular/s3", {"sonKanal": "k1"})], guncelle=True,
              maske={"sunucular/s3": ["sonKanal", "kanalSon.k1"]},
              sunucu_zamani=[("sunucular/s3", "kanalSon.k1")]), False)
    bekle("üye kanal belgesine dokunamaz",
          yaz(t_can, [("sunucular/s3/kanallar/k1", {"sonMesaj": SAHTE_ZAMAN})], guncelle=True), False)
    bekle("üye kanalSon'dan anahtar silemez",
          yaz(t_can, [("sunucular/s3", {})], guncelle=True,
              maske={"sunucular/s3": ["kanalSon.k1"]}), False)
    bekle("sahip kanalı silerken kanalSon anahtarını da siler",
          yaz(t_ali, [("sunucular/s3", {})], guncellenecek=["sunucular/s3"],
              maske={"sunucular/s3": ["kanalSon.k1"]}, sil=["sunucular/s3/kanallar/k1"]), True)
    yaz(t_ali, [("sunucular/s3/kanallar/k1", {"ad": "genel", "sira": 0})])

    # ---------- Yazıyor göstergesi ----------
    bekle("üye 'yazıyor' işaretini koyar",
          yaz(t_can, [(f"sunucular/s3/kanallar/k1/yazanlar/{can}", {})],
              sunucu_zamani=[(f"sunucular/s3/kanallar/k1/yazanlar/{can}", "zaman")]), True)
    bekle("başkası adına 'yazıyor' koyamaz",
          yaz(t_can, [(f"sunucular/s3/kanallar/k1/yazanlar/{ali}", {})],
              sunucu_zamani=[(f"sunucular/s3/kanallar/k1/yazanlar/{ali}", "zaman")]), False)
    bekle("'yazıyor' zamanı elle yazılamaz",
          yaz(t_can, [(f"sunucular/s3/kanallar/k1/yazanlar/{can}", {"zaman": SAHTE_ZAMAN})]), False)
    bekle("üye olmayan 'yazıyor' koyamaz",
          yaz(t_kotu, [(f"sunucular/s3/kanallar/k1/yazanlar/{kotu}", {})],
              sunucu_zamani=[(f"sunucular/s3/kanallar/k1/yazanlar/{kotu}", "zaman")]), False)
    bekle("üye yazanları görür",
          oku(t_ali, f"sunucular/s3/kanallar/k1/yazanlar/{can}"), True)
    bekle("üye olmayan yazanları göremez",
          oku(t_kotu, f"sunucular/s3/kanallar/k1/yazanlar/{can}"), False)
    bekle("başkasının 'yazıyor' işaretini silemez",
          yaz(t_ali, [], sil=[f"sunucular/s3/kanallar/k1/yazanlar/{can}"]), False)
    bekle("kendi 'yazıyor' işaretini siler",
          yaz(t_can, [], sil=[f"sunucular/s3/kanallar/k1/yazanlar/{can}"]), True)
    bekle("kendi okuma işaretini yazar",
          yaz(t_can, [(f"kullanicilar/{can}/okunan/s3_k1", {})],
              sunucu_zamani=[(f"kullanicilar/{can}/okunan/s3_k1", "zaman")]), True)
    bekle("başkasının okuma işaretine dokunamaz",
          yaz(t_kotu, [(f"kullanicilar/{can}/okunan/s3_k1", {})],
              sunucu_zamani=[(f"kullanicilar/{can}/okunan/s3_k1", "zaman")]), False)
    bekle("başkasının okuma işaretlerini okuyamaz",
          oku(t_kotu, f"kullanicilar/{can}/okunan/s3_k1"), False)

    # ---------- Arkadaşlık ----------
    cift = sorted([can, ayse])
    cid = f"{cift[0]}_{cift[1]}"
    bekle("DM arkadaş olmadan açılamaz",
          yaz(t_can, [(f"dmler/{cid}", {"uyeler": cift, "sonMesaj": "",
                                        "sonZaman": None, "okundu": {}})]), False)
    bekle("başkası adına istek gönderemez",
          yaz(t_can, [(f"arkadasliklar/{cid}", {"uyeler": cift, "gonderen": ayse,
                                                "durum": "bekliyor"})]), False)
    bekle("isteği doğrudan 'kabul' açamaz",
          yaz(t_can, [(f"arkadasliklar/{cid}", {"uyeler": cift, "gonderen": can,
                                                "durum": "kabul"})]), False)
    bekle("kimliği ters sırada olan istek reddedilir",
          yaz(t_can, [(f"arkadasliklar/{cift[1]}_{cift[0]}",
                       {"uyeler": cift[::-1], "gonderen": can, "durum": "bekliyor"})]), False)
    bekle("arkadaşlık isteği gönderilir",
          yaz(t_can, [(f"arkadasliklar/{cid}", {"uyeler": cift, "gonderen": can,
                                                "durum": "bekliyor"})]), True)
    bekle("aynı isteği tekrar gönderemez (üzerine yazamaz)",
          yaz(t_can, [(f"arkadasliklar/{cid}", {"uyeler": cift, "gonderen": can,
                                                "durum": "bekliyor"})]), False)
    bekle("gönderen kendi isteğini kabul edemez",
          yaz(t_can, [(f"arkadasliklar/{cid}", {"durum": "kabul"})], guncelle=True), False)
    bekle("üçüncü kişi isteği okuyamaz", oku(t_kotu, f"arkadasliklar/{cid}"), False)
    bekle("alan kişi isteği kabul eder",
          yaz(t_ayse, [(f"arkadasliklar/{cid}", {"durum": "kabul"})], guncelle=True), True)

    # ---------- Özel mesajlar ----------
    bekle("arkadaşlar DM açar",
          yaz(t_can, [(f"dmler/{cid}", {"uyeler": cift, "sonMesaj": "",
                                        "sonZaman": None, "okundu": {}})]), True)
    bekle("DM mesajı + önizleme + okundu tek batch",
          yaz(t_can, [(f"dmler/{cid}/mesajlar/m1",
                       {"yazar": can, "yazarAd": "Can", "metin": "naber"}),
                      (f"dmler/{cid}", {"sonMesaj": "naber"})],
              guncellenecek=[f"dmler/{cid}"],
              sunucu_zamani=[(f"dmler/{cid}/mesajlar/m1", "zaman"),
                             (f"dmler/{cid}", "sonZaman"),
                             (f"dmler/{cid}", f"okundu.`{can}`")]), True)
    bekle("karşı taraf DM'i okur", oku(t_ayse, f"dmler/{cid}/mesajlar/m1"), True)
    bekle("üçüncü kişi DM'i okuyamaz", oku(t_kotu, f"dmler/{cid}/mesajlar/m1"), False)
    bekle("üçüncü kişi DM'e yazamaz",
          yaz(t_kotu, [(f"dmler/{cid}/mesajlar/m9",
                        {"yazar": kotu, "yazarAd": "Kötü", "metin": "spam"})],
              sunucu_zamani=[(f"dmler/{cid}/mesajlar/m9", "zaman")]), False)
    bekle("kendi okundu işaretini günceller",
          yaz(t_ayse, [(f"dmler/{cid}", {})], guncelle=True,
              sunucu_zamani=[(f"dmler/{cid}", f"okundu.`{ayse}`")]), True)
    bekle("karşı tarafın okundu işaretini değiştiremez",
          yaz(t_ayse, [(f"dmler/{cid}", {})], guncelle=True,
              sunucu_zamani=[(f"dmler/{cid}", f"okundu.`{can}`")]), False)
    bekle("arkadaş DM'de 'yazıyor' koyar",
          yaz(t_ayse, [(f"dmler/{cid}/yazanlar/{ayse}", {})],
              sunucu_zamani=[(f"dmler/{cid}/yazanlar/{ayse}", "zaman")]), True)
    bekle("karşı taraf DM'de yazanı görür", oku(t_can, f"dmler/{cid}/yazanlar/{ayse}"), True)
    bekle("üçüncü kişi DM'de yazanı göremez", oku(t_kotu, f"dmler/{cid}/yazanlar/{ayse}"), False)
    bekle("karşı tarafın mesajını silemez",
          yaz(t_ayse, [], sil=[f"dmler/{cid}/mesajlar/m1"]), False)
    bekle("arkadaşlıktan çıkarır",
          yaz(t_ayse, [], sil=[f"arkadasliklar/{cid}"]), True)
    bekle("arkadaşlık bitince DM'e yeni mesaj yazılamaz",
          yaz(t_can, [(f"dmler/{cid}/mesajlar/m2",
                       {"yazar": can, "yazarAd": "Can", "metin": "hey"})],
              sunucu_zamani=[(f"dmler/{cid}/mesajlar/m2", "zaman")]), False)

    bekle("arkadaşlık bitince DM'de 'yazıyor' konamaz",
          yaz(t_can, [(f"dmler/{cid}/yazanlar/{can}", {})],
              sunucu_zamani=[(f"dmler/{cid}/yazanlar/{can}", "zaman")]), False)

    # ---------- Engelleme ----------
    def engelle(token, kim, hedef, zaman=None):
        yol = f"kullanicilar/{kim}/engellenen/{hedef}"
        if zaman is not None:
            return yaz(token, [(yol, {"zaman": zaman})])
        return yaz(token, [(yol, {})], sunucu_zamani=[(yol, "zaman")])

    def istek_gonder(token, gonderen):
        return yaz(token, [(f"arkadasliklar/{cid}", {"uyeler": cift, "gonderen": gonderen,
                                                     "durum": "bekliyor"})])

    bekle("arkadaşlık isteği tekrar gönderilir", istek_gonder(t_can, can), True)
    bekle("engelleme + bekleyen isteği silme tek batch",
          yaz(t_ayse, [(f"kullanicilar/{ayse}/engellenen/{can}", {})],
              sunucu_zamani=[(f"kullanicilar/{ayse}/engellenen/{can}", "zaman")],
              sil=[f"arkadasliklar/{cid}"]), True)
    bekle("engellenen, engelleyene istek gönderemez", istek_gonder(t_can, can), False)
    bekle("engelleyen de istek gönderemez (önce engeli kaldırmalı)",
          istek_gonder(t_ayse, ayse), False)
    bekle("engellenen engel listesini göremez",
          oku(t_can, f"kullanicilar/{ayse}/engellenen/{can}"), False)
    bekle("kendi engel listesini görür",
          oku(t_ayse, f"kullanicilar/{ayse}/engellenen/{can}"), True)
    bekle("başkası adına engel koyamaz", engelle(t_kotu, ayse, kotu), False)
    bekle("kendini engelleyemez", engelle(t_kotu, kotu, kotu), False)
    bekle("engel zamanı elle yazılamaz", engelle(t_kotu, kotu, can, SAHTE_ZAMAN), False)
    bekle("başkasının engelini kaldıramaz",
          yaz(t_can, [], sil=[f"kullanicilar/{ayse}/engellenen/{can}"]), False)
    bekle("engeli kaldırır",
          yaz(t_ayse, [], sil=[f"kullanicilar/{ayse}/engellenen/{can}"]), True)
    bekle("engel kalkınca istek gönderilir", istek_gonder(t_can, can), True)
    engelle(t_can, can, ayse)
    bekle("istek beklerken engellenirse kabul edilemez",
          yaz(t_ayse, [(f"arkadasliklar/{cid}", {"durum": "kabul"})], guncelle=True), False)

    # ---------- Roller ve moderasyon ----------
    deniz, t_deniz = kullanici("deniz@test.com")
    yaz(t_deniz, [(f"kullanicilar/{deniz}", {"ad": "Deniz"})])
    S = "sunucular/s4"
    yaz(t_ali, [(S, {**sunucu, "davetKodu": "MODS4444"}),
                ("davetler/MODS4444", {"sunucuId": "s4"}),
                (f"{S}/kanallar/k1", {"ad": "genel", "sira": 0})])

    def katil(token, uid):
        return yaz(token, [(S, {"sonKod": "MODS4444"})],
                   dizi_ekle=(S, "uyeler", uid), guncelle=True)

    for t, u in [(t_ayse, ayse), (t_can, can), (t_kotu, kotu), (t_deniz, deniz)]:
        katil(t, u)

    def rol_ver(token, hedefler, rol):
        return yaz(token, [(S, {"roller": {h: rol for h in hedefler} if rol else {}})],
                   guncelle=True, maske={S: [f"roller.`{h}`" for h in hedefler]})

    def at(token, hedef, uyeler_sonra, rolu_sil=True):
        alanlar_ = ["uyeler", "sonAtilan"] + ([f"roller.`{hedef}`"] if rolu_sil else [])
        return yaz(token, [(S, {"uyeler": uyeler_sonra, "sonAtilan": hedef})],
                   guncelle=True, maske={S: alanlar_})

    def mesaj(token, uid, ad, mid, metin="selam"):
        yol = f"{S}/kanallar/k1/mesajlar/{mid}"
        return yaz(token, [(yol, {"yazar": uid, "yazarAd": ad, "metin": metin})],
                   sunucu_zamani=[(yol, "zaman")])

    bekle("üye kendine rol veremez", rol_ver(t_ayse, [ayse], "yonetici"), False)
    bekle("sahip yönetici atar", rol_ver(t_ali, [ayse], "yonetici"), True)
    bekle("geçersiz rol verilemez", rol_ver(t_ali, [kotu], "kral"), False)
    bekle("üye olmayana rol verilemez", rol_ver(t_ali, ["yabanci"], "moderator"), False)
    bekle("sahip kendine rol yazamaz", rol_ver(t_ali, [ali], "moderator"), False)
    bekle("yönetici rol veremez", rol_ver(t_ayse, [can], "moderator"), False)
    bekle("tek seferde iki rol değişmez", rol_ver(t_ali, [can, kotu], "moderator"), False)
    bekle("sahip moderatör atar", rol_ver(t_ali, [can], "moderator"), True)

    bekle("yönetici kanal açar",
          yaz(t_ayse, [(f"{S}/kanallar/k2", {"ad": "duyuru", "sira": 1})]), True)
    bekle("moderatör kanal açamaz",
          yaz(t_can, [(f"{S}/kanallar/k3", {"ad": "x", "sira": 2})]), False)
    bekle("yönetici kanal siler (kanalSon anahtarıyla)",
          yaz(t_ayse, [(S, {})], guncellenecek=[S], maske={S: ["kanalSon.k2"]},
              sil=[f"{S}/kanallar/k2"]), True)
    bekle("yönetici sunucu adını değiştirir",
          yaz(t_ayse, [(S, {"ad": "Yeni Ad"})], guncelle=True), True)
    bekle("moderatör sunucu adını değiştiremez",
          yaz(t_can, [(S, {"ad": "Benim"})], guncelle=True), False)

    mesaj(t_kotu, kotu, "Kötü", "m1")
    mesaj(t_kotu, kotu, "Kötü", "m2", "çok kaba bir mesaj")
    bekle("moderatör başkasının mesajını siler",
          yaz(t_can, [], sil=[f"{S}/kanallar/k1/mesajlar/m1"]), True)
    bekle("üye başkasının mesajını silemez",
          yaz(t_deniz, [], sil=[f"{S}/kanallar/k1/mesajlar/m2"]), False)

    # Şikâyetler
    def sikayet(token, kim, mid="m2", hedef=kotu, metin="çok kaba bir mesaj", sid_=None):
        id_ = sid_ or f"k1_{mid}_{kim}"
        yol = f"{S}/sikayetler/{id_}"
        return yaz(token, [(yol, {"sikayetEden": kim, "kanal": "k1", "mesaj": mid,
                                  "hedef": hedef, "metin": metin, "sebep": "hakaret"})],
                   sunucu_zamani=[(yol, "zaman")])

    bekle("üye mesajı şikâyet eder", sikayet(t_deniz, deniz), True)
    bekle("aynı mesaj ikinci kez şikâyet edilemez", sikayet(t_deniz, deniz), False)
    bekle("uydurma metinle şikâyet edilemez", sikayet(t_ayse, ayse, metin="uydurma"), False)
    bekle("yazarı yanlış gösteren şikâyet reddedilir", sikayet(t_ayse, ayse, hedef=deniz), False)
    bekle("şikâyet kimliği kurala uymalı", sikayet(t_ayse, ayse, sid_="rastgele"), False)
    bekle("kendi mesajı şikâyet edilemez", sikayet(t_kotu, kotu), False)
    bekle("üye şikâyetleri okuyamaz", oku(t_deniz, f"{S}/sikayetler/k1_m2_{deniz}"), False)
    bekle("moderatör şikâyetleri okur", oku(t_can, f"{S}/sikayetler/k1_m2_{deniz}"), True)

    # Atma
    bekle("moderatör üye atar", at(t_can, deniz, [ali, ayse, can, kotu]), True)
    bekle("atılan davet koduyla geri döner", katil(t_deniz, deniz), True)
    bekle("üye kimseyi atamaz", at(t_kotu, deniz, [ali, ayse, can, kotu]), False)
    bekle("moderatör yöneticiyi atamaz", at(t_can, ayse, [ali, can, kotu, deniz]), False)
    bekle("sahip atılamaz", at(t_ayse, ali, [ayse, can, kotu, deniz]), False)
    bekle("atarken başkası listeden çıkarılamaz", at(t_can, deniz, [ali, ayse, can]), False)

    # Yasaklama
    def yasakla(token, kim, hedef, uyeler_sonra=None):
        yol = f"{S}/yasaklar/{hedef}"
        yazimlar = [(yol, {"yasaklayan": kim})]
        maske = {}
        if uyeler_sonra is not None:
            yazimlar.append((S, {"uyeler": uyeler_sonra, "sonAtilan": hedef}))
            maske = {S: ["uyeler", "sonAtilan", f"roller.`{hedef}`"]}
        return yaz(token, yazimlar, sunucu_zamani=[(yol, "zaman")],
                   guncellenecek=[S], maske=maske)

    bekle("moderatör yasaklayamaz", yasakla(t_can, can, deniz, [ali, ayse, can, kotu]), False)
    bekle("yasak, kişi atılmadan açılamaz", yasakla(t_ayse, ayse, deniz), False)
    bekle("yönetici sahibi yasaklayamaz", yasakla(t_ayse, ayse, ali, [ayse, can, kotu, deniz]), False)
    bekle("yönetici yasaklar (atma ile tek batch)",
          yasakla(t_ayse, ayse, kotu, [ali, ayse, can, deniz]), True)
    bekle("yasaklı davet koduyla dönemez", katil(t_kotu, kotu), False)
    bekle("yasaklı kendi yasağını görür", oku(t_kotu, f"{S}/yasaklar/{kotu}"), True)
    bekle("yasaklı şikâyet edemez", sikayet(t_kotu, kotu, hedef=deniz), False)
    bekle("üye yasakları göremez", oku(t_deniz, f"{S}/yasaklar/{kotu}"), False)
    bekle("moderatör yasakları listeler",
          sorgu(t_can, "yasaklar", "yasaklayan", "EQUAL", ayse, S), True)
    bekle("moderatör yasağı kaldıramaz", yaz(t_can, [], sil=[f"{S}/yasaklar/{kotu}"]), False)
    bekle("yönetici yasağı kaldırır", yaz(t_ayse, [], sil=[f"{S}/yasaklar/{kotu}"]), True)
    bekle("yasağı kalkan geri döner", katil(t_kotu, kotu), True)
    bekle("moderatör şikâyeti kapatır", yaz(t_can, [], sil=[f"{S}/sikayetler/k1_m2_{deniz}"]), True)

    # Rol temizliği
    bekle("rolü silinmeden atılamaz",
          at(t_ali, can, [ali, ayse, deniz, kotu], rolu_sil=False), False)
    bekle("sahip moderatörü atar (rolüyle)", at(t_ali, can, [ali, ayse, deniz, kotu]), True)
    bekle("atılan moderatör artık mesaj silemez",
          yaz(t_can, [], sil=[f"{S}/kanallar/k1/mesajlar/m2"]), False)
    bekle("rolü silinmeden ayrılamaz",
          yaz(t_ayse, [(S, {"uyeler": [ali, deniz, kotu]})], guncelle=True), False)
    bekle("yönetici rolüyle birlikte ayrılır",
          yaz(t_ayse, [(S, {"uyeler": [ali, deniz, kotu]})], guncelle=True,
              maske={S: ["uyeler", f"roller.`{ayse}`"]}), True)
    bekle("sahip rolü geri alır",
          (rol_ver(t_ali, [deniz], "moderator"), rol_ver(t_ali, [deniz], None))[1], True)

    print(f"\n{sum(sonuclar)}/{len(sonuclar)} test geçti")
    sys.exit(0 if all(sonuclar) else 1)


if __name__ == "__main__":
    main()
