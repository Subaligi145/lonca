"""Emülatörü örnek veriyle doldurur (elle deneme için).

Önce emülatörü başlat, sonra: python tool/ornek_veri.py
Test hesapları (yalnızca yerel emülatör, şifre hepsinde aynı):
  oyuncu1@lonca.test  -> Hasan  (@hasan)   <- bununla giriş yap
  oyuncu2@lonca.test  -> Zeynep (@zeynep)  arkadaş, okunmamış DM atmış
  oyuncu3@lonca.test  -> Mert   (@mert)    bekleyen arkadaşlık isteği
  oyuncu4@lonca.test  -> Ece    (@ece)     "Gece Baskını" moderatörü, arkadaş değil
  oyuncu5@lonca.test  -> Troll  (@troll)   Hasan'ın engellediği sunucu üyesi
"Kod Atölyesi" sunucusunda okunmamış mesaj var (raydaki beyaz nokta).
"Gece Baskını"nda Zeynep yönetici; Troll'ün mesajı için açık bir şikâyet var.
Şifre: lonca123
"""
import json
import urllib.request
from datetime import datetime, timedelta, timezone

PROJE = "demo-lonca"
AUTH = "http://127.0.0.1:9099"
FS = "http://127.0.0.1:8188"
KOK = f"projects/{PROJE}/databases/(default)/documents"
SIFRE = "lonca123"


def istek(yontem, url, govde=None, token="owner"):
    r = urllib.request.Request(
        url, data=json.dumps(govde).encode() if govde is not None else None, method=yontem)
    r.add_header("Content-Type", "application/json")
    r.add_header("Authorization", f"Bearer {token}")
    with urllib.request.urlopen(r) as y:
        return json.loads(y.read() or b"{}")


def zaman(dk_once):
    t = datetime.now(timezone.utc) - timedelta(minutes=dk_once)
    return {"timestampValue": t.strftime("%Y-%m-%dT%H:%M:%S.%fZ")}


def deger(v):
    if isinstance(v, dict) and len(v) == 1 and "timestampValue" in v:
        return v
    if v is None:
        return {"nullValue": None}
    if isinstance(v, dict):
        return {"mapValue": {"fields": {k: deger(x) for k, x in v.items()}}}
    if isinstance(v, bool):
        return {"booleanValue": v}
    if isinstance(v, int):
        return {"integerValue": str(v)}
    if isinstance(v, list):
        return {"arrayValue": {"values": [deger(x) for x in v]}}
    return {"stringValue": v}


def belge(yol, veri):
    istek("PATCH", f"{FS}/v1/{KOK}/{yol}",
          {"fields": {k: deger(v) for k, v in veri.items()}})


def kullanici(no, ad, etiket, cevrimici):
    y = istek("POST", f"{AUTH}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=x",
              {"email": f"oyuncu{no}@lonca.test", "password": SIFRE, "returnSecureToken": True})
    uid = y["localId"]
    belge(f"kullanicilar/{uid}", {"ad": ad, "etiket": etiket,
                                  "sonGorulme": zaman(0 if cevrimici else 600)})
    belge(f"kullaniciAdlari/{etiket}", {"uid": uid})
    return uid


def main():
    istek("DELETE", f"{FS}/emulator/v1/projects/{PROJE}/databases/(default)/documents")
    istek("DELETE", f"{AUTH}/emulator/v1/projects/{PROJE}/accounts")

    hasan = kullanici(1, "Hasan", "hasan", True)
    zeynep = kullanici(2, "Zeynep", "zeynep", True)
    mert = kullanici(3, "Mert", "mert", False)
    ece = kullanici(4, "Ece", "ece", False)
    troll = kullanici(5, "Troll", "troll", True)

    belge("sunucular/gece", {"ad": "Gece Baskını", "sahip": hasan, "davetKodu": "GECE2026",
                             "uyeler": [hasan, zeynep, ece, troll],
                             "roller": {zeynep: "yonetici", ece: "moderator"},
                             "kanalSon": {"genel": zaman(29), "valorant": zaman(2)}})
    belge("davetler/GECE2026", {"sunucuId": "gece"})
    belge("sunucular/gece/kanallar/genel", {"ad": "genel", "sira": 0})
    belge("sunucular/gece/kanallar/valorant", {"ad": "valorant", "sira": 1})
    belge(f"kullanicilar/{hasan}/engellenen/{troll}", {"zaman": zaman(120)})

    belge("sunucular/kod", {"ad": "Kod Atölyesi", "sahip": zeynep, "davetKodu": "KODATLY2",
                            "uyeler": [zeynep, hasan], "kanalSon": {"genel": zaman(5)}})
    belge("davetler/KODATLY2", {"sunucuId": "kod"})
    belge("sunucular/kod/kanallar/genel", {"ad": "genel", "sira": 0})
    belge("sunucular/kod/kanallar/genel/mesajlar/m0",
          {"yazar": zeynep, "yazarAd": "Zeynep", "metin": "Flutter 4 çıktı mı? 👀",
           "zaman": zaman(5)})
    belge(f"kullanicilar/{hasan}/okunan/gece_genel", {"zaman": zaman(1)})
    belge(f"kullanicilar/{hasan}/okunan/gece_valorant", {"zaman": zaman(60)})
    for i, (yazar, ad, metin, dk) in enumerate([
        (zeynep, "Zeynep", "Akşam kim var? 🎮", 45),
        (zeynep, "Zeynep", "21:00 gibi girerim", 44),
        (hasan, "Hasan", "Ben varım, Ece'ye de haber verelim", 35),
        (ece, "Ece", "Ben 22:00'den sonra ancak", 30),
        (troll, "Troll", "hepiniz çok kötüsünüz", 29),
    ]):
        belge(f"sunucular/gece/kanallar/genel/mesajlar/m{i}",
              {"yazar": yazar, "yazarAd": ad, "metin": metin, "zaman": zaman(dk)})
    belge(f"sunucular/gece/sikayetler/genel_m4_{zeynep}",
          {"sikayetEden": zeynep, "kanal": "genel", "mesaj": "m4", "hedef": troll,
           "metin": "hepiniz çok kötüsünüz", "sebep": "Sürekli hakaret ediyor",
           "zaman": zaman(28)})
    belge("sunucular/gece/kanallar/valorant/mesajlar/m0",
          {"yazar": zeynep, "yazarAd": "Zeynep", "metin": "Rank atalım mı bu akşam?",
           "zaman": zaman(2)})

    def cift(a, b):
        return "_".join(sorted([a, b])), sorted([a, b])

    hz, hz_uyeler = cift(hasan, zeynep)
    belge(f"arkadasliklar/{hz}", {"uyeler": hz_uyeler, "gonderen": hasan, "durum": "kabul"})
    hm, hm_uyeler = cift(hasan, mert)
    belge(f"arkadasliklar/{hm}", {"uyeler": hm_uyeler, "gonderen": mert, "durum": "bekliyor"})

    belge(f"dmler/{hz}", {"uyeler": hz_uyeler, "sonMesaj": "Discord açılmıyor, buradan yazıyorum",
                          "sonZaman": zaman(3), "okundu": {hasan: zaman(20), zeynep: zaman(3)}})
    belge(f"dmler/{hz}/mesajlar/m0", {"yazar": hasan, "yazarAd": "Hasan",
                                      "metin": "Selam, Lonca'yı denedin mi?", "zaman": zaman(25)})
    belge(f"dmler/{hz}/mesajlar/m1", {"yazar": zeynep, "yazarAd": "Zeynep",
                                      "metin": "Discord açılmıyor, buradan yazıyorum",
                                      "zaman": zaman(3)})
    print("Örnek veri yüklendi. Giriş: oyuncu1@lonca.test / " + SIFRE)


if __name__ == "__main__":
    main()
