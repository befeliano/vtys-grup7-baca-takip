// Rapor önizleme / onay / revizyon / yazdırma (A4). Onaylı rapor, onay anındaki değişmez kopyadan çizilir.
import { esc, $, $$, chip, fmtTarih, fmtZaman, fmtSayi, etiket, toast, onayla, modal, yetkili } from '../lib/ui.js';
import { rpc, tek, liste, ac, sb, ApiHata } from '../data/api.js';
import { raporIndir } from '../lib/xlsx-io.js';

export const BASLIK = 'Rapor';

const BASLIKLAR = { RPR001: 'Baca Proje Kontrol Raporu', RPR002: 'Baca Montaj Kontrol Raporu', RPR003: 'Baca Periyodik Kontrol Raporu', RPR004: 'Baca Sızdırmazlık Test Raporu' };
const YUK_SATIRLARI = [['nominal_guc_kw', 'Nominal ısıl güç (kW)'], ['nominal_guc_kcal_h', 'Nominal ısıl güç (kcal/h)'], ['co2_orani', 'CO₂ oranı (%)'], ['atik_gaz_debisi', 'Atık gaz debisi (g/s)'],
  ['atik_gaz_sicakligi', 'Atık gaz sıcaklığı (°C)'], ['azami_sevk_basinci', 'Azami sevk basıncı (Pa)'], ['gercek_sevk_basinci', 'Gerçek sevk basıncı (Pa)'], ['atik_gaz_hizi', 'Atık gaz hızı (m/s)'],
  ['basinc_sarti', 'Basınç şartı PZ − PZe (Pa)'], ['negatif_basinc', 'Negatif basınç PZ − PLU (Pa)'], ['sicaklik_farki', 'Sıcaklık farkı tiob − tg (°C)']];

const v = x => (x == null || x === '' ? '—' : esc(x));
const satir = (a, b) => `<tr><th>${esc(a)}</th><td>${b}</td></tr>`;

// Arşivden aktarılan rapor: kontrol ayrıntısı yoktur; aktarılan satır ve eski numara gösterilir
function arsivHtml(r, g, k) {
  const h = g?.ham_veri || {};
  const ALAN = [['il', 'İl'], ['ilce', 'İlçe'], ['mahalle', 'Mahalle'], ['cadde_sokak', 'Cadde/Sokak'], ['dis_kapi_no', 'Dış kapı no'], ['ic_kapi_no', 'İç kapı no'],
    ['bina_adi', 'Bina adı'], ['musteri_adi', 'Müşteri'], ['telefon', 'Telefon'], ['tesisat_no', 'Tesisat no'], ['rapor_tipi', 'Rapor türü'], ['rapor_tarihi', 'Rapor tarihi'], ['sonuc', 'Sonuç']];
  return `<div class="rapor"><div class="rapor-ust"><img class="rapor-logo" src="assets/adil-logo.png" alt="Adil Muayene"><div class="kurum"><b>Adil Muayene Kontrol ve Eğitim Hizmetleri</b>Arşiv kaydı</div>
    <div style="text-align:right;font-size:9pt"><div><b>Rapor no:</b> ${esc(r.rapor_no)}</div><div><b>Tarih:</b> ${fmtTarih(r.rapor_tarihi)}</div></div></div>
    <h1>${esc(BASLIKLAR[r.rapor_tipi])}</h1><div style="text-align:center;margin-bottom:3mm">Geçmişte düzenlenmiş raporun sisteme aktarılan özetidir.</div>
    <h2>Aktarılan bilgiler</h2><table>${ALAN.filter(([a]) => h[a] != null && h[a] !== '').map(([a, et]) => satir(et, v(h[a]))).join('')}
      ${satir('Eski rapor numarası', v(g?.eski_rapor_no))}${satir('Sonuç (sistemde)', esc(etiket('kontrol_sonucu', k.sonuc)))}</table>
    <div class="alt-bilgi">Doğrulama kodu: <b>${esc(r.dogrulama_kodu)}</b> · İmzalı asıl rapor firmanın arşivindedir.</div></div>`;
}

function raporHtml(r, g, taslak) {
  const kn = g.kontrol, ba = g.baca, bi = g.bina, tur = kn.kontrol_turu;
  const qrUrl = ((window.APP_CONFIG?.dogrulamaTabanUrl) || (location.origin + location.pathname)) + '#/dogrula/' + r.dogrulama_kodu;
  let qr = '';
  try { const q = window.qrcode(0, 'M'); q.addData(qrUrl); q.make(); qr = q.createSvgTag({ cellSize: 3, margin: 0, scalable: true }); } catch { /* qr yok */ }
  const sonuc = kn.sonuc;
  let ozel = '';
  if (tur === 'PROJE' && g.cekis) {
    const c = g.cekis, yuk = Object.fromEntries((c.yukler || []).map(y => [y.yuk_durumu, y]));
    ozel = `<h2>Çekiş hesabı (${esc(etiket('hesap_standardi', c.hesap_standardi))})</h2>
      <table>${satir('Hesap yazılımı', `${v(c.hesap_yazilimi)} ${c.yazilim_surumu ? 'v' + esc(c.yazilim_surumu) : ''} · ${fmtTarih(c.hesap_tarihi)}`)}${satir('Güzergâh / hava temini', `${esc(etiket('guzergah', c.guzergah))} · ${v(c.hava_temini)}`)}
        ${satir('Rakım / SE / SH', `${v(c.rakim)} m · ${v(c.guvenlik_se)} · ${v(c.duzeltme_sh)}`)}${satir('Sıcaklıklar (baca ağzı / dış / ısıtılmayan)', `${v(c.t_baca_agzi)} / ${v(c.t_disarida)} / ${v(c.t_isitilmayan)} °C`)}</table>
      <table class="siki" style="margin-top:2mm"><thead><tr><th>Değer</th><th>Tam yük</th><th>Kısmi yük</th></tr></thead><tbody>
        ${YUK_SATIRLARI.map(([a, et]) => `<tr><td>${esc(et)}</td><td>${yuk.TAM_YUK ? v(yuk.TAM_YUK[a] != null ? fmtSayi(yuk.TAM_YUK[a], 2) : null) : '—'}</td><td>${yuk.KISMI_YUK ? v(yuk.KISMI_YUK[a] != null ? fmtSayi(yuk.KISMI_YUK[a], 2) : null) : '—'}</td></tr>`).join('')}
        <tr><td><b>Denetim (basınç / negatif / sıcaklık)</b></td>${['TAM_YUK', 'KISMI_YUK'].map(d => `<td>${yuk[d] ? [yuk[d].basinc_uygun, yuk[d].negatif_basinc_uygun, yuk[d].sicaklik_uygun].map(x => x ? '✓' : '✗').join(' ') : '—'}</td>`).join('')}</tr></tbody></table>
      <p style="margin:1.5mm 0 0"><b>Hesap sonucu:</b> ${esc(etiket('kontrol_sonucu', c.genel_sonuc))}</p>`;
  } else if (tur === 'MONTAJ' || tur === 'PERIYODIK') {
    ozel = `<h2>Kontrol listesi</h2><table class="siki"><thead><tr><th style="width:8mm">No</th><th>Kontrol maddesi</th><th style="width:14mm">Sonuç</th></tr></thead><tbody>
      ${(g.maddeler || []).map(x => `<tr><td>${x.sira_no}</td><td>${esc(x.madde_metni)}${x.aciklama ? `<br><i>Açıklama: ${esc(x.aciklama)}</i>` : ''}</td><td><b>${esc(etiket('madde_sonucu', x.sonuc))}</b></td></tr>`).join('')}</tbody></table>
      <div style="font-size:8.5pt;margin-top:1mm">U: Uygun · U.D.: Uygun değil · N.U.: Uygulanamaz</div>`;
  } else if (tur === 'SIZDIRMAZLIK' && g.sizdirmazlik) {
    const s = g.sizdirmazlik;
    ozel = `<h2>Sızdırmazlık testi</h2><table>${satir('Ölçüm cihazı', `${v(s.cihaz_marka)} ${v(s.cihaz_model)} · Seri no ${v(s.cihaz_seri_no)}`)}${satir('Kalibrasyon tarihi', fmtTarih(s.kalibrasyon_tarihi))}${satir('Test yöntemi', v(s.test_yontemi))}
      ${satir('Test basıncı', `${v(s.test_basinci)} Pa`)}${satir('Baca çapı / test uzunluğu', `${v(s.baca_capi)} mm / ${v(s.test_uzunlugu)} m`)}${satir('İzin verilen kaçak', `${v(s.izin_verilen_kacak)} ${esc(etiket('kacak_birimi', s.kacak_birimi))}`)}
      ${satir('Ölçülen kaçak', `<b>${v(s.olculen_kacak)}</b> ${esc(etiket('kacak_birimi', s.kacak_birimi))}`)}${satir('Test sonucu', `<b>${s.sonuc === 'SAGLADI' ? 'Sızdırmazlık şartını sağladı' : 'Sızdırmazlık şartını sağlamadı'}</b>`)}</table>`;
  }
  const hatlar = (g.hatlar || []).map(h => `<tr><td>${esc(etiket('hat_tipi', h.hat_tipi))}</td><td>${h.cap} mm</td><td>${fmtSayi(h.etkili_yukseklik)} m</td><td>${fmtSayi(h.toplam_uzunluk)} m</td><td>${v(h.malzeme)}</td>
    <td>${(h.direnc_unsurlari || []).map(d => `${esc(etiket('direnc_tipi', d.unsur_tipi))} ×${d.adet}`).join(', ') || '—'}</td></tr>`).join('');
  return `<div class="rapor">
    <div class="rapor-ust"><img class="rapor-logo" src="assets/adil-logo.png" alt="Adil Muayene"><div class="kurum"><b>Adil Muayene Kontrol ve Eğitim Hizmetleri</b>Baca Kontrol Birimi</div><div style="text-align:right;font-size:9pt"><div><b>Rapor no:</b> ${esc(r.rapor_no)}${r.revizyon_no ? ` · Rev.${r.revizyon_no}` : ''}</div><div><b>Tarih:</b> ${fmtTarih(r.rapor_tarihi)}</div></div><div class="qr">${qr}</div></div>
    <h1>${esc(BASLIKLAR[r.rapor_tipi])}</h1>
    ${taslak ? '<div style="text-align:center;color:#b3372b;font-weight:700;letter-spacing:.1em;margin-bottom:2mm">TASLAK — ONAYLANMAMIŞTIR</div>' : ''}
    <h2>Kontrol bilgileri</h2><table>${satir('Kontrol türü', esc(etiket('kontrol_turu', tur)))}${satir('Muayene tarihi', fmtTarih(kn.muayene_tarihi))}
      ${satir('Talep', `${esc(etiket('talep_kaynagi', kn.talep_kaynagi))}${g.talep_eden_firma ? ' — ' + esc(g.talep_eden_firma) : ''}${kn.talep_tarihi ? ' · ' + fmtTarih(kn.talep_tarihi) : ''}`)}</table>
    <h2>Müşteri ve bina</h2><table>${satir('Müşteri', `${v(g.musteri?.ad_unvan)} ${g.musteri?.telefon ? '· ' + esc(g.musteri.telefon) : ''}`)}${satir('Adres', `${esc(bi.adres_ham)}, ${esc(bi.ilce_adi)}/${esc(bi.il_adi)}`)}${bi.bina_adi ? satir('Bina / site', esc(bi.bina_adi)) : ''}${satir('Rakım', bi.rakim != null ? esc(bi.rakim) + ' m' : '—')}</table>
    <h2>Baca bilgileri</h2><table>${satir('Baca', `${v(ba.baca_tanimi)} · Tesisat no ${v(ba.tesisat_no)} · Abone no ${v(ba.abone_no)}`)}${satir('Yakma tertibatı / konum', `${esc(etiket('yakma_tertibati', ba.yakma_tertibati))} · ${esc(etiket('baca_konumu', ba.baca_konumu))} · ${esc(etiket('baca_statusu', ba.baca_statusu))}`)}
      ${satir('İmalatçı / montajcı', `${v(ba.imalatci)} / ${v(ba.montajci)}`)}${satir('MYK-3 / MYK-4', `${v(ba.myk3)} / ${v(ba.myk4)}`)}${satir('Montaj tarihi', ba.montaj_tarihi ? fmtTarih(ba.montaj_tarihi) : '—')}</table>
    ${(g.cihazlar || []).length ? `<h2>Yakıcı cihazlar</h2><table class="siki"><thead><tr><th>Marka / model</th><th>Yakıt</th><th>Isıl güç</th><th>kcal/h</th><th>Adet</th><th>Atık gaz °C</th></tr></thead><tbody>${g.cihazlar.map(c => `<tr><td>${esc(c.marka)} ${esc(c.model)}</td><td>${esc(etiket('yakit_turu', c.yakit_turu))}</td><td>${fmtSayi(c.isil_guc_deger)} ${esc(etiket('isil_guc_birim', c.isil_guc_birim))}</td><td>${fmtSayi(c.isil_guc_kcal_h, 0)}</td><td>${c.cihaz_sayisi}</td><td>${v(c.atik_gaz_sicakligi)}</td></tr>`).join('')}</tbody></table>` : ''}
    ${hatlar ? `<h2>Baca hatları</h2><table class="siki"><thead><tr><th>Tip</th><th>Çap</th><th>Etkili yük.</th><th>Toplam uz.</th><th>Malzeme</th><th>Direnç unsurları</th></tr></thead><tbody>${hatlar}</tbody></table>` : ''}
    ${ozel}
    ${(g.standartlar || []).length ? `<h2>Dayanak standartlar</h2><div>${g.standartlar.map(esc).join(' · ')}</div>` : ''}
    ${(g.notlar || []).length ? `<h2>Notlar</h2><ol style="margin:0;padding-left:5mm">${g.notlar.map(n => `<li>${esc(n)}</li>`).join('')}</ol>` : ''}
    <div class="sonuc">SONUÇ: ${sonuc ? (sonuc === 'UYGUN' ? 'UYGUNDUR' : 'UYGUN DEĞİLDİR') : 'BELİRLENMEDİ'}</div>
    ${kn.sonuc_aciklamasi ? `<div><b>Açıklama:</b> ${esc(kn.sonuc_aciklamasi).replace(/\n/g, '<br>')}</div>` : ''}
    <div class="imzalar"><div><b>Kontrolü yapan</b><br>${v(g.yapan?.ad_soyad)}<br>${v(g.yapan?.unvan)}${g.yapan?.myk_belge_no ? '<br>MYK: ' + esc(g.yapan.myk_belge_no) : ''}</div>
      <div><b>Onaylayan</b><br>${g.onaylayan ? `${v(g.onaylayan.ad_soyad)}<br>${v(g.onaylayan.unvan)}` : '<span style="color:#888">onay bekleniyor</span>'}</div></div>
    <div class="alt-bilgi">Doğrulama kodu: <b>${esc(r.dogrulama_kodu)}</b> · ${esc(qrUrl)}<br>${r.durum === 'ONAYLANDI' || r.durum === 'GECERSIZ' ? `Elektronik olarak ${fmtZaman(r.onay_zamani)} tarihinde onaylanmıştır.` : 'Bu belge taslaktır.'}${r.durum === 'GECERSIZ' ? ' <b>Bu sürüm yeni bir revizyonla geçersiz kılınmıştır.</b>' : ''}</div></div>`;
}

export async function render({ kok, prm, kullanici, durum, git, yenile }) {
  const id = Number(prm.id);
  const r = await tek('rapor', 'rapor_id', id);
  if (!r) { kok.innerHTML = '<div class="kart bos">Rapor bulunamadı.</div>'; return; }
  const taslak = r.durum === 'TASLAK';
  const g = taslak ? await rpc('fn_rapor_onizleme', { p_kontrol_id: r.kontrol_id }) : r.veri_goruntusu;
  const [zincir, kontrol] = await Promise.all([
    liste('rapor', { filtre: q => q.eq('rapor_no', r.rapor_no), sira: 'revizyon_no', artan: true, say: false }),
    tek('kontrol', 'kontrol_id', r.kontrol_id),
  ]);
  const imzali = r.imzali_pdf_dosya_id ? await tek('ek_dosya', 'dosya_id', r.imzali_pdf_dosya_id) : null;   // FR-44
  const personelId = kullanici.personel_id;
  const onaylayabilir = taslak && yetkili('onay', kullanici.rol) && kullanici.onay_yetkisi && personelId !== kontrol.yapan_personel_id;
  const onayEngel = taslak && yetkili('onay', kullanici.rol) && personelId === kontrol.yapan_personel_id;
  const revizyonAc = r.durum === 'ONAYLANDI' && r.kaynak !== 'ARSIV' && yetkili('kontrol', kullanici.rol);

  kok.innerHTML = `<div class="sayfa-baslik"><div><div class="muted kucuk"><a href="#/arsiv">Raporlar</a> ›</div><h1>${esc(r.rapor_no)}${r.revizyon_no ? ` <span class="etiket mor" style="vertical-align:middle">Rev.${r.revizyon_no}</span>` : ''}</h1>
      <p>${esc(etiket('rapor_tipi', r.rapor_tipi))} · ${fmtTarih(r.rapor_tarihi)} · ${chip('rapor_durumu', r.durum)} ${chip('kontrol_sonucu', kontrol.sonuc)} ${r.kaynak === 'ARSIV' ? chip('rapor_kaynagi', 'ARSIV') : ''}</p></div><span class="bosluk"></span>
    ${taslak ? `<a class="btn" href="#/kontrol/${r.kontrol_id}">Kontrole dön</a>` : `<a class="btn" href="#/kontrol/${r.kontrol_id}">Kontrol kaydı</a>`}
    ${onaylayabilir ? '<button class="btn birincil" id="onayla">Raporu onayla</button>' : ''}
    ${revizyonAc ? '<button class="btn" id="revizyon">Revizyon aç</button>' : ''}
    ${imzali ? `<button class="btn" id="imzali" title="${esc(imzali.dosya_adi)}">İmzalı PDF</button>` : ''}
    <button class="btn" data-indir="json" title="Rapor verisini JSON olarak indir">JSON</button><button class="btn" data-indir="xml" title="Rapor verisini XML olarak indir">XML</button>
    ${r.durum !== 'TASLAK' ? '<button class="btn birincil" id="yazdir">Yazdır / PDF</button>' : '<button class="btn" id="yazdir">Yazdır</button>'}</div>
  ${onayEngel ? '<div class="uyari-kutu no-print" style="margin-bottom:14px">Bu raporu siz hazırladığınız için onaylayamazsınız; ikinci bir onay mühendisi onaylamalıdır.</div>' : ''}
  ${taslak && !onaylayabilir && !onayEngel ? '<div class="bilgi-kutu no-print" style="margin-bottom:14px">Taslak rapor onay bekliyor. Yalnızca onay mühendisi (hazırlayan kişi dışında) onaylayabilir.</div>' : ''}
  ${r.durum === 'GECERSIZ' ? `<div class="uyari-kutu no-print" style="margin-bottom:14px">Bu sürüm geçersiz kılınmıştır. ${zincir.satirlar.filter(x => x.revizyon_no > r.revizyon_no && x.durum !== 'GECERSIZ').map(x => `<a href="#/rapor/${x.rapor_id}">Güncel sürüm (Rev.${x.revizyon_no})</a>`).join('') || 'Kontrol iptal edilmiş olabilir.'}</div>` : ''}
  ${zincir.satirlar.length > 1 ? `<div class="satir no-print kucuk" style="margin-bottom:12px"><span class="muted">Revizyon zinciri:</span>${zincir.satirlar.map(x => `<a class="etiket ${x.rapor_id === id ? 'teal' : ''}" href="#/rapor/${x.rapor_id}">Rev.${x.revizyon_no} ${etiket('rapor_durumu', x.durum)}</a>`).join('')}</div>` : ''}
  <div class="rapor-kap">${r.kaynak === 'ARSIV' ? arsivHtml(r, g, kontrol) : raporHtml(r, g, taslak)}</div>`;

  $('#imzali')?.addEventListener('click', async () => {
    const u = await sb().storage.from('ek-dosyalar').createSignedUrl(imzali.dosya_yolu, 120);
    if (u.error) toast(u.error.message, 'hata'); else window.open(u.data.signedUrl, '_blank');
  });
  $('#yazdir').onclick = () => window.print();
  $$('[data-indir]', kok).forEach(b => b.onclick = () => raporIndir(r, g, b.dataset.indir));
  $('#onayla')?.addEventListener('click', async () => {
    if (!await onayla(`${r.rapor_no} onaylanacak. Onaydan sonra rapor değiştirilemez; düzeltme ancak revizyonla yapılır.`, { evet: 'Onayla', baslik: 'Raporu onayla' })) return;
    try { const s = await rpc('sp_raporu_onayla', { p_rapor_id: id }); toast(`Rapor onaylandı (${etiket('kontrol_sonucu', s.sonuc)}).`, 'basari'); window.__rozetleriYenile?.(); yenile(); } catch (e) { toast(e.message, 'hata'); }
  });
  $('#revizyon')?.addEventListener('click', () => {
    const m = modal({ baslik: 'Revizyon aç', govde: `<p class="muted" style="margin-top:0">Aynı rapor numarasının sonraki revizyonu açılır; mevcut kayıtlar kopyalanır. Yeni revizyon onaylanınca bu sürüm geçersiz olur.</p><div class="alan"><label for="gerekce">Revizyon gerekçesi <span class="zorunlu">*</span></label><textarea id="gerekce" rows="3"></textarea></div>`,
      butonlar: [{ etiket: 'Vazgeç' }, { etiket: 'Revizyon aç', sinif: 'birincil', tikla: async () => { const gr = $('#gerekce', m.el).value.trim(); if (!gr) { toast('Gerekçe yazın.', 'uyari'); return false; }
        const yid = await rpc('sp_revizyon_ac', { p_rapor_id: id, p_gerekce: gr }); toast('Revizyon taslağı açıldı. Kontrolü düzenleyip raporu yeniden onaya sunun.', 'basari', 6500);
        const yr = await tek('rapor', 'rapor_id', yid); git('/kontrol/' + yr.kontrol_id); } }] });
  });
}
