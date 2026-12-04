"""Ana program: 'girdi' klasöründeki Word raporlarını okuyup
'cikti/aktarim.xlsx' dosyasına yazar.

Kullanım:
    python donustur.py              (girdi -> cikti/aktarim.xlsx)
    python donustur.py <girdi> <cikti.xlsx>
"""
import re
import sys
from collections import defaultdict
from pathlib import Path

from docx import Document
from openpyxl import Workbook
from openpyxl.styles import Font
from openpyxl.utils import get_column_letter

import ortak
import tip_montaj_periyodik
import tip_proje
import tip_sizdirmazlik

# Rapor türüne göre hangi modülün kullanılacağı
TIP_MODULLERI = {
    "Proje": tip_proje,
    "Montaj": tip_montaj_periyodik,
    "Periyodik": tip_montaj_periyodik,
    "Sızdırmazlık": tip_sizdirmazlik,
}

# Aktarım şablonundaki sütun adları (ilk sütunlar, bu sırayla)
SABLON_SUTUNLARI = {
    "rapor_no": "Rapor No",
    "rapor_tipi": "Rapor Tipi",
    "rapor_tarihi": "Rapor Tarihi",
    "muayene_tarihi": "Muayene Tarihi",
    "musteri_adi": "Müşteri Adı",
    "telefon": "Müşteri Telefon",
    "eposta": "Müşteri E-posta",
    "tesisat_no": "Tesisat No",
    "il": "İl",
    "ilce": "İlçe",
    "adres": "Adres",
    "sonuc": "Sonuç",
    "muayeneyi_yapan": "Muayeneyi Yapan",
    "onaylayan": "Onaylayan",
    "standartlar": "Standartlar",
}


def rapor_oku(yol):
    """Bir Word raporunu okuyup (satır sözlüğü, uyarılar) döndürür."""
    belge = Document(yol)
    satir, uyarilar = {}, []

    # Ortak bilgiler
    ust = ortak.ust_bilgi_oku(belge)
    tur, u = ortak.rapor_turu_belirle(ust["rapor_no"], ust["sablon_kodu"])
    if u:
        uyarilar.append(u)
    satir["rapor_no"] = ust["rapor_no"]
    satir["rapor_tipi"] = tur
    satir["rapor_tarihi"] = ust["rapor_tarihi"]
    satir["muayene_tarihi"] = ust["muayene_tarihi"]
    for alan in ("rapor_no", "rapor_tarihi", "muayene_tarihi"):
        if not satir[alan]:
            uyarilar.append(f"Üst bilgide '{alan}' bulunamadı")

    satir.update(ortak.alt_bilgi_oku(belge))
    sozluk = ortak.govde_sozlugu(belge)

    musteri, u = ortak.musteri_oku(sozluk)
    satir.update(musteri)
    uyarilar.extend(u)

    standartlar, u = ortak.standartlar_oku(sozluk)
    satir["standartlar"] = "; ".join(standartlar)
    uyarilar.extend(u)

    sonuc_metni = ortak.sonuc_metni_bul(belge)
    sonuc, u = ortak.sonuc_yorumla(sonuc_metni)
    satir["sonuc"] = sonuc
    satir["sonuc_metni"] = sonuc_metni
    uyarilar.extend(u)
    uyarilar.extend(ortak.standart_tutarliligi(standartlar, sonuc_metni))

    # Türe özel bilgiler
    modul = TIP_MODULLERI.get(tur)
    if modul is None:
        uyarilar.append("Rapor türü bilinmediği için türe özel bilgiler okunmadı")
        return satir, uyarilar
    ozel, u = modul.oku(belge, sozluk)
    satir.update(ozel)
    uyarilar.extend(u)

    # Sızdırmazlıkta ölçümden hesaplanan sonuç ile rapordaki cümle tutarlı mı?
    hesap = satir.get("hesaplanan_test_sonucu")
    if hesap and sonuc:
        if (hesap == "SAĞLADI") != (sonuc == "UYGUN"):
            uyarilar.append(f"Rapordaki sonuç ({sonuc}) ile ölçümden hesaplanan sonuç ({hesap}) çelişiyor")
    return satir, uyarilar


def uyari_turu(uyari):
    """Uyarı metnindeki değişken kısımları (tırnak ve parantez içleri, sayılar)
    atarak uyarının türünü bulur. Ör.
    "Sayı okunamadı, ham değer korunmalı: '180 mm (1-2)'" → "Sayı okunamadı, ham değer korunmalı: …"
    """
    tur = re.sub(r"'[^']*'", "…", uyari)       # tırnak içindeki değerler
    tur = re.sub(r"\([^)]*\)", "(…)", tur)       # parantez içleri
    tur = re.sub(r"\d+", "N", tur)              # sayılar
    return tur


def uyari_ozeti(uyari_kayitlari):
    """Uyarıları türe göre gruplar.
    Dönüş: [[tür, adet, rapor sayısı, raporlar, örnek], ...] (en sık olan önce)"""
    gruplar = defaultdict(list)
    for dosya, rapor_no, uyari in uyari_kayitlari:
        gruplar[uyari_turu(uyari)].append((rapor_no or dosya, uyari))
    ozet = []
    for tur, kayitlar in gruplar.items():
        raporlar = sorted({r for r, _ in kayitlar})
        ozet.append([tur, len(kayitlar), len(raporlar), ", ".join(raporlar), kayitlar[0][1]])
    ozet.sort(key=lambda satir: satir[1], reverse=True)
    return ozet


# Sütunların gruplanması: (grup sırası, anahtar ya da önek listesi)
SUTUN_GRUPLARI = [
    (0, ["kaynak_dosya", "uyari_sayisi"]),
    (1, list(SABLON_SUTUNLARI)),
    (2, ["yakma_tertibati", "baca_konumu", "imalatci_firma", "montajci_firma", "ek_bilgiler"]),
    (3, ["myk"]),
    (4, ["cihaz_", "yakit_", "isil_guc", "atik_gaz", "cikis_capi", "brulor", "seri_no",
         "saft_", "sehir", "rakim"]),
    (5, ["yatay_"]),
    (6, ["dikey_", "hat_ilave"]),
    (7, ["M0", "M1", "M2"]),
    (8, ["cekis_", "proje_"]),
    (9, ["test_", "kullanilan_aparat", "kesit_", "baca_capi", "izin_verilen", "olculen_",
         "hesaplanan_", "ilave_bilgiler"]),
    (10, ["notlar", "sonuc_metni"]),
]


def sutun_grubu(anahtar):
    """Bir sütunun hangi gruba girdiğini bulur. Bilinmeyenler en sona gider.
    Önce birebir eşleşme aranır, sonra önek. Böylece 'sonuc' (şablon sütunu)
    ile 'sonuc_metni' birbirine karışmaz."""
    for sira, adlar in SUTUN_GRUPLARI:
        if anahtar in adlar:
            return sira
    for sira, adlar in SUTUN_GRUPLARI[2:]:   # ilk iki grup yalnızca birebir eşleşir
        for ad in adlar:
            if anahtar.startswith(ad):
                return sira
    return 99


def sutunlari_sirala(satirlar):
    """Sütunları gruplara göre sıralar. Aynı gruptakiler okundukları sırada kalır.
    Böylece dosyaların sırası değişse de sütun sırası hep aynı olur."""
    gorulen = []
    for satir in satirlar:
        for anahtar in satir:
            if anahtar not in gorulen:
                gorulen.append(anahtar)
    for anahtar in SABLON_SUTUNLARI:       # şablon sütunları veri olmasa da bulunsun
        if anahtar not in gorulen:
            gorulen.append(anahtar)

    def siralama_anahtari(anahtar):
        grup = sutun_grubu(anahtar)
        if grup == 1:                      # şablon sütunları tanımlı sırada
            return (grup, list(SABLON_SUTUNLARI).index(anahtar))
        if grup == 0:
            return (grup, SUTUN_GRUPLARI[0][1].index(anahtar))
        return (grup, gorulen.index(anahtar))

    return sorted(gorulen, key=siralama_anahtari)


def sayfaya_yaz(sayfa, basliklar, satirlar):
    sayfa.append(basliklar)
    for hucre in sayfa[1]:
        hucre.font = Font(bold=True)
    for satir in satirlar:
        sayfa.append(satir)
    sayfa.freeze_panes = "A2"
    for i, baslik in enumerate(basliklar, start=1):
        sayfa.column_dimensions[get_column_letter(i)].width = min(max(len(str(baslik)) + 2, 12), 40)


def main(girdi_klasoru="girdi", cikti_dosyasi="cikti/aktarim.xlsx"):
    girdi = Path(girdi_klasoru)
    # '~$' ile başlayanlar Word açıkken oluşan geçici dosyalardır
    dosyalar = sorted(d for d in girdi.glob("*.docx") if not d.name.startswith("~$"))
    if not dosyalar:
        print(f"'{girdi}' klasöründe .docx dosyası bulunamadı.")
        return

    satirlar, uyari_kayitlari, hatalar = [], [], []
    for yol in dosyalar:
        try:
            satir, uyarilar = rapor_oku(yol)
        except Exception as hata:            # bir dosya hatalıysa diğerlerine devam
            hatalar.append([yol.name, type(hata).__name__, str(hata)])
            print(f"HATA     {yol.name}: {hata}")
            continue
        satir = {"kaynak_dosya": yol.name, **satir, "uyari_sayisi": len(uyarilar)}
        satirlar.append(satir)
        for u in uyarilar:
            uyari_kayitlari.append([yol.name, satir.get("rapor_no"), u])
        durum = "UYARI   " if uyarilar else "TAMAM   "
        print(f"{durum} {yol.name} ({satir.get('rapor_tipi')}, {len(uyarilar)} uyarı)")

    sira = sutunlari_sirala(satirlar)
    basliklar = [SABLON_SUTUNLARI.get(a, a) for a in sira]

    kitap = Workbook()
    veri = kitap.active
    veri.title = "Veri"
    sayfaya_yaz(veri, basliklar, [[s.get(a) for a in sira] for s in satirlar])
    ozet = uyari_ozeti(uyari_kayitlari)
    sayfaya_yaz(kitap.create_sheet("Uyarı Özeti"),
                ["Uyarı türü", "Adet", "Rapor sayısı", "Raporlar", "Örnek"], ozet)
    sayfaya_yaz(kitap.create_sheet("Uyarılar"), ["Dosya", "Rapor No", "Uyarı"], uyari_kayitlari)
    sayfaya_yaz(kitap.create_sheet("Hatalar"), ["Dosya", "Hata türü", "Mesaj"], hatalar)

    Path(cikti_dosyasi).parent.mkdir(parents=True, exist_ok=True)
    kitap.save(cikti_dosyasi)
    print(f"\n{len(satirlar)} rapor okundu, {len(uyari_kayitlari)} uyarı, {len(hatalar)} hata.")
    if ozet:
        print("\nUyarı özeti:")
        for tur, adet, rapor_sayisi, _, _ in ozet:
            print(f"  {adet:3} uyarı / {rapor_sayisi:2} rapor  {tur}")
    print(f"Çıktı: {cikti_dosyasi}")


if __name__ == "__main__":
    main(*sys.argv[1:3])
