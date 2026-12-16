// Baca ayrıntısı: bilgiler, yakıcı cihazlar, hatlar ve direnç unsurları, kontrol geçmişi.
import { esc, $, $$, chip, fmtTarih, fmtSayi, tabloHtml, onayla, toast, secenekler, etiket, IKON, yetkili } from '../lib/ui.js';
import { rpc, tek, liste, ekle, guncelle, tablo, ac } from '../data/api.js';
import { formPenceresi, firmalar, personeller } from '../lib/ortak.js';

export const BASLIK = 'Baca';
const KW = 859.845;

export async function bacaFormAc(kayit = {}) {
  const [f, p] = await Promise.all([firmalar(), personeller()]);
  const firmaSec = f.map(x => [x.firma_id, x.unvan]);
  const alanlar = [
    { ad: 'baca_tanimi', etiket: 'Baca tanımı', tip: 'metin', s: 3, max: 100, placeholder: 'örn. Kombi bacası, A Blok kazan bacası' },
    { ad: 'tesisat_no', etiket: 'Tesisat no', tip: 'metin', s: 1, max: 20 }, { ad: 'abone_no', etiket: 'Abone no', tip: 'metin', s: 2, max: 20 },
    { ad: 'yakma_tertibati', etiket: 'Yakma tertibatı', tip: 'secim', zorunlu: true, s: 2, secenekler: secenekler('yakma_tertibati'), varsayilan: 'B_TIPI' },
    { ad: 'baca_konumu', etiket: 'Baca konumu', tip: 'secim', zorunlu: true, s: 2, secenekler: secenekler('baca_konumu'), varsayilan: 'BINA_DISI' },
    { ad: 'baca_statusu', etiket: 'Baca durumu', tip: 'secim', zorunlu: true, s: 2, secenekler: secenekler('baca_statusu'), varsayilan: 'YENI', yardim: 'Yeni baca: proje → montaj → sızdırmazlık sırası zorunlu.' },
    { ad: 'imalatci_firma_id', etiket: 'İmalatçı firma', tip: 'secim', s: 3, secenekler: firmaSec }, { ad: 'montajci_firma_id', etiket: 'Montajcı firma', tip: 'secim', s: 3, secenekler: firmaSec },
    { ad: 'myk3_personel_id', etiket: 'MYK Seviye 3 personel', tip: 'secim', s: 2, secenekler: p.filter(x => x.myk_seviye !== 'YOK').map(x => [x.personel_id, `${x.ad} ${x.soyad} (${etiket('myk_seviye', x.myk_seviye)})`]) },
    { ad: 'myk4_personel_id', etiket: 'MYK Seviye 4 personel', tip: 'secim', s: 2, secenekler: p.filter(x => x.myk_seviye === 'SEVIYE_4').map(x => [x.personel_id, `${x.ad} ${x.soyad}`]) },
    { ad: 'montaj_tarihi', etiket: 'Montaj tarihi', tip: 'tarih', s: 2 },
    { ad: 'ek_bilgi', etiket: 'Ek bilgi', tip: 'uzunmetin', s: 6 },
  ];
  // baca durumu yalnız eklemede seçilir; sonra yalnız sızdırmazlık raporunun onayıyla "mevcut" olur (0011, VG-55)
  if (kayit.baca_id) alanlar.splice(alanlar.findIndex(a => a.ad === 'baca_statusu'), 1);
  return formPenceresi({ baslik: kayit.baca_id ? 'Baca bilgilerini düzenle' : 'Yeni baca', alanlar, kayit, genis: true,
    kaydet: async v => kayit.baca_id ? guncelle('baca', 'baca_id', kayit.baca_id, v) : ekle('baca', { ...v, bina_id: kayit.bina_id }) });
}

// yerine: değiştirilen eski cihazın kimliği; yeni cihaz eklenir, eskisi silinmeden pasife alınır (FR-14, VG-12)
function cihazFormAc(baca_id, kayit = {}, yerine = null) {
  const alanlar = [
    { ad: 'marka', etiket: 'Marka', tip: 'metin', zorunlu: true, s: 2, max: 80 }, { ad: 'model', etiket: 'Model', tip: 'metin', zorunlu: true, s: 2, max: 80 },
    { ad: 'yakit_turu', etiket: 'Yakıt', tip: 'secim', zorunlu: true, s: 2, secenekler: secenekler('yakit_turu'), varsayilan: 'DOGALGAZ' },
    { ad: 'isil_guc_deger', etiket: 'Isıl güç', tip: 'sayi', zorunlu: true, s: 2, min: 0.01, step: 0.01 },
    { ad: 'isil_guc_birim', etiket: 'Birim', tip: 'secim', zorunlu: true, s: 1, secenekler: secenekler('isil_guc_birim'), varsayilan: 'KW' },
    { ad: 'cihaz_sayisi', etiket: 'Adet', tip: 'sayi', zorunlu: true, s: 1, min: 1, step: 1, varsayilan: 1 },
    { ad: 'brulor_tipi', etiket: 'Brülör', tip: 'secim', s: 2, secenekler: secenekler('brulor_tipi'), varsayilan: 'DIGER' },
    { ad: 'atik_gaz_sicakligi', etiket: 'Atık gaz sıcaklığı (°C)', tip: 'sayi', s: 2, min: 0, max: 600 },
    { ad: 'cikis_capi', etiket: 'Cihaz çıkış çapı (mm)', tip: 'sayi', s: 2, min: 50, max: 1000, step: 1 },
    { ad: 'seri_no', etiket: 'Seri no', tip: 'metin', s: 2, max: 50 }, { ad: 'saft_olculeri', etiket: 'Şaft ölçüleri', tip: 'metin', s: 2, max: 50 },
    { ad: 'ilave_bilgi', etiket: 'İlave bilgi', tip: 'uzunmetin', s: 6 },
    ...(kayit.cihaz_id ? [{ ad: 'aktif_mi', etiket: 'Kullanımda', tip: 'onay', s: 6, yardim: 'Cihaz değiştirildiyse işareti kaldırın: kayıt silinmez, geçmiş raporlarda korunur (FR-14).' }] : []),
  ];
  return formPenceresi({ baslik: yerine ? 'Cihazı değiştir (eskisi geçmişte kalır)' : kayit.cihaz_id ? 'Cihazı düzenle' : 'Yakıcı cihaz ekle', alanlar, kayit, genis: true,
    ek: '<div id="donusum" class="bilgi-kutu kucuk" style="margin-top:12px">1 kW = 859,845 kcal/h. Sistem her iki birimde de saklar; kW girilirse kcal/h otomatik hesaplanır.</div>',
    kur: g => { const guncelle_ = () => { const d = Number($('[name=isil_guc_deger]', g).value), b = $('[name=isil_guc_birim]', g).value; if (d > 0) $('#donusum', g).innerHTML = b === 'KW' ? `<b>${fmtSayi(d)} kW</b> = <b>${fmtSayi(d * KW)} kcal/h</b>` : `<b>${fmtSayi(d)} kcal/h</b> = <b>${fmtSayi(d / KW, 3)} kW</b>`; };
      ['isil_guc_deger', 'isil_guc_birim'].forEach(n => $(`[name=${n}]`, g).addEventListener('input', guncelle_)); },
    kaydet: async v => {
      if (kayit.cihaz_id) return guncelle('yakici_cihaz', 'cihaz_id', kayit.cihaz_id, v);
      const yeni = await ekle('yakici_cihaz', { ...v, baca_id });
      if (yerine) await guncelle('yakici_cihaz', 'cihaz_id', yerine, { aktif_mi: false });
      return yeni;
    } });
}

async function hatFormAc(baca_id, kayit = {}) {
  const f = await firmalar();
  const alanlar = [
    { ad: 'hat_tipi', etiket: 'Hat tipi', tip: 'secim', zorunlu: true, s: 2, secenekler: secenekler('hat_tipi'), varsayilan: 'DIKEY' },
    { ad: 'uretici_firma_id', etiket: 'Üretici', tip: 'secim', s: 2, secenekler: f.map(x => [x.firma_id, x.unvan]) }, { ad: 'model', etiket: 'Model', tip: 'metin', s: 2, max: 80 },
    { ad: 'cap', etiket: 'İç çap (mm)', tip: 'sayi', zorunlu: true, s: 2, min: 50, max: 2000, step: 1 },
    { ad: 'etkili_yukseklik', etiket: 'Etkili yükseklik (m)', tip: 'sayi', zorunlu: true, s: 2, min: 0, step: 0.01 },
    { ad: 'toplam_uzunluk', etiket: 'Toplam uzunluk (m)', tip: 'sayi', zorunlu: true, s: 2, min: 0.01, step: 0.01, yardim: 'Etkili yükseklikten küçük olamaz.' },
    { ad: 'bolum_sayisi', etiket: 'Bölüm sayısı', tip: 'sayi', zorunlu: true, s: 2, min: 1, step: 1, varsayilan: 1 },
    { ad: 'malzeme', etiket: 'Malzeme', tip: 'metin', s: 2, max: 80 }, { ad: 'sistem_tanimi', etiket: 'Sistem tanımı', tip: 'metin', s: 2, max: 100 },
    { ad: 'et_kalinligi', etiket: 'Et kalınlığı (mm)', tip: 'sayi', s: 2, min: 0.01, step: 0.01 }, { ad: 'puruzluluk', etiket: 'Pürüzlülük (mm)', tip: 'sayi', s: 2, min: 0, step: 0.001 },
    ...(kayit.hat_id ? [{ ad: 'aktif_mi', etiket: 'Kullanımda', tip: 'onay', s: 6, yardim: 'Hat yenilendiyse işareti kaldırın: kayıt silinmez, geçmiş raporlarda korunur (FR-14).' }] : []),
  ];
  return formPenceresi({ baslik: kayit.hat_id ? 'Hattı düzenle' : 'Baca hattı ekle', alanlar, kayit, genis: true,
    kaydet: async v => kayit.hat_id ? guncelle('baca_hatti', 'hat_id', kayit.hat_id, v) : ekle('baca_hatti', { ...v, baca_id }) });
}
function direncFormAc(hat_id) {
  const alanlar = [{ ad: 'unsur_tipi', etiket: 'Unsur', tip: 'secim', zorunlu: true, s: 3, secenekler: secenekler('direnc_tipi') },
    { ad: 'adet', etiket: 'Adet', tip: 'sayi', zorunlu: true, s: 1, min: 1, step: 1, varsayilan: 1 }, { ad: 'aciklama', etiket: 'Açıklama', tip: 'metin', s: 6, max: 100, yardim: '"Diğer" için zorunlu.' }];
  return formPenceresi({ baslik: 'Direnç unsuru ekle', alanlar, kaydet: async v => ekle('hat_direnc_unsuru', { ...v, hat_id }) });
}

export async function render({ kok, prm, kullanici, yenile, git }) {
  const id = Number(prm.id);
  const [b, cihazlar, hatlar, kontroller, eskiCihaz] = await Promise.all([
    tek('baca', 'baca_id', id),
    liste('yakici_cihaz', { filtre: q => q.eq('baca_id', id).eq('aktif_mi', true), sira: 'cihaz_id', artan: true, say: false }),
    liste('baca_hatti', { filtre: q => q.eq('baca_id', id).eq('aktif_mi', true), sira: 'hat_id', artan: true, say: false }),
    liste('v_kontrol_liste', { filtre: q => q.eq('baca_id', id), sira: 'muayene_tarihi', artan: false, limit: 50, say: false }),
    liste('yakici_cihaz', { filtre: q => q.eq('baca_id', id).eq('aktif_mi', false), sira: 'cihaz_id', artan: false, say: false }),
  ]);
  if (!b) { kok.innerHTML = '<div class="kart bos">Baca bulunamadı.</div>'; return; }
  const [bina, direncler, firmaListe, perListe] = await Promise.all([
    tek('v_bina_ozet', 'bina_id', b.bina_id),
    hatlar.satirlar.length ? liste('hat_direnc_unsuru', { filtre: q => q.in('hat_id', hatlar.satirlar.map(h => h.hat_id)), sira: 'direnc_id', artan: true, say: false }) : { satirlar: [] },
    firmalar(), personeller()]);
  const f = i => firmaListe.find(x => x.firma_id === i)?.unvan, p = i => { const x = perListe.find(y => y.personel_id === i); return x ? `${x.ad} ${x.soyad}` : ''; };
  const yazar = yetkili('kayit', kullanici.rol), kontrolcu = yetkili('kontrol', kullanici.rol);
  const onayliTurler = new Set(kontroller.satirlar.filter(k => k.rapor_durumu === 'ONAYLANDI' && k.sonuc === 'UYGUN').map(k => k.kontrol_turu));
  const acikTurler = new Set(kontroller.satirlar.filter(k => k.durum === 'ACIK').map(k => k.kontrol_turu));
  let sonraki = null;
  if (b.baca_statusu === 'YENI') sonraki = !onayliTurler.has('PROJE') ? 'PROJE' : !onayliTurler.has('MONTAJ') ? 'MONTAJ' : !onayliTurler.has('SIZDIRMAZLIK') ? 'SIZDIRMAZLIK' : null;
  const toplamKcal = cihazlar.satirlar.reduce((a, c) => a + Number(c.isil_guc_kcal_h) * c.cihaz_sayisi, 0);
  const A = (ikon = 'arti') => IKON[ikon].replace('<svg', '<svg width="16" height="16"');

  kok.innerHTML = `
  <div class="sayfa-baslik"><div><div class="muted kucuk"><a href="#/binalar">Müşteri ve bina</a> › <a href="#/bina/${b.bina_id}">${esc(bina?.adres_ham || 'Bina')}</a> ›</div>
    <h1>${esc(b.baca_tanimi || 'Baca #' + b.baca_id)}</h1><p>${chip('baca_statusu', b.baca_statusu)} ${etiket('yakma_tertibati', b.yakma_tertibati)} · ${etiket('baca_konumu', b.baca_konumu)}${b.tesisat_no ? ' · Tesisat ' + esc(b.tesisat_no) : ''}</p></div><span class="bosluk"></span>
    ${yazar ? '<button class="btn" id="duzenle">Düzenle</button>' : ''}${kontrolcu ? `<a class="btn birincil" href="#/kontrol/yeni?baca=${id}">${A()} Yeni kontrol</a>` : ''}</div>
  ${sonraki && kontrolcu ? `<div class="bilgi-kutu" style="margin-bottom:16px"><b>Yeni baca süreci:</b> proje → montaj → sızdırmazlık. Sıradaki adım: <b>${esc(etiket('kontrol_turu', sonraki))}</b>
    ${acikTurler.has(sonraki) ? ' (açık bir kontrol var, devam edin)' : `— <a href="#/kontrol/yeni?baca=${id}&tur=${sonraki}">kontrolü başlat</a>`}</div>` : ''}
  <div class="izgara g2">
    <section class="kart"><h2>Baca bilgileri</h2><table class="tablo"><tbody>
      <tr><td class="muted">Abone no</td><td>${esc(b.abone_no || '—')}</td></tr><tr><td class="muted">İmalatçı</td><td>${esc(f(b.imalatci_firma_id) || '—')}</td></tr>
      <tr><td class="muted">Montajcı</td><td>${esc(f(b.montajci_firma_id) || '—')}</td></tr><tr><td class="muted">MYK-3 / MYK-4</td><td>${esc(p(b.myk3_personel_id) || '—')} / ${esc(p(b.myk4_personel_id) || '—')}</td></tr>
      <tr><td class="muted">Montaj tarihi</td><td>${fmtTarih(b.montaj_tarihi) || '—'}</td></tr><tr><td class="muted">Toplam ısıl güç</td><td class="num">${toplamKcal ? `${fmtSayi(toplamKcal, 0)} kcal/h (${fmtSayi(toplamKcal / KW, 1)} kW)` : '—'}</td></tr>
      ${b.ek_bilgi ? `<tr><td class="muted">Ek bilgi</td><td>${esc(b.ek_bilgi)}</td></tr>` : ''}</tbody></table></section>
    <section class="kart"><div class="kart-baslik"><h2>Kontrol geçmişi</h2></div>${tabloHtml({ kolonlar: [
      { baslik: 'Kontrol', hucre: s => `${esc(etiket('kontrol_turu', s.kontrol_turu))}${s.revizyon_mu ? ' <span class="etiket mor">Rev.</span>' : ''}<div class="kucuk muted">${fmtTarih(s.muayene_tarihi)} · ${esc(s.rapor_no || 'rapor yok')}</div>` },
      { baslik: 'Sonuç', hucre: s => s.durum === 'ACIK' ? chip('kontrol_durumu', 'ACIK') : chip('kontrol_sonucu', s.sonuc) || chip('kontrol_durumu', s.durum) },
    ], satirlar: kontroller.satirlar, git: s => s.rapor_id && s.durum !== 'ACIK' ? '#/rapor/' + s.rapor_id : '#/kontrol/' + s.kontrol_id, bos: 'Bu bacada kontrol yok.' })}</section>
  </div>
  <section class="kart" style="margin-top:16px"><div class="kart-baslik"><h2>Yakıcı cihazlar</h2><span class="bosluk"></span>${yazar ? `<button class="btn kucuk" id="cihaz-ekle">${A()} Cihaz</button>` : ''}</div>
    ${tabloHtml({ kolonlar: [
      { baslik: 'Cihaz', hucre: s => `<b>${esc(s.marka)} ${esc(s.model)}</b><div class="kucuk muted">${esc(etiket('yakit_turu', s.yakit_turu))} · ${esc(etiket('brulor_tipi', s.brulor_tipi))}</div>` },
      { baslik: 'Isıl güç', sinif: 'sag num', hucre: s => `${fmtSayi(s.isil_guc_deger)} ${esc(etiket('isil_guc_birim', s.isil_guc_birim))}<div class="kucuk muted">${fmtSayi(s.isil_guc_kcal_h, 0)} kcal/h</div>` },
      { baslik: 'Adet', sinif: 'sag num', alan: 'cihaz_sayisi' }, { baslik: 'Atık gaz °C', sinif: 'sag num', hucre: s => s.atik_gaz_sicakligi ?? '—' }, { baslik: 'Çıkış Ø', sinif: 'sag num', hucre: s => s.cikis_capi ? s.cikis_capi + ' mm' : '—' },
      { baslik: '', sinif: 'sag', hucre: s => yazar ? `${s.aktif_mi ? `<button class="btn kucuk" data-cihaz-degistir="${s.cihaz_id}" title="Yeni cihaz eklenir, bu cihaz pasife alınır">Değiştir</button> ` : ''}<button class="btn kucuk" data-cihaz="${s.cihaz_id}">Düzelt</button>` : '' },
    ], satirlar: cihazlar.satirlar, bos: 'Bu bacaya bağlı cihaz kaydı yok.' })}
    ${eskiCihaz.satirlar.length ? `<p class="muted kucuk" style="margin:10px 0 0">Önceki (kullanımdan kalkmış) cihazlar: ${eskiCihaz.satirlar.map(c => `${esc(c.marka)} ${esc(c.model)} · ${fmtSayi(c.isil_guc_deger)} ${esc(etiket('isil_guc_birim', c.isil_guc_birim))}`).join('; ')}. Geçmiş raporlarda bu cihazlar korunur.</p>` : ''}</section>
  <section class="kart" style="margin-top:16px"><div class="kart-baslik"><h2>Baca hatları</h2><span class="bosluk"></span>${yazar ? `<button class="btn kucuk" id="hat-ekle">${A()} Hat</button>` : ''}</div>
    ${hatlar.satirlar.length ? hatlar.satirlar.map(h => { const d = direncler.satirlar.filter(x => x.hat_id === h.hat_id); return `<div style="padding:10px 0;border-bottom:1px solid var(--line-2)">
      <div class="satir"><b>${esc(etiket('hat_tipi', h.hat_tipi))} hat</b><span class="muted">Ø${h.cap} mm · etkili ${fmtSayi(h.etkili_yukseklik)} m · toplam ${fmtSayi(h.toplam_uzunluk)} m · ${esc(h.malzeme || '')}</span><span class="bosluk"></span>
        ${yazar ? `<button class="btn kucuk" data-hat="${h.hat_id}">Düzenle</button><button class="btn kucuk" data-direnc="${h.hat_id}">${A()} Direnç</button>` : ''}</div>
      <div class="satir" style="margin-top:6px">${d.length ? d.map(x => `<span class="etiket">${esc(etiket('direnc_tipi', x.unsur_tipi))} × ${x.adet}${x.aciklama ? ' · ' + esc(x.aciklama) : ''}</span>`).join('') : '<span class="faint kucuk">Direnç unsuru yok</span>'}</div></div>`; }).join('') : '<div class="bos">Hat bilgisi girilmemiş.</div>'}</section>`;

  $('#duzenle')?.addEventListener('click', async () => { if (await bacaFormAc(b)) yenile(); });
  $('#cihaz-ekle')?.addEventListener('click', async () => { if (await cihazFormAc(id)) yenile(); });
  $('#hat-ekle')?.addEventListener('click', async () => { if (await hatFormAc(id)) yenile(); });
  $$('[data-cihaz-degistir]', kok).forEach(bt => bt.onclick = async () => {
    const { cihaz_id, aktif_mi, baca_id: _b, isil_guc_kcal_h, olusturma_zamani, guncelleme_zamani, seri_no, ...eski } = cihazlar.satirlar.find(x => x.cihaz_id == bt.dataset.cihazDegistir);
    if (await cihazFormAc(id, eski, cihaz_id)) yenile(); });
  $$('[data-cihaz]', kok).forEach(bt => bt.onclick = async () => { if (await cihazFormAc(id, cihazlar.satirlar.find(x => x.cihaz_id == bt.dataset.cihaz))) yenile(); });
  $$('[data-hat]', kok).forEach(bt => bt.onclick = async () => { if (await hatFormAc(id, hatlar.satirlar.find(x => x.hat_id == bt.dataset.hat))) yenile(); });
  $$('[data-direnc]', kok).forEach(bt => bt.onclick = async () => { if (await direncFormAc(Number(bt.dataset.direnc))) yenile(); });
  $$('[data-git]', kok).forEach(tr => tr.onclick = e => { if (!e.target.closest('a,button')) git(tr.dataset.git.replace(/^#/, '')); });
}
