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


def deger(v):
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


def yaz(token, yollar_ve_veri, sunucu_zamani=(), dizi_ekle=None, guncelle=False, sil=()):
    """Tek bir commit (batch) gönderir; HTTP durum kodunu döner."""
    yazimlar = []
    for yol, veri in yollar_ve_veri:
        w = {"update": {"name": f"{KOK}/{yol}", "fields": alanlar(veri)}}
        donusum = [{"fieldPath": a, "setToServerValue": "REQUEST_TIME"}
                   for (y2, a) in sunucu_zamani if y2 == yol]
        if dizi_ekle and dizi_ekle[0] == yol:
            donusum.append({"fieldPath": dizi_ekle[1],
                            "appendMissingElements": {"values": [deger(dizi_ekle[2])]}})
        if donusum:
            w["updateTransforms"] = donusum
        if guncelle:
            w["updateMask"] = {"fieldPaths": list(veri.keys())}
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

    print(f"\n{sum(sonuclar)}/{len(sonuclar)} test geçti")
    sys.exit(0 if all(sonuclar) else 1)


if __name__ == "__main__":
    main()
