"""Proje, montaj ve periyodik raporlarda ortak olan yapı, cihaz ve hat
bilgilerini okuyan fonksiyonlar. (Sızdırmazlık raporunda bu bölümler yok.)"""
import ortak


def ikili_satir(sozluk, sol_etiket, sag_etiket):
    """İki etiketin aynı satırda durduğu satırları okur.
    Ör. 'YAKMA TERTİBATININ TÜRÜ | B TİPİ | BACA KONUMU | BİNA DIŞI'
    Dönüş: (sol değer, sağ değer)"""
    degerler = ortak.sozluk_degerleri(sozluk, sol_etiket)
    if not degerler:
        return None, None
    sag = ortak.etiket_duzelt(sag_etiket)
    for i, d in enumerate(degerler):
        if d and ortak.etiket_duzelt(d) == sag:
            sol_deger = degerler[i - 1] if i > 0 else None
            sag_deger = degerler[i + 1] if i + 1 < len(degerler) else None
            return sol_deger, sag_deger
    return degerler[0], None


def sayili_alan(bilgi, uyarilar, anahtar, metin):
    """Bir ölçüyü sayı ve birim olarak ayırıp bilgiye ekler.
    Ham metni de saklar ki ayrıştırılamazsa veri kaybolmasın."""
    sayi, birim, u = ortak.sayi_ayir(metin)
    bilgi[anahtar + "_ham"] = metin
    bilgi[anahtar] = sayi
    bilgi[anahtar + "_birim"] = birim
    uyarilar.extend(u)


def hat_oku(sozluk, bilgi, uyarilar, on_ek, ad):
    """Yatay ya da dikey hattın bilgilerini okur. on_ek: 'yatay' / 'dikey',
    ad: 'Yatay Hat' / 'Dikey Hat' (Word'deki etiketlerin başı)."""
    e1 = f"{ad} Üreticisi / Modeli/ Bölüm Sayısı"
    bilgi[f"{on_ek}_uretici"] = ortak.deger_al(sozluk, e1, 1)
    bilgi[f"{on_ek}_model"] = ortak.deger_al(sozluk, e1, 2)
    bilgi[f"{on_ek}_bolum_sayisi"] = ortak.deger_al(sozluk, e1, 3)

    e2 = f"{ad} Çapı/ Etkili Yükseklik/ Toplam Uzunluk"
    sayili_alan(bilgi, uyarilar, f"{on_ek}_cap", ortak.deger_al(sozluk, e2, 1))
    sayili_alan(bilgi, uyarilar, f"{on_ek}_etkili_yukseklik", ortak.deger_al(sozluk, e2, 2))
    sayili_alan(bilgi, uyarilar, f"{on_ek}_toplam_uzunluk", ortak.deger_al(sozluk, e2, 3))

    e3 = f"{ad} Direnç Unsurları/ Sistem Tanımı"
    bilgi[f"{on_ek}_direnc_unsurlari"] = ortak.deger_al(sozluk, e3, 1)
    bilgi[f"{on_ek}_sistem_tanimi"] = ortak.deger_al(sozluk, e3, 2)


# Seri numarası proje raporunda yok; o yüzden burada beklenmiyor
CIHAZ_HAT_ETIKETLERI = [
    "Cihazın Markası/Modeli/Yakıt Türü",
    "Cihazın Isıl Gücü/Atık Gaz Sıcaklığı/Cihaz Çıkış Çapı",
    "Yakıcı Cihaz İlave Bilgileri / Şaft Ölçüleri",
    "Bacanın Bulunduğu Şehir / Rakım",
    "Yatay Hat Üreticisi / Modeli/ Bölüm Sayısı",
    "Yatay Hat Çapı/ Etkili Yükseklik/ Toplam Uzunluk",
    "Yatay Hat Direnç Unsurları/ Sistem Tanımı",
    "Dikey Hat Üreticisi / Modeli/ Bölüm Sayısı",
    "Dikey Hat Çapı/ Etkili Yükseklik/ Toplam Uzunluk",
    "Dikey Hat Direnç Unsurları/ Sistem Tanımı",
]


def yapi_oku(sozluk, bilgi, uyarilar):
    """Yakma tertibatı, baca konumu, imalatçı ve montajcı firma."""
    yakma, konum = ikili_satir(sozluk, "BACANIN UYGULANDIĞI YAKMA TERTİBATININ TÜRÜ", "BACA KONUMU")
    bilgi["yakma_tertibati"] = yakma.replace("TİPİ", "").strip() if yakma else None
    bilgi["baca_konumu"] = konum
    if konum and "/" in konum:
        uyarilar.append(f"Baca konumu birden fazla değer içeriyor: '{konum}'")

    imalatci, montajci = ikili_satir(sozluk, "BACA İMALATINI YAPAN FİRMA", "BACA MONTAJINI YAPAN FİRMA")
    bilgi["imalatci_firma"] = imalatci
    bilgi["montajci_firma"] = montajci
    bilgi["ek_bilgiler"] = ortak.deger_al(sozluk, "EK BİLGİLER")


def cihaz_ve_hat_oku(sozluk, bilgi, uyarilar):
    """Yakıcı cihaz, şehir/rakım ve yatay/dikey hat bilgilerini okur.
    Proje, montaj ve periyodik raporlarda aynı biçimde bulunur."""
    # Yakıcı cihaz
    e = "Cihazın Markası/Modeli/Yakıt Türü"
    bilgi["cihaz_marka"] = ortak.deger_al(sozluk, e, 1)
    bilgi["cihaz_model"] = ortak.deger_al(sozluk, e, 2)
    bilgi["yakit_turu"] = ortak.deger_al(sozluk, e, 3)

    e = "Cihazın Isıl Gücü/Atık Gaz Sıcaklığı/Cihaz Çıkış Çapı"
    sayili_alan(bilgi, uyarilar, "isil_guc", ortak.deger_al(sozluk, e, 1))
    sayili_alan(bilgi, uyarilar, "atik_gaz_sicakligi", ortak.deger_al(sozluk, e, 2))
    sayili_alan(bilgi, uyarilar, "cikis_capi", ortak.deger_al(sozluk, e, 3))
    if bilgi["isil_guc"] is not None and not bilgi["isil_guc_birim"]:
        uyarilar.append("Isıl güç birimi yok (VG-75)")

    # Montaj/periyodikte seri numarası da var, projede yok
    e = "Cihaz Sayısı/ Cihazın Brülör Tipi /Cihaz Seri Numarası"
    if not ortak.sozluk_degerleri(sozluk, e):
        e = "Cihaz Sayısı/ Cihazın Brülör Tipi"
    bilgi["cihaz_sayisi"] = ortak.deger_al(sozluk, e, 1)
    bilgi["brulor_tipi"] = ortak.deger_al(sozluk, e, 2)
    bilgi["seri_no"] = ortak.deger_al(sozluk, e, 3)

    e = "Yakıcı Cihaz İlave Bilgileri / Şaft Ölçüleri"
    bilgi["cihaz_ilave_bilgi"] = ortak.deger_al(sozluk, e, 1)
    bilgi["saft_olculeri"] = ortak.deger_al(sozluk, e, 2)

    e = "Bacanın Bulunduğu Şehir / Rakım"
    bilgi["sehir"] = ortak.deger_al(sozluk, e, 1)
    sayili_alan(bilgi, uyarilar, "rakim", ortak.deger_al(sozluk, e, 2))

    # Hatlar
    hat_oku(sozluk, bilgi, uyarilar, "yatay", "Yatay Hat")
    hat_oku(sozluk, bilgi, uyarilar, "dikey", "Dikey Hat")
    bilgi["hat_ilave_bilgiler"] = ortak.deger_al(sozluk, "İlave Bilgiler")
