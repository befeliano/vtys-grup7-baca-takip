"""Proje kontrol (RPR001) raporuna özel bilgileri okur."""
import sys

from docx import Document

import cihaz_hat
import ortak

# Proje raporundaki kontrol maddeleri, rapordaki sırayla.
# Bu maddelerin sistemdeki 20 maddelik listede karşılığı yok (VG-46),
# bu yüzden ayrı sütunlara yazılıyor.
CEKIS_MADDELERI = [
    "cekis_basinc_sarti",        # Basınç şartı (PZ-PZe)
    "cekis_geri_basinc",         # Kurulum odasına verilen geri basınç
    "cekis_sicaklik_sarti",      # Sıcaklık şartı (tiob-tg)
]
PROJE_MADDELERI = [
    "proje_performans_beyani",   # Ürünlerin performans beyanı
    "proje_fuk_belgesi",         # Fabrika üretim kontrol (FÜK) belgesi
    "proje_montaj_kilavuzu",     # Montaj kılavuzuna uygun projelendirme
    "proje_cihaz_dogrulama",     # Cihaz bilgilerini doğrulama şekli
]

BEKLENEN_ETIKETLER = cihaz_hat.CIHAZ_HAT_ETIKETLERI + [
    "BACANIN UYGULANDIĞI YAKMA TERTİBATININ TÜRÜ",
    "BACA İMALATINI YAPAN FİRMA",
    "Cihaz Sayısı/ Cihazın Brülör Tipi",
]


def proje_listesi_oku(belge):
    """'BACA ÇEKİŞİ' ve 'BACA PROJE UYGUNLUK KONTROLÜ' maddelerini okur.
    Dönüş: (sonuçlar sözlüğü, uyarılar)"""
    bolumler = {"cekis": [], "proje": []}
    bolum = None
    for tablo in belge.tables:
        for satir in tablo.rows:
            hucreler = ortak.benzersiz_hucreler(satir)
            baslik = ortak.etiket_duzelt(hucreler[0])
            if baslik == "BACA ÇEKİŞİ":
                bolum = "cekis"
                continue
            if baslik == "BACA PROJE UYGUNLUK KONTROLÜ":
                bolum = "proje"
                continue
            if baslik in ortak.BOLUM_BASLIKLARI:
                bolum = None
                continue
            if bolum is None or len(hucreler) < 2:
                continue
            sonuc = ortak.madde_sonucu_duzelt(hucreler[-1])
            if sonuc is not None:
                bolumler[bolum].append(sonuc)

    sonuclar, uyarilar = {}, []
    for ad, anahtarlar in (("cekis", CEKIS_MADDELERI), ("proje", PROJE_MADDELERI)):
        bulunan = bolumler[ad]
        if len(bulunan) != len(anahtarlar):
            uyarilar.append(f"'{ad}' bölümünde {len(anahtarlar)} yerine {len(bulunan)} madde bulundu")
        for anahtar, sonuc in zip(anahtarlar, bulunan):
            sonuclar[anahtar] = sonuc
        for anahtar in anahtarlar[len(bulunan):]:
            sonuclar[anahtar] = None
    if "UD" in sonuclar.values():
        uyarilar.append("Proje kontrolünde 'Uygun Değil' madde var")
    return sonuclar, uyarilar


def oku(belge, sozluk):
    """Proje rapora özel bütün bilgileri okur. Dönüş: (bilgi, uyarılar)"""
    bilgi = {}
    uyarilar = ortak.eksik_etiketler(sozluk, BEKLENEN_ETIKETLER)

    cihaz_hat.yapi_oku(sozluk, bilgi, uyarilar)
    cihaz_hat.cihaz_ve_hat_oku(sozluk, bilgi, uyarilar)

    maddeler, u = proje_listesi_oku(belge)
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
