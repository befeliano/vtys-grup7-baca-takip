// Kontrol formu: tür'e göre sekmeler (çekiş hesabı / kontrol listesi / sızdırmazlık), standart-not, ek dosya, kaydet, rapor üret.
import { esc, $, $$, chip, chipMetin, fmtTarih, fmtZaman, fmtSayi, bugun, etiket, secenekler, toast, onayla, modal, uuid, tabloHtml, yetkili } from '../lib/ui.js';
import { rpc, tek, liste, sb, ApiHata, ag_hatasi_mi, ekle } from '../data/api.js';
import { maddeler as maddeListesi, standartlar as standartListesi, notSablonlari, personeller, firmalar, adSoyad } from '../lib/ortak.js';
import * as offline from '../lib/offline.js';

export const BASLIK = 'Kontrol';
const KW = 859.845;

const HESAP_ALANLARI = [
  ['hesap_yazilimi', 'Hesap yazılımı', 'metin', 2], ['yazilim_surumu', 'Yazılım sürümü', 'metin', 1], ['hesap_standardi', 'Hesap standardı', 'secim:hesap_standardi', 2], ['hesap_tarihi', 'Hesap tarihi', 'tarih', 1],
  ['atik_gaz_tesisati_turu', 'Atık gaz tesisatı türü', 'metin', 2], ['guzergah', 'Güzergâh', 'secim:guzergah', 2], ['hava_temini', 'Hava temini', 'metin', 2],
  ['kurulum_odasi', 'Kurulum odası', 'metin', 2], ['agiz_tipi', 'Baca ağzı tipi', 'metin', 2], ['agiz_zeta', 'Ağız direnç katsayısı ζ', 'sayi', 1], ['mekan', 'Mekân', 'metin', 1],
  ['rakim', 'Rakım (m)', 'sayi', 1], ['guvenlik_se', 'Emniyet katsayısı SE', 'sayi', 1], ['duzeltme_sh', 'Düzeltme katsayısı SH', 'sayi', 1],
  ['t_baca_agzi', 'Baca ağzı sıc. (°C)', 'sayi', 1], ['t_disarida', 'Dış sıcaklık (°C)', 'sayi', 1], ['t_isitilmayan', 'Isıtılmayan alan (°C)', 'sayi', 1],
  ['t_sicak_alan', 'Sıcak alan (°C)', 'sayi', 1], ['t_cevre_havasi', 'Çevre havası (°C)', 'sayi', 1], ['isletme_turu', 'İşletme türü', 'metin', 2],
];
const YUK_GIRDI = [
  ['nominal_guc_kw', 'Nominal ısıl güç (kW)', true], ['atesleme_guc_kw', 'Ateşleme gücü (kW)'], ['co2_orani', 'CO₂ oranı (%)'], ['atik_gaz_debisi', 'Atık gaz debisi (g/s)'],
  ['yanma_havasi_debisi', 'Yanma havası debisi (g/s)'], ['hava_ihtiyaci', 'Hava ihtiyacı (m³/h)'], ['atik_gaz_sicakligi', 'Atık gaz sıcaklığı (°C)'],
  ['azami_sevk_basinci', 'Azami sevk basıncı (Pa)'], ['gercek_sevk_basinci', 'Gerçek sevk basıncı (Pa)'], ['atik_gaz_hizi', 'Atık gaz hızı (m/s)'],
];
const YUK_DENETIM = [['basinc_sarti', 'Basınç şartı  PZ − PZe (Pa)', 'Pozitif/sıfır olmalı'], ['negatif_basinc', 'Negatif basınç  PZ − PLU (Pa)', 'Pozitif/sıfır olmalı'], ['sicaklik_farki', 'Sıcaklık farkı  tiob − tg (°C)', 'Pozitif/sıfır olmalı']];
const SZ_ALANLARI = [
  ['cihaz_marka', 'Ölçüm cihazı markası', 'metin', 2], ['cihaz_model', 'Model', 'metin', 2], ['cihaz_seri_no', 'Seri no', 'metin', 2],
  ['kalibrasyon_tarihi', 'Kalibrasyon tarihi', 'tarih', 2], ['test_yontemi', 'Test yöntemi', 'metin', 4],
  ['test_basinci', 'Test basıncı (Pa)', 'sayi', 2], ['baca_capi', 'Baca çapı (mm)', 'sayi', 2], ['test_uzunlugu', 'Test uzunluğu (m)', 'sayi', 2],
  ['kacak_birimi', 'Kaçak birimi', 'secim:kacak_birimi', 2], ['izin_verilen_kacak', 'İzin verilen kaçak', 'sayi', 2], ['olculen_kacak', 'Ölçülen kaçak', 'sayi', 2],
];

export async function render({ kok, prm, kullanici, durum, git, yenile }) {
  const id = Number(prm.id);
  const k = await tek('kontrol', 'kontrol_id', id);
  if (!k) { kok.innerHTML = '<div class="kart bos">Kontrol bulunamadı.</div>'; return; }
  const [baca, cihazlar, hesapSatir, maddeSonuc, szSatir, kStd, kNot, rapor, ekler, maddeler, stdler, sablonlar, per, firma] = await Promise.all([
    tek('v_baca_ozet', 'baca_id', k.baca_id),
    liste('yakici_cihaz', { filtre: q => q.eq('baca_id', k.baca_id).eq('aktif_mi', true), say: false }),
    tek('cekis_hesabi', 'kontrol_id', id),
    liste('kontrol_madde_sonucu', { filtre: q => q.eq('kontrol_id', id), limit: 100, say: false }),
    tek('sizdirmazlik_testi', 'kontrol_id', id),
    liste('kontrol_standart', { filtre: q => q.eq('kontrol_id', id), limit: 100, say: false }),
    liste('kontrol_notu', { filtre: q => q.eq('kontrol_id', id), sira: 'sira_no', artan: true, limit: 100, say: false }),
    tek('rapor', 'kontrol_id', id),
    liste('ek_dosya', { filtre: q => q.eq('kontrol_id', id), sira: 'yuklenme_zamani', artan: false, say: false }),
    maddeListesi(), standartListesi(), notSablonlari(), personeller(), firmalar(),
  ]);
  const musteri = await tek('musteri', 'musteri_id', k.musteri_id);
  const yukSatir = hesapSatir ? (await liste('cekis_yuk_degeri', { filtre: q => q.eq('hesap_id', hesapSatir.hesap_id), say: false })).satirlar : [];

  const tur = k.kontrol_turu;
  const cekisVar = tur === 'PROJE' || tur === 'PERIYODIK';      // FR-29, VG-61: proje ve periyodikte çekiş hesabı zorunlu
  const duzenlenir = k.durum === 'ACIK' && yetkili('kontrol', kullanici.rol);
  const toplamKw = cihazlar.satirlar.reduce((a, c) => a + (c.isil_guc_kcal_h / KW) * c.cihaz_sayisi, 0);

  // ---- model ----
  const m = {
    kontrol: { talep_kaynagi: k.talep_kaynagi, talep_eden_firma_id: k.talep_eden_firma_id, talep_tarihi: k.talep_tarihi, muayene_tarihi: k.muayene_tarihi,
      yapan_personel_id: k.yapan_personel_id, onaylayan_personel_id: k.onaylayan_personel_id, sonuc_aciklamasi: k.sonuc_aciklamasi },
    maddeler: Object.fromEntries(maddeSonuc.satirlar.map(x => [x.madde_id, { sonuc: x.sonuc, aciklama: x.aciklama }])),
    cekis: cekisVar ? { hesap_yazilimi: 'kesa-aladin', hesap_standardi: 'EN_13384_1', guzergah: 'BINA_DISINDA', hesap_tarihi: bugun(), rakim: baca?.rakim ?? null, ...(hesapSatir || {}) } : null,
    yuk: { TAM_YUK: {}, KISMI_YUK: {} },
    sz: szSatir ? { ...szSatir } : { kacak_birimi: 'M3_H' },
    standartlar: new Set(kStd.satirlar.map(x => x.standart_id)),
    notlar: kNot.satirlar.map(x => ({ not_id: x.not_id, serbest_metin: x.serbest_metin })),
  };
  yukSatir.forEach(y => { m.yuk[y.yuk_durumu] = { ...y }; });
  if (!m.standartlar.size && duzenlenir) {
    const anah = { PROJE: 'proje_varsayilan', MONTAJ: 'montaj_varsayilan', PERIYODIK: 'periyodik_varsayilan', SIZDIRMAZLIK: 'sizdirmazlik_varsayilan' }[tur];
    stdler.forEach(s => { if (s[anah]) m.standartlar.add(s.standart_id); });
    sablonlar.filter(n => n.varsayilan_mi).forEach(n => { if (!m.notlar.length) m.notlar.push({ not_id: n.not_id, serbest_metin: null }); });
  }
  let kirli = false, surum = k.surum, sekme = 'genel';
  const sekmeler = [['genel', 'Genel'], ...(tur === 'PROJE' ? [['cekis', 'Çekiş hesabı']] : []), ...(tur === 'MONTAJ' || tur === 'PERIYODIK' ? [['liste', 'Kontrol listesi']] : []),
    ...(tur === 'PERIYODIK' ? [['cekis', 'Çekiş hesabı']] : []),
    ...(tur === 'SIZDIRMAZLIK' ? [['sz', 'Sızdırmazlık testi']] : []), ['std', 'Standart ve notlar'], ['ek', 'Ek dosyalar'], ['ozet', 'Özet ve rapor']];

  const yol = {
    al(y) { return y.split('.').reduce((o, p) => o?.[p], m); },
    koy(y, v) { const p = y.split('.'); let o = m; while (p.length > 1) { const a = p.shift(); o = o[a] ??= {}; } o[p[0]] = v; },
  };
  const dis = (!duzenlenir) ? 'disabled' : '';
  const gir = (y, et, { tip = 'sayi', s = 1, step = 'any', min, max, zorunlu, ipucu } = {}) => {
    const v = yol.al(y) ?? '';
    return `<div class="alan s${s}"><label>${esc(et)}${zorunlu ? ' <span class="zorunlu">*</span>' : ''}</label>
      <input data-yol="${y}" type="${tip === 'sayi' ? 'number' : tip === 'tarih' ? 'date' : 'text'}" value="${esc(tip === 'tarih' && v ? String(v).slice(0, 10) : v)}" ${tip === 'sayi' ? `step="${step}" inputmode="decimal"` : ''} ${min != null ? `min="${min}"` : ''} ${max != null ? `max="${max}"` : ''} ${dis} ${ipucu ? `placeholder="${esc(ipucu)}"` : ''}></div>`;
  };
  const sec = (y, et, opts, { s = 2, bos = true } = {}) => {
    const v = yol.al(y) ?? '';
    return `<div class="alan s${s}"><label>${esc(et)}</label><select data-yol="${y}" ${dis}>${bos ? '<option value="">—</option>' : ''}${opts.map(([a, b]) => `<option value="${esc(a)}" ${String(a) === String(v) ? 'selected' : ''}>${esc(b)}</option>`).join('')}</select></div>`;
  };
  const alanSatiri = (on, alanlar) => alanlar.map(([a, et, tip, s]) => tip.startsWith('secim:') ? sec(on + '.' + a, et, secenekler(tip.split(':')[1]), { s, bos: false }) : gir(on + '.' + a, et, { tip: tip === 'sayi' ? 'sayi' : tip, s })).join('');

  // ---- türetilen sonuçlar ----
  const yukDurumu = d => {
    const y = m.yuk[d]; if (!y || y.nominal_guc_kw == null || y.nominal_guc_kw === '') return null;
    const ok = x => x !== '' && x != null && Number(x) >= 0, dolu = x => x !== '' && x != null;
    const tam = ['basinc_sarti', 'negatif_basinc', 'sicaklik_farki'].every(a => dolu(y[a]));
    return { tam, basinc: ok(y.basinc_sarti), negatif: ok(y.negatif_basinc), sicaklik: ok(y.sicaklik_farki), hepsi: tam && ok(y.basinc_sarti) && ok(y.negatif_basinc) && ok(y.sicaklik_farki) };
  };
  const cekisSonuc = () => { const d = ['TAM_YUK', 'KISMI_YUK'].map(yukDurumu).filter(Boolean); if (!d.length || d.some(x => !x.tam)) return null; return d.every(x => x.hepsi) ? 'UYGUN' : 'UYGUN_DEGIL'; };
  const maddeIstatistik = () => { const v = Object.values(m.maddeler); return { toplam: maddeler.length, yanit: maddeler.filter(x => m.maddeler[x.madde_id]?.sonuc).length, ud: v.filter(x => x.sonuc === 'UD').length }; };
  const szSonuc = () => { const a = m.sz.izin_verilen_kacak, b = m.sz.olculen_kacak; if (a == null || a === '' || b == null || b === '') return null; return Number(b) <= Number(a) ? 'UYGUN' : 'UYGUN_DEGIL'; };
  const cekisGirildi = () => ['TAM_YUK', 'KISMI_YUK'].some(d => yukDurumu(d));
  const genelSonuc = () => tur === 'PROJE' ? cekisSonuc() : tur === 'SIZDIRMAZLIK' ? szSonuc() : (() => {
    const s = maddeIstatistik(); if (s.yanit < s.toplam) return null;
    if (tur === 'PERIYODIK') { const c = cekisSonuc(); if (!c) return null; if (c === 'UYGUN_DEGIL') return c; }
    return s.ud > 0 ? 'UYGUN_DEGIL' : 'UYGUN'; })();
  const eksikler = () => {
    const e = [];
    if (!m.kontrol.muayene_tarihi) e.push('Muayene tarihi girilmemiş.');
    if (tur === 'PROJE') {
      const d = yukDurumu('TAM_YUK'); if (!d) e.push('Tam yük satırı (nominal güç ve üç denetim değeri) girilmeli.'); else if (!d.tam) e.push('Tam yükte basınç, negatif basınç ve sıcaklık farkı değerleri eksik.');
      const kd = yukDurumu('KISMI_YUK'); if (kd && !kd.tam) e.push('Kısmi yük satırında denetim değerleri eksik.'); if (!kd) e.push('Kısmi yük satırı girilmemiş (EN 13384 için önerilir).');
    } else if (tur === 'SIZDIRMAZLIK') {
      for (const [a, et] of SZ_ALANLARI) if (['cihaz_marka', 'cihaz_model', 'cihaz_seri_no', 'kalibrasyon_tarihi', 'test_basinci', 'baca_capi', 'test_uzunlugu', 'izin_verilen_kacak', 'olculen_kacak'].includes(a) && (m.sz[a] == null || m.sz[a] === '')) e.push(`Sızdırmazlık: ${et} girilmemiş.`);
    } else {
      const s = maddeIstatistik(); if (s.yanit < s.toplam) e.push(`Kontrol listesinde ${s.toplam - s.yanit} madde işaretlenmemiş.`);
      for (const [mid, v] of Object.entries(m.maddeler)) if (v.sonuc === 'UD' && !(v.aciklama || '').trim()) e.push(`Madde ${maddeler.find(x => x.madde_id == mid)?.sira_no}: "uygun değil" için açıklama gerekli.`);
      if (tur === 'PERIYODIK' && !cekisGirildi()) e.push('Periyodik kontrolde çekiş hesabı zorunlu: sahadan alınan değerlerle en az bir yük satırı (nominal güç ve üç denetim değeri) girilmeli.');
      else if (tur === 'PERIYODIK' && !cekisSonuc()) e.push('Çekiş hesabı: girilen yük satırlarında basınç, negatif basınç ve sıcaklık farkı değerleri eksik.');
    }
    if (genelSonuc() === 'UYGUN_DEGIL' && !(m.kontrol.sonuc_aciklamasi || '').trim()) e.push('"Uygun değil" sonuç için Genel sekmesinde sonuç açıklaması yazılmalı.');
    return e;
  };

  // ---- sekme içerikleri ----
  const sekmeHtml = {
    genel() {
      return `<div class="izgara g21"><section class="kart"><h2>Kontrol bilgileri</h2><div class="form-izgara">
        ${sec('kontrol.talep_kaynagi', 'Talep kaynağı', secenekler('talep_kaynagi'), { s: 2, bos: false })}
        ${sec('kontrol.talep_eden_firma_id', 'Talep eden firma', firma.filter(f => f.firma_turu !== 'MUAYENE').map(f => [f.firma_id, f.unvan]), { s: 2 })}
        ${gir('kontrol.talep_tarihi', 'Talep tarihi', { tip: 'tarih', s: 2, max: bugun() })}
        ${gir('kontrol.muayene_tarihi', 'Muayene tarihi', { tip: 'tarih', s: 2, max: bugun(), zorunlu: true })}
        ${sec('kontrol.yapan_personel_id', 'Kontrolü yapan', per.map(p => [p.personel_id, `${p.ad} ${p.soyad}`]), { s: 2, bos: false })}
        ${sec('kontrol.onaylayan_personel_id', 'Onaylayan (onayda atanır)', per.filter(p => p.onay_yetkisi).map(p => [p.personel_id, `${p.ad} ${p.soyad}`]), { s: 2 })}
        <div class="alan s6"><label>Sonuç açıklaması <span class="muted">(uygun değil sonuçta zorunlu)</span></label><textarea data-yol="kontrol.sonuc_aciklamasi" rows="3" ${dis}>${esc(m.kontrol.sonuc_aciklamasi || '')}</textarea></div></div></section>
        <section class="kart"><h2>Baca ve cihaz</h2><table class="tablo"><tbody>
          <tr><td class="muted">Adres</td><td><a href="#/bina/${baca?.bina_id}">${esc(baca?.adres_ham)}</a></td></tr><tr><td class="muted">Baca</td><td><a href="#/baca/${k.baca_id}">${esc(baca?.baca_tanimi || '#' + k.baca_id)}</a></td></tr>
          <tr><td class="muted">Tertibat</td><td>${etiket('yakma_tertibati', baca?.yakma_tertibati)}</td></tr><tr><td class="muted">Durum</td><td>${chip('baca_statusu', baca?.baca_statusu)}</td></tr>
          <tr><td class="muted">Müşteri</td><td>${esc(musteri?.ad_unvan)}</td></tr><tr><td class="muted">Toplam güç</td><td class="num">${toplamKw ? fmtSayi(toplamKw, 1) + ' kW' : '—'}</td></tr></tbody></table>
          <div class="muted kucuk" style="margin-top:8px">${cihazlar.satirlar.map(c => `${esc(c.marka)} ${esc(c.model)} (${fmtSayi(c.isil_guc_deger)} ${etiket('isil_guc_birim', c.isil_guc_birim)})`).join('<br>') || 'Cihaz kaydı yok'}</div></section></div>`;
    },
    cekis() {
      const not = tur === 'PERIYODIK' ? '<div class="bilgi-kutu" style="margin-bottom:14px">Periyodik kontrolde çekiş hesabı zorunludur: sahadan alınan verilerle yapılan çekiş simülasyonunun sonuçları girilir. "Uygun değil" hesap sonucu kontrol sonucunu da "uygun değil" yapar.</div>' : '';
      const satir = (a, et, z) => `<tr><td>${esc(et)}${z ? ' <span class="zorunlu" style="color:var(--ember)">*</span>' : ''}</td>${['TAM_YUK', 'KISMI_YUK'].map(d => `<td><input data-yol="yuk.${d}.${a}" type="number" step="any" value="${esc(m.yuk[d][a] ?? '')}" ${dis}></td>`).join('')}</tr>`;
      return `${not}<section class="kart"><div class="kart-baslik"><h2>Hesap bilgileri</h2><span class="bosluk"></span><span class="muted kucuk">kesa-aladin çıktısından</span></div><div class="form-izgara" style="grid-template-columns:repeat(6,1fr)">${alanSatiri('cekis', HESAP_ALANLARI)}</div></section>
      <section class="kart" style="margin-top:16px"><div class="kart-baslik"><h2>Yük durumları ve denetim değerleri</h2><span class="bosluk"></span>${duzenlenir && toplamKw ? `<button class="btn kucuk" id="guc-al">Cihaz gücünü al (${fmtSayi(toplamKw, 1)} kW)</button>` : ''}</div>
        <div class="tablo-kap"><table class="tablo yuk-tablo"><thead><tr><th>Değer</th><th>Tam yük</th><th>Kısmi yük</th></tr></thead><tbody>
          ${YUK_GIRDI.map(([a, et, z]) => satir(a, et, z)).join('')}
          <tr><td colspan="3" style="background:#fcfaf6;font-weight:600;font-size:.85rem">Denetim değerleri (hesap çıktısındaki sonuçlar; ≥ 0 olmalı)</td></tr>
          ${YUK_DENETIM.map(([a, et]) => satir(a, et, true)).join('')}
          <tr><td>Nominal güç (kcal/h)</td>${['TAM_YUK', 'KISMI_YUK'].map(d => `<td class="num muted" id="kcal-${d}"></td>`).join('')}</tr>
          <tr><td><b>Denetim sonucu</b></td>${['TAM_YUK', 'KISMI_YUK'].map(d => `<td id="yuk-sonuc-${d}"></td>`).join('')}</tr></tbody></table></div>
        <div id="cekis-genel" style="margin-top:14px"></div></section>`;
    },
    liste() {
      const gruplar = ['MONTAJ_UYGUNLUK', 'TEST_OLCUM'];
      return `<section class="kart"><div class="kart-baslik"><h2>Kontrol listesi</h2><span class="muted">U: uygun · U.D.: uygun değil · N.U.: uygulanamaz</span><span class="bosluk"></span><span id="liste-ozet"></span>
        ${duzenlenir ? '<button class="btn kucuk" id="hepsi-u">Boş olanları U yap</button>' : ''}</div>
        ${gruplar.map(g => `<h3 style="margin:16px 0 4px;color:var(--muted);font-size:.8rem;text-transform:uppercase;letter-spacing:.06em">${etiket('madde_grubu', g)}</h3>${maddeler.filter(x => x.madde_grubu === g).map(x => {
          const v = m.maddeler[x.madde_id] || {};
          return `<div class="madde" data-madde-satir="${x.madde_id}"><span class="no">${x.sira_no}</span><span>${esc(x.madde_metni)}</span>
            <span class="segment">${['U', 'UD', 'NU'].map(s => `<label class="${s.toLowerCase()}"><input type="radio" name="md-${x.madde_id}" data-madde="${x.madde_id}" value="${s}" ${v.sonuc === s ? 'checked' : ''} ${dis}><span>${etiket('madde_sonucu', s)}</span></label>`).join('')}</span>
            <div class="aciklama-satir" ${v.sonuc === 'UD' ? '' : 'hidden'}><input type="text" data-md-aciklama="${x.madde_id}" placeholder="Uygunsuzluğu açıklayın (zorunlu)" value="${esc(v.aciklama || '')}" ${dis}></div></div>`; }).join('')}`).join('')}</section>`;
    },
    sz() {
      return `<section class="kart"><h2>Sızdırmazlık testi</h2><div class="form-izgara">${alanSatiri('sz', SZ_ALANLARI)}</div><div id="sz-sonuc" style="margin-top:14px"></div>
        <p class="muted kucuk">Sonuç elle girilmez: ölçülen kaçak, izin verilen kaçaktan büyük değilse "sağladı" sayılır. Kalibrasyon belgesi muayene tarihinden en fazla 1 yıl eski olmalıdır.</p></section>`;
    },
    std() {
      return `<div class="izgara g2"><section class="kart"><h2>Dayanak standartlar</h2>${stdler.map(s => `<label class="onay-kutu" style="padding:6px 0"><input type="checkbox" data-std="${s.standart_id}" ${m.standartlar.has(s.standart_id) ? 'checked' : ''} ${dis}> <span><b>${esc(s.standart_kodu)}</b><br><span class="muted kucuk">${esc(s.standart_adi || '')}</span></span></label>`).join('')}</section>
        <section class="kart"><div class="kart-baslik"><h2>Rapor notları</h2></div><div id="not-liste"></div>
        ${duzenlenir ? `<div class="satir" style="margin-top:12px"><select id="not-sablon" style="flex:1;min-width:180px"><option value="">Şablondan ekle…</option>${sablonlar.map(n => `<option value="${n.not_id}">${esc(n.not_metni)}</option>`).join('')}</select><button class="btn kucuk" id="not-serbest">+ Serbest not</button></div>` : ''}</section></div>`;
    },
    ek() {
      return `<section class="kart"><div class="kart-baslik"><h2>Ek dosyalar</h2><span class="bosluk"></span>${duzenlenir || k.durum === 'TAMAMLANDI' ? `<select id="dosya-tur" aria-label="Dosya türü" style="width:auto">${secenekler('dosya_turu').map(([v, l]) => `<option value="${v}">${esc(l)}</option>`).join('')}</select><button class="btn kucuk" id="dosya-sec">Dosya yükle</button><input type="file" id="dosya" hidden multiple accept=".pdf,.jpg,.jpeg,.png,application/pdf,image/jpeg,image/png">` : ''}</div>
        <p class="muted kucuk" style="margin-top:0">Hesap dökümü, fotoğraf, proje çizimi veya imzalı rapor (PDF/JPG/PNG, en çok 20 MB).${durum.mod === 'demo' ? ' <b>Demo modunda dosya yüklenmez.</b>' : ''}</p>
        ${tabloHtml({ kolonlar: [{ baslik: 'Dosya', hucre: s => `<a href="#" data-dosya="${s.dosya_id}">${esc(s.dosya_adi)}</a>` }, { baslik: 'Tür', hucre: s => esc(etiket('dosya_turu', s.dosya_turu)) },
          { baslik: 'Boyut', sinif: 'sag num', hucre: s => fmtSayi(s.boyut_bayt / 1024, 0) + ' KB' }, { baslik: 'Yüklenme', hucre: s => fmtZaman(s.yuklenme_zamani) }], satirlar: ekler.satirlar, bos: 'Henüz dosya eklenmemiş.' })}</section>`;
    },
    ozet() {
      const e = eksikler(), s = genelSonuc();
      return `<div class="izgara g2"><section class="kart"><h2>Rapora hazırlık</h2><div id="ozet-sonuc"></div>
        ${e.length ? `<ul style="margin:12px 0 0;padding-left:18px;line-height:1.7">${e.map(x => `<li>${esc(x)}</li>`).join('')}</ul>` : '<div class="basari-kutu" style="margin-top:12px">Tüm zorunlu bilgiler tamam.</div>'}</section>
        <section class="kart"><h2>İşlemler</h2><div class="yigin">
          ${rapor ? `<div class="bilgi-kutu">Bu kontrol için <a href="#/rapor/${rapor.rapor_id}"><b>${esc(rapor.rapor_no)}</b></a> numaralı rapor ${esc(etiket('rapor_durumu', rapor.durum).toLowerCase())}.</div><a class="btn birincil" href="#/rapor/${rapor.rapor_id}">Raporu aç</a>`
            : duzenlenir ? `<button class="btn birincil" id="rapor-uret" ${e.length ? 'disabled' : ''}>Kaydet ve rapor taslağı oluştur</button><div class="muted kucuk">Rapor numarası bu adımda verilir. Taslağı <b>başka bir onay mühendisi</b> onaylar.</div>` : '<div class="muted">Bu kontrol düzenlenemez.</div>'}
          ${duzenlenir ? '<button class="btn tehlike" id="iptal">Kontrolü iptal et</button>' : ''}</div></section></div>`;
    },
  };

  // ---- ana çizim ----
  kok.innerHTML = `<div class="sayfa-baslik"><div><div class="muted kucuk"><a href="#/kontroller">Kontroller</a> ›</div>
      <h1>${esc(etiket('kontrol_turu', tur))} ${k.revizyon_mu ? '<span class="etiket mor" style="vertical-align:middle">Revizyon</span>' : ''}</h1><p>${esc(baca?.adres_ham)} · ${esc(musteri?.ad_unvan)} · ${fmtTarih(k.muayene_tarihi)}</p></div><span class="bosluk"></span>
      ${chip('kontrol_durumu', k.durum)} ${k.sonuc ? chip('kontrol_sonucu', k.sonuc) : ''}
      ${duzenlenir ? '<button class="btn birincil" id="kaydet">Kaydet</button>' : ''}</div>
    ${k.durum !== 'ACIK' ? `<div class="bilgi-kutu" style="margin-bottom:14px">Bu kontrol <b>${esc(etiket('kontrol_durumu', k.durum).toLowerCase())}</b>; değiştirilemez.${rapor ? ` <a href="#/rapor/${rapor.rapor_id}">Raporu aç</a>` : ''}</div>` : ''}
    ${k.durum === 'ACIK' && !duzenlenir ? '<div class="bilgi-kutu" style="margin-bottom:14px">Kontrol verisini yalnızca muayene ve onay mühendisleri düzenleyebilir; diğer roller okur.</div>' : ''}
    <div class="sekmeler" id="sekmeler">${sekmeler.map(([a, et]) => `<button class="sekme" data-sekme="${a}">${esc(et)}<span class="nokta" hidden></span></button>`).join('')}</div><div id="sekme-govde"></div>`;

  const govde = $('#sekme-govde', kok);
  function turet() {
    // canlı hesaplar
    if (cekisVar) {
      ['TAM_YUK', 'KISMI_YUK'].forEach(d => {
        const y = m.yuk[d], durumu = yukDurumu(d);
        const kc = $(`#kcal-${d}`, kok); if (kc) kc.textContent = y.nominal_guc_kw ? fmtSayi(y.nominal_guc_kw * KW, 0) : '';
        const so = $(`#yuk-sonuc-${d}`, kok); if (so) so.innerHTML = !durumu ? '<span class="faint">—</span>' : !durumu.tam ? '<span class="etiket">Eksik değer</span>'
          : `<span class="etiket ${durumu.basinc ? 'yesil' : 'turuncu'}">Basınç ${durumu.basinc ? '✓' : '✗'}</span> <span class="etiket ${durumu.negatif ? 'yesil' : 'turuncu'}">Negatif ${durumu.negatif ? '✓' : '✗'}</span> <span class="etiket ${durumu.sicaklik ? 'yesil' : 'turuncu'}">Sıcaklık ${durumu.sicaklik ? '✓' : '✗'}</span>`;
      });
      const g = $('#cekis-genel', kok); if (g) { const s = cekisSonuc(); g.innerHTML = sonucSerit(s, 'Çekiş hesabı sonucu'); }
    }
    if (tur === 'SIZDIRMAZLIK') { const g = $('#sz-sonuc', kok); if (g) g.innerHTML = sonucSerit(szSonuc(), 'Test sonucu', szSonuc() === 'UYGUN' ? 'Sağladı' : 'Sağlamadı'); }
    const lo = $('#liste-ozet', kok); if (lo) { const s = maddeIstatistik(); lo.innerHTML = `<span class="etiket ${s.yanit === s.toplam ? 'yesil' : ''}">${s.yanit}/${s.toplam} işaretlendi</span> ${s.ud ? `<span class="etiket turuncu">${s.ud} uygun değil</span>` : ''}`; }
    const os = $('#ozet-sonuc', kok); if (os) os.innerHTML = sonucSerit(genelSonuc(), 'Kontrol sonucu');
    // sekme noktaları (eksik uyarısı)
    const nokta = (a, var_) => { const b = $(`[data-sekme=${a}] .nokta`, kok); if (b) b.hidden = !var_; };
    nokta('cekis', (tur === 'PROJE' && !yukDurumu('TAM_YUK')?.tam) || (tur === 'PERIYODIK' && !cekisSonuc())); nokta('liste', maddeIstatistik().yanit < maddeIstatistik().toplam && (tur === 'MONTAJ' || tur === 'PERIYODIK'));
  }
  function sonucSerit(s, baslik, metin) {
    if (!s) return `<div class="sonuc-serit bos">${esc(baslik)}: <span>henüz hesaplanamadı</span></div>`;
    return `<div class="sonuc-serit ${s === 'UYGUN' ? 'uygun' : 'degil'}">${esc(baslik)}: <span>${esc(metin || etiket('kontrol_sonucu', s))}</span></div>`;
  }
  function notCiz() {
    const kap = $('#not-liste', kok); if (!kap) return;
    kap.innerHTML = m.notlar.length ? m.notlar.map((n, i) => `<div class="satir" style="align-items:flex-start;padding:6px 0;border-bottom:1px solid var(--line-2)"><span class="muted num">${i + 1}.</span>
      ${n.not_id ? `<span style="flex:1">${esc(sablonlar.find(x => x.not_id === n.not_id)?.not_metni || '')}</span>` : `<textarea data-not="${i}" rows="2" style="flex:1" ${dis}>${esc(n.serbest_metin || '')}</textarea>`}
      ${duzenlenir ? `<button class="btn kucuk duz" data-not-sil="${i}" aria-label="Sil">✕</button>` : ''}</div>`).join('') : '<div class="muted kucuk">Not eklenmemiş.</div>';
    $$('[data-not]', kap).forEach(t => t.oninput = () => { m.notlar[+t.dataset.not].serbest_metin = t.value; kirli = true; });
    $$('[data-not-sil]', kap).forEach(b => b.onclick = () => { m.notlar.splice(+b.dataset.notSil, 1); kirli = true; notCiz(); });
  }
  function baglaSekme() {
    $('#guc-al', kok)?.addEventListener('click', () => { const v = Math.round(toplamKw * 100) / 100; m.yuk.TAM_YUK.nominal_guc_kw = v; if (!m.yuk.KISMI_YUK.nominal_guc_kw) m.yuk.KISMI_YUK.nominal_guc_kw = Math.round(v * 0.3 * 100) / 100; kirli = true; sekmeAc('cekis'); });
    $('#hepsi-u', kok)?.addEventListener('click', () => { maddeler.forEach(x => { if (!m.maddeler[x.madde_id]?.sonuc) m.maddeler[x.madde_id] = { sonuc: 'U', aciklama: null }; }); kirli = true; sekmeAc('liste'); });
    $$('[data-madde]', kok).forEach(r => r.onchange = () => {
      const mid = r.dataset.madde; m.maddeler[mid] = { ...(m.maddeler[mid] || {}), sonuc: r.value }; if (r.value !== 'UD') m.maddeler[mid].aciklama = null; kirli = true;
      $(`[data-madde-satir="${mid}"] .aciklama-satir`, kok).hidden = r.value !== 'UD'; turet();
    });
    $$('[data-md-aciklama]', kok).forEach(i => i.oninput = () => { (m.maddeler[i.dataset.mdAciklama] ??= {}).aciklama = i.value; kirli = true; });
    $$('[data-std]', kok).forEach(c => c.onchange = () => { c.checked ? m.standartlar.add(+c.dataset.std) : m.standartlar.delete(+c.dataset.std); kirli = true; });
    $('#not-sablon', kok)?.addEventListener('change', e => { if (e.target.value) { m.notlar.push({ not_id: +e.target.value, serbest_metin: null }); e.target.value = ''; kirli = true; notCiz(); } });
    $('#not-serbest', kok)?.addEventListener('click', () => { m.notlar.push({ not_id: null, serbest_metin: '' }); kirli = true; notCiz(); });
    $('#rapor-uret', kok)?.addEventListener('click', raporUret);
    $('#iptal', kok)?.addEventListener('click', iptalEt);
    $('#dosya-sec', kok)?.addEventListener('click', () => $('#dosya').click());
    $('#dosya', kok)?.addEventListener('change', e => dosyaYukle([...e.target.files]));
    $$('[data-dosya]', kok).forEach(a => a.onclick = async e => { e.preventDefault(); const d = ekler.satirlar.find(x => x.dosya_id == a.dataset.dosya);
      const r = await sb().storage.from('ek-dosyalar').createSignedUrl(d.dosya_yolu, 120); if (r.error) toast(r.error.message, 'hata'); else window.open(r.data.signedUrl, '_blank'); });
    notCiz(); turet();
  }
  function sekmeAc(a) {
    sekme = a; $$('.sekme', kok).forEach(b => b.classList.toggle('aktif', b.dataset.sekme === a));
    govde.innerHTML = sekmeHtml[a](); baglaSekme();
  }
  $$('.sekme', kok).forEach(b => b.onclick = () => sekmeAc(b.dataset.sekme));

  // giriş olayları (tüm data-yol alanları)
  kok.addEventListener('input', e => {
    const y = e.target.dataset?.yol; if (!y) return;
    let v = e.target.value; if (e.target.type === 'number') v = v === '' ? null : Number(v); else if (v === '') v = null;
    yol.koy(y, v); kirli = true; turet();
  });
  const uyar = e => { if (kirli) { e.preventDefault(); e.returnValue = ''; } };
  window.addEventListener('beforeunload', uyar);
  window.addEventListener('hashchange', () => window.removeEventListener('beforeunload', uyar), { once: true });
  const esitlendi = e => { if (Number(e.detail?.kontrol_id) === id && e.detail.surum) surum = e.detail.surum; };
  window.addEventListener('taslak-esitlendi', esitlendi);
  window.addEventListener('hashchange', () => window.removeEventListener('taslak-esitlendi', esitlendi), { once: true });

  // ---- kaydetme ----
  function payloadOlustur() {
    const kontrol = { kontrol_id: id, ...m.kontrol, musteri_id: k.musteri_id, kontrol_turu: tur, istemci_kimligi: k.istemci_kimligi || undefined };
    const p = { kontrol, beklenen_surum: surum, standartlar: [...m.standartlar], notlar: m.notlar.filter(n => n.not_id || (n.serbest_metin || '').trim()).map(n => ({ not_id: n.not_id, serbest_metin: n.serbest_metin })) };
    if (tur === 'MONTAJ' || tur === 'PERIYODIK') p.madde_sonuclari = Object.entries(m.maddeler).filter(([, v]) => v.sonuc).map(([mid, v]) => ({ madde_id: +mid, sonuc: v.sonuc, aciklama: v.sonuc === 'UD' ? v.aciklama : null }));
    if (cekisVar) {
      const yukler = ['TAM_YUK', 'KISMI_YUK'].filter(d => yukDurumu(d)).map(d => ({ yuk_durumu: d, ...Object.fromEntries([...YUK_GIRDI, ...YUK_DENETIM].map(([a]) => [a, m.yuk[d][a] === '' ? null : m.yuk[d][a] ?? null])) }));
      const bos = yukler.some(y => ['basinc_sarti', 'negatif_basinc', 'sicaklik_farki'].some(a => y[a] == null));
      if (bos) throw new Error('Yük satırı girildiyse basınç şartı, negatif basınç ve sıcaklık farkı da girilmelidir.');
      p.cekis = yukler.length ? { ...Object.fromEntries(HESAP_ALANLARI.map(([a]) => [a, m.cekis[a] ?? null])), yukler } : null;
    }
    if (tur === 'SIZDIRMAZLIK') p.sizdirmazlik = (m.sz.olculen_kacak == null || m.sz.olculen_kacak === '') ? null : Object.fromEntries(SZ_ALANLARI.map(([a]) => [a, m.sz[a] ?? null]));
    return p;
  }
  async function kaydet({ sessiz = false } = {}) {
    let p; try { p = payloadOlustur(); } catch (e) { toast(e.message, 'uyari'); return false; }
    const dugme = $('#kaydet', kok); if (dugme) dugme.disabled = true;
    try {
      if (!navigator.onLine) throw Object.assign(new Error('Çevrimdışı'), { ag: true });
      const r = await rpc('sp_kontrol_kaydet', { p_payload: p });
      if (r.sonuc === 'CAKISMA') { await cakismaGoster(p, r); return false; }
      surum = r.surum; kirli = false; if (!sessiz) toast('Kaydedildi.', 'basari'); return true;
    } catch (e) {
      if (e.ag || ag_hatasi_mi(e)) {
        // her gönderimin kendi eşitleme kimliği; aynı kontrolün bekleyen taslağı varsa o, formun son hâliyle güncellenir
        const onceki = await offline.kontrolTaslagi(id);
        const es = onceki?.istemci_kimligi || uuid(); p.esitleme_kimligi = es;
        await offline.kaydet({ istemci_kimligi: es, payload: p, baslik: `${etiket('kontrol_turu', tur)} · ${baca?.adres_ham || ''}`, kontrol_id: id,
                               ...(onceki ? { olusturma: onceki.olusturma } : {}) });
        kirli = false;
        toast(onceki ? 'Bağlantı yok: bu kontrolün bekleyen taslağı son hâliyle güncellendi; bağlantı gelince gönderilecek.'
                     : 'Bağlantı yok: kontrol bu cihazda saklandı, bağlantı gelince otomatik gönderilecek.', 'uyari', 7000);
        window.__rozetleriYenile?.(); return false;
      }
      toast(e.message, 'hata'); return false;
    } finally { if (dugme) dugme.disabled = false; }
  }
  async function cakismaGoster(p, r) {
    const m_ = modal({ baslik: 'Kayıt başka yerde değişmiş', govde: `<p>Bu kontrol, siz düzenlerken başka bir cihazda veya kullanıcı tarafından değiştirildi (sunucu sürümü ${r.sunucu_surumu}, sizin sürümünüz ${surum}). Üzerine yazmayı engelledik.</p>
      <p class="muted kucuk">"Sunucudaki sürümü aç" seçeneği kendi değişikliklerinizi bırakır. "Değişikliklerimi sakla" yaptıklarınızı Çevrimdışı taslaklar sayfasına ayırır.</p>`,
      butonlar: [{ etiket: 'Değişikliklerimi sakla', tikla: async () => { const ist = uuid(); p.esitleme_kimligi = ist; await offline.kaydet({ istemci_kimligi: ist, payload: p, durum: 'CAKISMA', mesaj: 'Sürüm çakışması', baslik: `${etiket('kontrol_turu', tur)} · ${baca?.adres_ham}`, kontrol_id: id }); kirli = false; yenile(); } },
        { etiket: 'Sunucudaki sürümü aç', sinif: 'birincil', tikla: () => { kirli = false; yenile(); } }] });
  }
  async function raporUret() {
    if (!await kaydet({ sessiz: true })) return;
    try { const rid = await rpc('sp_rapor_olustur', { p_kontrol_id: id }); toast('Rapor taslağı oluşturuldu.', 'basari'); git('/rapor/' + rid); } catch (e) { toast(e.message, 'hata'); }
  }
  async function iptalEt() {
    const m_ = modal({ baslik: 'Kontrolü iptal et', govde: '<div class="alan"><label for="gerekce">İptal gerekçesi <span class="zorunlu">*</span></label><textarea id="gerekce" rows="3"></textarea></div><p class="muted kucuk">İptal edilen kontrol silinmez, kayıtta "iptal" olarak kalır.</p>',
      butonlar: [{ etiket: 'Vazgeç' }, { etiket: 'İptal et', sinif: 'tehlike', tikla: async () => { const g = $('#gerekce', m_.el).value.trim(); if (!g) { toast('Gerekçe yazın.', 'uyari'); return false; }
        await rpc('sp_kontrol_iptal', { p_kontrol_id: id, p_gerekce: g }); kirli = false; toast('Kontrol iptal edildi.', 'basari'); git('/kontroller'); } }] });
  }
  async function dosyaYukle(dosyalar) {
    if (durum.mod === 'demo') return toast('Demo modunda dosya yüklenmez; gerçek kurulumda Supabase Storage kullanılır.', 'uyari', 6000);
    for (const d of dosyalar) {
      if (d.size > 20 * 1024 * 1024) { toast(`${d.name}: 20 MB sınırını aşıyor.`, 'hata'); continue; }
      if (!/\.(pdf|jpe?g|png)$/i.test(d.name)) { toast(`${d.name}: yalnız PDF, JPG veya PNG yüklenebilir.`, 'hata'); continue; }
      try {
        const yolu = `${id}/${uuid()}-${d.name.replace(/[^\w.\-]+/g, '_')}`;
        const up = await sb().storage.from('ek-dosyalar').upload(yolu, d, { contentType: d.type }); if (up.error) throw new ApiHata(up.error);
        const ozet = [...new Uint8Array(await crypto.subtle.digest('SHA-256', await d.arrayBuffer()))].map(b => b.toString(16).padStart(2, '0')).join('');
        const tur_ = $('#dosya-tur', kok)?.value || 'DIGER';
        await ekle('ek_dosya', { kontrol_id: id, dosya_turu: tur_, dosya_adi: d.name, dosya_yolu: yolu, boyut_bayt: d.size, sha256_ozeti: ozet, yukleyen_id: kullanici.kullanici_id });
      } catch (e) { toast(`${d.name}: ${e.message}`, 'hata'); }
    }
    toast('Dosyalar yüklendi.', 'basari'); yenile();
  }
  $('#kaydet', kok)?.addEventListener('click', () => kaydet());
  sekmeAc('genel');
}
