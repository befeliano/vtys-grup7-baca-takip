"""Sızdırmazlık testi (RPR004) raporuna özel bilgileri okur."""
import re
import sys

from docx import Document

import ortak

BEKLENEN_ETIKETLER = [
    "MARKA",
    "MODEL",
    "SERİ NUMARASI",
    "BACANIN KESİT ŞEKLİ VE ÖLÇÜLERİ",
    "UYGULANAN TEST TÜRÜ",
    "BACA UZUNLUĞU",
    "İZİN VERİLEN SIZDIRMAZLIK DEĞERİ",
    "TEST SONUCU",
]


def olcu(bilgi, uyarilar, anahtar, metin):
    """Ölçüyü ham metin, sayı ve birim olarak saklar."""
    sayi, birim, u = ortak.sayi_ayir(metin)
    bilgi[anahtar + "_ham"] = metin
    bilgi[anahtar] = sayi
    bilgi[anahtar + "_birim"] = birim
    uyarilar.extend(u)


def kesit_ayir(metin):
    """'DAİRESEL 180 mm' → ('DAİRESEL', '180 mm')"""
    if ortak.bos_mu(metin):
        return None, None
    eslesme = re.match(r"\s*([^\d]+?)\s+(\d.*)$", metin)
    if not eslesme:
        return None, metin
    return eslesme.group(1).strip(), eslesme.group(2).strip()


def oku(belge, sozluk):
    """Sızdırmazlık raporuna özel bütün bilgileri okur. Dönüş: (bilgi, uyarılar)"""
    bilgi = {}
    uyarilar = ortak.eksik_etiketler(sozluk, BEKLENEN_ETIKETLER)

    # Test cihazı
    bilgi["test_cihazi_marka"] = ortak.deger_al(sozluk, "MARKA")
    bilgi["test_cihazi_model"] = ortak.deger_al(sozluk, "MODEL")
    bilgi["test_cihazi_seri_no"] = ortak.deger_al(sozluk, "SERİ NUMARASI")
    bilgi["kullanilan_aparat"] = ortak.deger_al(sozluk, "KULLANILAN APARAT")
    # Sistem kalibrasyon geçerlilik tarihini zorunlu tutuyor (VG-29, VG-66)
    uyarilar.append("Raporda test cihazının kalibrasyon tarihi yok; sistemde ayrıca girilmeli")

    # Test bilgileri
    sekil, olcusu = kesit_ayir(ortak.deger_al(sozluk, "BACANIN KESİT ŞEKLİ VE ÖLÇÜLERİ"))
    bilgi["kesit_sekli"] = sekil
    olcu(bilgi, uyarilar, "baca_capi", olcusu)
    bilgi["test_turu"] = ortak.deger_al(sozluk, "UYGULANAN TEST TÜRÜ")
    olcu(bilgi, uyarilar, "test_edilen_uzunluk", ortak.deger_al(sozluk, "BACA UZUNLUĞU"))

    # Sonuç değerleri
    olcu(bilgi, uyarilar, "izin_verilen_kacak", ortak.deger_al(sozluk, "İZİN VERİLEN SIZDIRMAZLIK DEĞERİ"))
    olcu(bilgi, uyarilar, "olculen_kacak", ortak.deger_al(sozluk, "TEST SONUCU"))

    # Sistem sonucu ölçümden kendisi hesaplıyor (FR-41, VG-58).
    # Biz de hesaplayıp rapordaki sonuç cümlesiyle çelişip çelişmediğine bakıyoruz.
    izin, olculen = bilgi["izin_verilen_kacak"], bilgi["olculen_kacak"]
    if izin is not None and olculen is not None:
        if bilgi["izin_verilen_kacak_birim"] != bilgi["olculen_kacak_birim"]:
            uyarilar.append("İzin verilen ve ölçülen kaçağın birimleri farklı")
        bilgi["hesaplanan_test_sonucu"] = "SAĞLADI" if olculen <= izin else "SAĞLAMADI"
    else:
        bilgi["hesaplanan_test_sonucu"] = None
        uyarilar.append("Kaçak değerleri okunamadığı için test sonucu hesaplanamadı")

    bilgi["ilave_bilgiler"] = ortak.baslik_metni_bul(belge, "İLAVE BİLGİLER")
    return bilgi, uyarilar


if __name__ == "__main__":
    belge = Document(sys.argv[1])
    sozluk = ortak.govde_sozlugu(belge)
    bilgi, uyarilar = oku(belge, sozluk)
    for anahtar, deger in bilgi.items():
        print(f"{anahtar:28} {deger}")
    print("UYARILAR:", uyarilar)
