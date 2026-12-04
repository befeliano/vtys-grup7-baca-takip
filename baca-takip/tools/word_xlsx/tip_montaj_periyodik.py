"""Montaj (RPR002) ve periyodik (RPR003) raporlarına özel bilgileri okur.
İki raporun yapısı aynı olduğu için tek modül yeterli."""
import sys

from docx import Document

import cihaz_hat
import ortak


def myk_ayir(metin):
    """'ABDULLAH YILDIRIM / YB0006/10UY0003-3/02/443' → (ad, belge no).
    Ad ile belge no arasındaki ilk ' / ' ayraçtır; belge no içindeki
    eğik çizgilerin etrafında boşluk yoktur."""
    if ortak.bos_mu(metin):
        return None, None
    if " / " in metin:
        ad, belge = metin.split(" / ", 1)
        return ad.strip(), belge.strip()
    return metin.strip(), None


def kontrol_listesi_oku(belge):
    """20 maddelik kontrol listesini okur: 19 montaj uygunluk maddesi (M01–M19)
    ve sızdırmazlık testi (M20). Sıra, rapordaki sıradır (Tablo 3.7).
    Dönüş: (sonuçlar sözlüğü, uyarılar)"""
    montaj_maddeleri = []
    sizdirmazlik = None
    bolum = None

    for tablo in belge.tables:
        for satir in tablo.rows:
            hucreler = ortak.benzersiz_hucreler(satir)
            baslik = ortak.etiket_duzelt(hucreler[0])
            if baslik == "BACA MONTAJ UYGUNLUK KONTROLÜ":
                bolum = "montaj"
                continue
            if baslik == "YAPILAN TESTLER VE ÖLÇÜMLER":
                bolum = "test"
                continue
            if len(hucreler) < 2 or bolum is None:
                continue
            sonuc = ortak.madde_sonucu_duzelt(hucreler[-1])
            if sonuc is None:
                continue                      # açıklama satırı vb.
            if bolum == "montaj":
                montaj_maddeleri.append((hucreler[0], sonuc))
            elif bolum == "test" and "SIZDIRMAZLIK" in baslik:
                sizdirmazlik = sonuc

    uyarilar = []
    if len(montaj_maddeleri) != 19:
        uyarilar.append(f"Kontrol listesinde 19 yerine {len(montaj_maddeleri)} madde bulundu, sıralama kontrol edilmeli")

    sonuclar = {}
    for i, (_, sonuc) in enumerate(montaj_maddeleri[:19], start=1):
        sonuclar[f"M{i:02d}"] = sonuc
    sonuclar["M20"] = sizdirmazlik
    if sizdirmazlik is None:
        uyarilar.append("Sızdırmazlık testi maddesi (M20) bulunamadı")

    ud_sayisi = sum(1 for s in sonuclar.values() if s == "UD")
    if ud_sayisi:
        uyarilar.append(f"{ud_sayisi} madde 'Uygun Değil'; sistem bu maddeler için açıklama ister (VG-59)")
    return sonuclar, uyarilar


# Bu raporlarda ayrıca bulunması beklenen etiketler
BEKLENEN_ETIKETLER = cihaz_hat.CIHAZ_HAT_ETIKETLERI + [
    "BACANIN UYGULANDIĞI YAKMA TERTİBATININ TÜRÜ",
    "BACA İMALATINI YAPAN FİRMA",
    "MYK SEVİYE-3 PERSONELİ/BELGE NO",
    "Cihaz Sayısı/ Cihazın Brülör Tipi /Cihaz Seri Numarası",
]


def oku(belge, sozluk):
    """Montaj/periyodik rapora özel bütün bilgileri okur. Dönüş: (bilgi, uyarılar)"""
    bilgi = {}
    uyarilar = ortak.eksik_etiketler(sozluk, BEKLENEN_ETIKETLER)

    cihaz_hat.yapi_oku(sozluk, bilgi, uyarilar)

    myk3, myk4 = cihaz_hat.ikili_satir(sozluk, "MYK SEVİYE-3 PERSONELİ/BELGE NO", "MYK SEVİYE-4 PERSONELİ/BELGE NO")
    bilgi["myk3_ad"], bilgi["myk3_belge_no"] = myk_ayir(myk3)
    bilgi["myk4_ad"], bilgi["myk4_belge_no"] = myk_ayir(myk4)

    cihaz_hat.cihaz_ve_hat_oku(sozluk, bilgi, uyarilar)

    # Kontrol listesi ve notlar
    maddeler, u = kontrol_listesi_oku(belge)
    bilgi.update(maddeler)
    uyarilar.extend(u)
    bilgi["notlar"] = ortak.baslik_metni_bul(belge, "NOTLAR")
    return bilgi, uyarilar


if __name__ == "__main__":
    belge = Document(sys.argv[1])
    sozluk = ortak.govde_sozlugu(belge)
    bilgi, uyarilar = oku(belge, sozluk)
    for anahtar, deger in bilgi.items():
        print(f"{anahtar:28} {deger}")
    print("UYARILAR:", uyarilar)
