"""Word raporlarından ortak bilgileri okuyan yardımcı fonksiyonlar."""
import re
import sys

from docx import Document


def benzersiz_hucreler(satir):
    """Bir tablo satırındaki hücre metinlerini, birleştirilmiş hücreleri
    tek sayarak döndürür."""
    metinler = []
    onceki = None
    for hucre in satir.cells:
        if hucre._tc is onceki:      # birleştirilmiş hücrenin tekrarı
            continue
        onceki = hucre._tc
        metinler.append(hucre.text.strip())
    return metinler


# Rapor no öneki → rapor türü
ONEK_TUR = {
    "B-PR-": "Proje",
    "B-M-": "Montaj",
    "B-PE-": "Periyodik",
    "B-S-": "Sızdırmazlık",
}

# Üst bilgideki şablon kodu → rapor türü
KOD_TUR = {
    "RPR001": "Proje",
    "RPR002": "Montaj",
    "RPR003": "Periyodik",
    "RPR004": "Sızdırmazlık",
}


def rapor_turu_belirle(rapor_no, sablon_kodu):
    """Rapor türünü rapor numarasının önekinden belirler.
    Önek yoksa şablon koduna bakar. İkisi çelişirse uyarı döndürür.
    Dönüş: (tür, uyarı ya da None)"""
    onekten = None
    if rapor_no:
        for onek, tur in ONEK_TUR.items():
            if rapor_no.startswith(onek):
                onekten = tur
                break
    koddan = KOD_TUR.get(sablon_kodu)

    if onekten and koddan and onekten != koddan:
        return onekten, f"Rapor no öneki ({onekten}) ile şablon kodu ({sablon_kodu} = {koddan}) uyuşmuyor"
    if onekten:
        return onekten, None
    if koddan:
        return koddan, "Rapor no öneki tanınmadı, tür şablon kodundan alındı"
    return None, "Rapor türü belirlenemedi"


def ust_bilgi_oku(belge):
    """Sayfa üst bilgisinden rapor no, rapor tipi ve tarihleri okur."""
    bilgi = {
        "rapor_no": None,
        "sablon_kodu": None,
        "rapor_tarihi": None,
        "muayene_tarihi": None,
    }
    etiketler = {
        "RAPOR NO": "rapor_no",
        "RAPOR TARİHİ": "rapor_tarihi",
        "MUAYENE TARİHİ": "muayene_tarihi",
    }

    for bolum in belge.sections:
        for tablo in bolum.header.tables:
            for satir in tablo.rows:
                hucreler = benzersiz_hucreler(satir)
                for i, metin in enumerate(hucreler):
                    # "RAPOR NO" gibi bir etiketse değeri sağındaki hücrededir
                    if metin in etiketler and i + 1 < len(hucreler):
                        bilgi[etiketler[metin]] = hucreler[i + 1]
                    # rapor tipi kodu tek başına bir hücrede durur
                    if re.fullmatch(r"RPR00[1-4]", metin):
                        bilgi["sablon_kodu"] = metin
    return bilgi


def imza_kutusundan_ad(metin):
    """Alt bilgideki bir imza kutusunun metninden kişinin adını çıkarır.
    Unvan ve telefon satırını almaz."""
    satirlar = [s.strip() for s in metin.splitlines() if s.strip()]
    for i, s in enumerate(satirlar):
        if s.lower().startswith("dijital olarak imzalayan") and i + 1 < len(satirlar):
            return satirlar[i + 1]
    # Dijital imza yazısı yoksa başlıktan sonraki ilk satırı al
    return satirlar[1] if len(satirlar) > 1 else None


def alt_bilgi_oku(belge):
    """Sayfa alt bilgisinden muayeneyi yapan ve onaylayan kişilerin adını okur."""
    bilgi = {"muayeneyi_yapan": None, "onaylayan": None}
    for bolum in belge.sections:
        for tablo in bolum.footer.tables:
            for satir in tablo.rows:
                for metin in benzersiz_hucreler(satir):
                    if metin.startswith("MUAYENEYİ GERÇEKLEŞTİREN"):
                        bilgi["muayeneyi_yapan"] = imza_kutusundan_ad(metin)
                    elif metin.startswith("MUAYENEYİ ONAYLAYAN"):
                        bilgi["onaylayan"] = imza_kutusundan_ad(metin)
    return bilgi


def tr_buyuk(metin):
    """Türkçe kurallarına göre büyük harfe çevirir (i → İ, ı → I)."""
    return metin.replace("i", "İ").replace("ı", "I").upper()


def etiket_duzelt(metin):
    """Etiketleri karşılaştırılabilir hâle getirir: büyük harf,
    fazla boşluklar tek boşluk, eğik çizgi etrafındaki boşluklar silinir."""
    metin = tr_buyuk(metin)
    metin = re.sub(r"\s+", " ", metin).strip()
    metin = re.sub(r"\s*/\s*", "/", metin)
    return metin


def bos_mu(deger):
    """'-' ve boş metin, değer yok demektir."""
    return deger is None or deger.strip() in ("", "-")


def govde_sozlugu(belge):
    """Gövdedeki bütün tabloları {etiket: [değer1, değer2, ...]} sözlüğüne çevirir.
    Etiket satırın ilk hücresi, değerler sağındaki hücrelerdir.
    Satırın ortasında ikinci bir etiket varsa (ör. 'BACA KONUMU')
    o da değer listesine girer; tip modülleri bunu ayrıca ele alır."""
    sozluk = {}
    for tablo in belge.tables:
        for satir in tablo.rows:
            hucreler = benzersiz_hucreler(satir)
            if len(hucreler) < 2:
                continue                      # başlık satırı, değer yok
            etiket = etiket_duzelt(hucreler[0])
            # hücre içindeki satır sonlarını ' / ' ile birleştir
            degerler = [None if bos_mu(h) else " / ".join(x.strip() for x in h.splitlines() if x.strip())
                        for h in hucreler[1:]]
            if etiket and etiket not in sozluk:
                sozluk[etiket] = degerler
    return sozluk


def sozluk_degerleri(sozluk, etiket):
    """Bir etiketin bütün değer listesini döndürür (yoksa boş liste)."""
    return sozluk.get(etiket_duzelt(etiket), [])


def eksik_etiketler(sozluk, etiketler):
    """Listedeki etiketlerden sözlükte bulunmayanlar için uyarı üretir.
    Yanlış yazılmış bir etiket ya da firmanın şablon değişikliği böylece fark edilir."""
    return [f"Etiket bulunamadı: '{e}'" for e in etiketler if etiket_duzelt(e) not in sozluk]


def deger_al(sozluk, etiket, sira=1):
    """Sözlükten bir etiketin 'sira'ncı değerini getirir (1'den başlar)."""
    degerler = sozluk.get(etiket_duzelt(etiket))
    if not degerler or len(degerler) < sira:
        return None
    return degerler[sira - 1]


def il_ilce_ayir(adres):
    """Adresin sonundaki 'İLÇE/İL' kısmını ayırır.
    Ör. '... NO:35 TEPEBAŞI/ESKİŞEHİR' → ('ESKİŞEHİR', 'TEPEBAŞI')"""
    if not adres:
        return None, None
    eslesme = re.search(r"([A-ZÇĞİÖŞÜ]+)\s*/\s*([A-ZÇĞİÖŞÜ]+)\s*$", adres)
    if not eslesme:
        return None, None
    return eslesme.group(2), eslesme.group(1)


def musteri_oku(sozluk):
    """Müşteri ve adres bilgilerini okur. Dönüş: (bilgi, uyarılar)"""
    uyarilar = []
    adres = deger_al(sozluk, "UYGULAMA ADRESİ")
    il, ilce = il_ilce_ayir(adres)
    bilgi = {
        "musteri_adi": deger_al(sozluk, "UYGULAMANIN YAPILDIĞI FİRMA/ŞAHIS ADI"),
        "adres": adres,
        "il": il,
        "ilce": ilce,
        "telefon": deger_al(sozluk, "TELEFON NUMARASI/ABONE NO/E-POSTA", 1),
        "tesisat_no": deger_al(sozluk, "TELEFON NUMARASI/ABONE NO/E-POSTA", 2),
        "eposta": deger_al(sozluk, "TELEFON NUMARASI/ABONE NO/E-POSTA", 3),
    }
    # 'T.N:8691940000' → '8691940000'
    if bilgi["tesisat_no"]:
        bilgi["tesisat_no"] = re.sub(r"^\s*T\.?\s*N\.?\s*:\s*", "", bilgi["tesisat_no"])

    if not bilgi["musteri_adi"]:
        uyarilar.append("Müşteri adı bulunamadı")
    if not adres:
        uyarilar.append("Uygulama adresi bulunamadı")
    elif not il:
        uyarilar.append("Adresten il/ilçe ayrılamadı")
    return bilgi, uyarilar


def tr_kucuk(metin):
    """Türkçe kurallarına göre küçük harfe çevirir (I → ı, İ → i)."""
    return metin.replace("I", "ı").replace("İ", "i").lower()


def standartlar_oku(sozluk):
    """'İLGİLİ STANDARTLAR' satırını standart listesine çevirir."""
    metin = deger_al(sozluk, "İLGİLİ STANDARTLAR")
    if not metin:
        return [], ["İlgili standartlar bulunamadı"]
    standartlar = [s.strip() for s in metin.split(",") if s.strip()]
    return standartlar, []


# Bu başlıklardan birine gelince metin aramayı bırak
BOLUM_BASLIKLARI = {"SONUÇ", "NOTLAR", "İLAVE BİLGİLER"}


def baslik_metni_bul(belge, baslik):
    """Bir başlığın (ör. 'SONUÇ', 'NOTLAR') altındaki ilk dolu metni döndürür.
    Başka bir bölüm başlığına gelirse durur."""
    aranan = etiket_duzelt(baslik)
    for tablo in belge.tables:
        satirlar = list(tablo.rows)
        for i, satir in enumerate(satirlar):
            hucreler = benzersiz_hucreler(satir)
            if etiket_duzelt(hucreler[0]) != aranan:
                continue
            # metin aynı satırın yanındaki hücrede olabilir
            for h in hucreler[1:]:
                if not bos_mu(h):
                    return h
            # ya da sonraki satırlarda
            for sonraki in satirlar[i + 1:]:
                sonraki_hucreler = benzersiz_hucreler(sonraki)
                if etiket_duzelt(sonraki_hucreler[0]) in BOLUM_BASLIKLARI:
                    return None          # başka bölüme geçildi, metin yok
                for h in sonraki_hucreler:
                    if not bos_mu(h):
                        return h
    return None


def standart_tutarliligi(standartlar, sonuc_metni):
    """'İlgili Standartlar' listesindeki standartları sonuç cümlesinde geçenlerle
    karşılaştırır. Aynı standart farklı yazılmışsa (ör. '+A1' eki biri var
    biri yok) uyarı döndürür."""
    if not standartlar or not sonuc_metni:
        return []
    metindekiler = re.findall(r"TS(?: EN)? \d+(?:-\d+)?(?:\+A\d+)?", sonuc_metni)

    def kok(standart):                      # 'TS EN 15287-1+A1' → 'TS EN 15287-1'
        return re.sub(r"\+A\d+$", "", standart.strip())

    listedekiler = {kok(s): s for s in standartlar}
    uyarilar = []
    for m in dict.fromkeys(metindekiler):     # tekrarları at, sırayı koru
        liste_yazimi = listedekiler.get(kok(m))
        if liste_yazimi and liste_yazimi != m:
            uyarilar.append(f"Standart farklı yazılmış: listede '{liste_yazimi}', sonuç metninde '{m}'")
    return uyarilar


def sonuc_metni_bul(belge):
    """'SONUÇ' başlığının altındaki metni döndürür."""
    return baslik_metni_bul(belge, "SONUÇ")


# Sonuç cümlesinde aranacak ifadeler (küçük harfle)
OLUMSUZ = ["uygun olmadığı", "uygun değil", "yeterli olmadığı", "yetersiz", "sağlamadığı"]
OLUMLU = ["uygun olduğu", "yeterli olduğu", "sağladığı"]


def sonuc_yorumla(metin):
    """Sonuç cümlesinden UYGUN / UYGUN DEĞİL çıkarır.
    Emin olamazsa None ve uyarı döndürür. Dönüş: (sonuç, uyarılar)"""
    if not metin:
        return None, ["Sonuç metni bulunamadı"]
    kucuk = tr_kucuk(metin)
    olumsuz = any(ifade in kucuk for ifade in OLUMSUZ)
    olumlu = any(ifade in kucuk for ifade in OLUMLU)
    if olumsuz and not olumlu:
        return "UYGUN DEĞİL", []
    if olumlu and not olumsuz:
        return "UYGUN", []
    return None, ["Sonuç cümlesinden UYGUN/UYGUN DEĞİL çıkarılamadı, elle kontrol edin"]


def sayi_ayir(metin):
    """'154.4 kw', '90.000 kcal/h', '73,2  m3/h', '65°C' gibi bir metni
    (sayı, birim, uyarılar) olarak ayırır. Ayrılamazsa sayı None olur."""
    if bos_mu(metin):
        return None, None, []
    # sayı + (isteğe bağlı) tek parçalı birim: '154.4 kw', '65°C', '73,2 m3/h'
    eslesme = re.fullmatch(r"\s*([0-9][0-9.,]*)\s*([^\s\d(),-][^\s(),]*)?\s*", metin)
    if not eslesme:
        return None, None, [f"Sayı okunamadı, ham değer korunmalı: '{metin}'"]
    sayi_metni, birim = eslesme.group(1), eslesme.group(2)
    uyarilar = []

    if "," in sayi_metni and "." not in sayi_metni:
        # 73,2 → virgül ondalık ayracı
        sayi_metni = sayi_metni.replace(",", ".")
    elif re.fullmatch(r"\d{1,3}(\.\d{3})+", sayi_metni):
        # 90.000 → nokta binlik ayracı olabilir
        uyarilar.append(f"'{metin}' içindeki nokta binlik ayracı kabul edildi, kontrol edin")
        sayi_metni = sayi_metni.replace(".", "")
    elif "," in sayi_metni or sayi_metni.count(".") > 1:
        return None, birim, [f"Sayı biçimi anlaşılamadı: '{metin}'"]

    try:
        return float(sayi_metni), birim, uyarilar
    except ValueError:
        return None, birim, [f"Sayı okunamadı: '{metin}'"]


# Kontrol listesi sonuçlarının farklı yazımları
MADDE_SONUCLARI = {"U": "U", "U.D": "UD", "U.D.": "UD", "UD": "UD",
                   "NU": "NU", "N.U": "NU", "N.U.": "NU"}


def madde_sonucu_duzelt(metin):
    """'U.D', 'N.U.' gibi yazımları sistemdeki U / UD / NU değerlerine çevirir."""
    if bos_mu(metin):
        return None
    return MADDE_SONUCLARI.get(tr_buyuk(metin).replace(" ", ""))


if __name__ == "__main__":
    belge = Document(sys.argv[1])
    ust = ust_bilgi_oku(belge)
    tur, uyari = rapor_turu_belirle(ust["rapor_no"], ust["sablon_kodu"])
    print(ust)
    print("Rapor türü:", tur, "| Uyarı:", uyari)
    print(alt_bilgi_oku(belge))
    sozluk = govde_sozlugu(belge)
    print(musteri_oku(sozluk))
    print(standartlar_oku(sozluk))
    sonuc_metni = sonuc_metni_bul(belge)
    print("Sonuç metni:", sonuc_metni)
    print(sonuc_yorumla(sonuc_metni))
