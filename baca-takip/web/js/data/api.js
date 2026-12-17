// Veri erişim katmanı: hata çevirisi, rpc/tablo yardımcıları.
export const durum = { sb: null };
export const sb = () => durum.sb;
export function apiKur(istemci) { durum.sb = istemci; }

const KISIT = {
  ck_madde_aciklama: '"Uygun değil" olarak işaretlenen maddede açıklama zorunludur.',
  ck_hat_uzunluk: 'Toplam uzunluk, etkili yükseklikten küçük olamaz.',
  ck_kontrol_talep_firma: 'Talep şahsi değilse talep eden firma seçilmelidir.',
  ck_kontrol_farkli_kisi: 'Kontrolü yapan ile onaylayan aynı kişi olamaz.',
  ck_kontrol_talep_tarihi: 'Talep tarihi muayene tarihinden sonra olamaz.',
  ck_personel_myk_belge: 'MYK seviyesi seçildiyse belge numarası zorunludur.',
  ck_direnc_aciklama: '"Diğer" direnç unsuru için açıklama zorunludur.',
  ck_yuk_basinc: 'Basınç şartı işareti ölçülen değerle uyuşmuyor.',
  ck_yuk_negatif: 'Negatif basınç işareti ölçülen değerle uyuşmuyor.',
  ck_yuk_sicaklik: 'Sıcaklık farkı işareti ölçülen değerle uyuşmuyor.',
  ck_aktarim_hata: 'Hatalı satırda hata mesajı olmalıdır.',
  uq_firma_vergi_no: 'Bu vergi numarasıyla kayıtlı bir firma var.',
  uq_firma_unvan_normalize: 'Bu unvanla kayıtlı bir firma var.',
  uq_bina_ilce_adres: 'Bu adreste kayıtlı bir bina zaten var.',
  ux_musteri_ad_tel: 'Aynı ad ve telefonla kayıtlı bir müşteri zaten var.',
  ux_kontrol_tek_acik: 'Bu baca için aynı türde açık bir kontrol zaten var.',
  ux_rapor_tek_revizyon: 'Bu raporun açık bir revizyonu zaten var.',
  uq_direnc_hat_tip: 'Bu hatta aynı tür direnç unsuru zaten tanımlı; adedi artırın.',
  uq_kullanici_personel: 'Bu personel başka bir kullanıcıya bağlı.',
  uq_kullanici_eposta: 'Bu e-posta ile kayıtlı bir kullanıcı var.',
  uq_ek_dosya_yol: 'Bu dosya yolu zaten kayıtlı.',
  ck_ek_dosya_tur: 'Yalnız PDF, JPG veya PNG dosyası yüklenebilir.',
  ux_hat_aktif: 'Bu bacada aynı tipte kullanımda bir hat zaten var; eskisini pasife alın.',
  ck_kullanici_aktif_alanlar: 'Kullanıcıyı onaylarken rol ve personel seçilmelidir.',
};
// NFR-15: adı verilmemiş CHECK kısıtları "<tablo>_<sütun>_check" biçimindedir; sütun adından Türkçe ileti üretilir.
const TABLOLAR = 'adres_kisaltma hat_direnc_unsuru kontrol_madde_sonucu sizdirmazlik_testi rapor_numara_sayaci sistem_parametresi cekis_yuk_degeri kontrol_standart kontrol_maddesi esitleme_kaydi aktarim_satiri aktarim_kaydi cekis_hesabi yakici_cihaz kontrol_notu not_sablonu eposta_kaydi islem_logu baca_hatti kullanici personel standart ek_dosya musteri kontrol rapor firma bina baca ilce il'.split(' ');
const SUTUN = { cap: 'Çap', etkili_yukseklik: 'Etkili yükseklik', toplam_uzunluk: 'Toplam uzunluk', bolum_sayisi: 'Bölüm sayısı', rakim: 'Rakım',
  isil_guc_deger: 'Isıl güç', co2_orani: 'CO₂ oranı', agiz_zeta: 'Ağız zeta değeri', guvenlik_se: 'Güvenlik katsayısı (SE)', duzeltme_sh: 'Düzeltme katsayısı (SH)',
  boyut_bayt: 'Dosya boyutu (en çok 20 MB)', adet: 'Adet', test_basinci: 'Test basıncı', baca_capi: 'Baca çapı', test_uzunlugu: 'Test uzunluğu',
  izin_verilen_kacak: 'İzin verilen kaçak', olculen_kacak: 'Ölçülen kaçak', rapor_no: 'Rapor numarası', revizyon_no: 'Revizyon no', vergi_no: 'Vergi no',
  nominal_guc_kw: 'Nominal güç', atesleme_guc_kw: 'Ateşleme gücü', atik_gaz_hizi: 'Atık gaz hızı', atik_gaz_sicakligi: 'Atık gaz sıcaklığı', deneme_sayisi: 'Deneme sayısı' };
function kisitIletisi(ad) {
  const t = TABLOLAR.find(x => ad.startsWith(x + '_'));
  if (!t || !ad.endsWith('_check')) return null;
  const s = ad.slice(t.length + 1, -6);
  const et = SUTUN[s] || (s.charAt(0).toUpperCase() + s.slice(1)).replace(/_/g, ' ');
  return `"${et}" için girilen değer izin verilen aralıkta veya biçimde değil.`;
}

export class ApiHata extends Error {
  constructor(e) { super(cevir(e)); this.kod = e?.code; this.ham = e; }
}
function cevir(e) {
  if (!e) return 'Bilinmeyen hata';
  const m = String(e.message || e);
  if (/^VT\d{3}$/.test(e.code || '')) return m;
  const ks = m.match(/constraint "([^"]+)"/);
  if (ks && KISIT[ks[1]]) return KISIT[ks[1]];
  if (ks && /telefon/.test(ks[1])) return 'Telefon, 0 ile başlayan 11 haneli olmalıdır (örn. 05321234567).';
  if (ks && /eposta/.test(ks[1])) return 'E-posta adresi geçerli değil.';
  if (ks && kisitIletisi(ks[1])) return kisitIletisi(ks[1]);
  if (e.code === '23505') return 'Bu kayıt zaten var.';
  if (e.code === '23503') return 'İlişkili bir kayıt bulunamadı ya da bu kayıt başka yerde kullanılıyor.';
  if (e.code === '23502') { const k = m.match(/column "([^"]+)"/); return `Zorunlu alan boş: ${k ? k[1].replace(/_/g, ' ') : ''}`; }
  if (e.code === '23514') return 'Girilen değer kurallara uymuyor.';
  if (e.code === '22001') return 'Girilen metin alan için çok uzun.';
  if (e.code === '42501' || /row-level security/.test(m)) return 'Bu işlem için yetkiniz yok.';
  if (e.code === 'PGRST116') return 'Kayıt bulunamadı.';
  if (/Failed to fetch|NetworkError|Load failed/i.test(m)) return 'Sunucuya ulaşılamıyor. İnternet bağlantınızı kontrol edin.';
  return m;
}
export const ag_hatasi_mi = e => /Failed to fetch|NetworkError|Load failed|ulaşılamıyor/i.test(String(e?.message || e)) || (typeof navigator !== 'undefined' && !navigator.onLine);

// NFR-11 / VG-38: veri tabanının reddettiği deneme (iş kuralı VT0xx, kısıt ihlali 23xxx, veri hatası 22xxx, yetki 42501,
// adsız RAISE P0001) geri alındığı için işlem günlüğünde iz bırakmaz; ayrı bir çağrıyla hata_kaydi tablosuna yazılır.
// Ağ hatası/çevrimdışıda yazılmaz; kayıt çağrısının kendi hatası yok sayılır (döngü olmaz); kullanıcıyı bekletmez.
const KAYDEDILIR = kod => /^VT\d{3}$/.test(kod) || /^2[23][0-9A-Z]{3}$/.test(kod) || kod === '42501' || kod === 'P0001';
function hataKaydet(islem, e, args) {
  try {
    const kod = String(e?.code || '');
    if (!islem || !KAYDEDILIR(kod) || ag_hatasi_mi(e) || !sb()) return;
    let ozet = null;
    try { ozet = args == null ? null : JSON.stringify(args).slice(0, 1500); } catch { /* yok say */ }
    Promise.resolve(sb().rpc('sp_hata_kaydet', { p_islem: String(islem).slice(0, 120), p_sqlstate: kod, p_ileti: String(e.message || e).slice(0, 2000),
      p_ayrinti: { ayrinti: e.details || null, ipucu: e.hint || null, parametreler: ozet } })).then(() => {}, () => {});
  } catch { /* kayıt hatası işlemi etkilemez */ }
}

export function ac({ data, error }, islem, args) {
  if (error) { hataKaydet(islem, error, args); throw new ApiHata(error); }
  return data;
}
// Eşzamanlılık hatalarında (serileştirme 40001, kilitlenme 40P01) işlem toplam en fazla 3 kez (ilk deneme + 2 yeniden deneme) çalıştırılır; diğer hatalar hemen bildirilir.
const YENIDEN_DENE = new Set(['40001', '40P01']);
export async function rpc(ad, args) {
  for (let deneme = 1; ; deneme++) {
    const r = await sb().rpc(ad, args);
    if (r.error && YENIDEN_DENE.has(r.error.code) && deneme < 3) { await new Promise(s => setTimeout(s, 150 * deneme)); continue; }
    return ac(r, ad === 'sp_hata_kaydet' ? null : 'rpc:' + ad, args);
  }
}
export const tablo = ad => sb().from(ad);

/** Liste okuma kısayolu: arama, sıralama, sayfalama. */
export async function liste(ad, { sec = '*', filtre, sira, artan = true, limit = 50, sayfa = 0, say = true } = {}) {
  let q = sb().from(ad).select(sec, say ? { count: 'exact' } : {});
  if (filtre) q = filtre(q) || q;
  if (sira) q = q.order(sira, { ascending: artan });
  q = q.range(sayfa * limit, sayfa * limit + limit - 1);
  const r = await q;
  if (r.error) throw new ApiHata(r.error);
  return { satirlar: r.data || [], toplam: r.count ?? (r.data || []).length };
}
export async function tek(ad, kolon, deger, sec = '*') {
  const r = await sb().from(ad).select(sec).eq(kolon, deger).maybeSingle();
  if (r.error) throw new ApiHata(r.error);
  return r.data;
}
export async function ekle(ad, veri) { const r = await sb().from(ad).insert(veri).select().single(); return ac(r, 'ekle:' + ad, veri); }
export async function guncelle(ad, kolon, deger, veri) { const r = await sb().from(ad).update(veri).eq(kolon, deger).select().single(); return ac(r, 'guncelle:' + ad, { [kolon]: deger, ...veri }); }
