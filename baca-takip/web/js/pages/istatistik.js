// İstatistikler (FR-55): dönem, personel, montajcı firma, talep kaynağı ve en sık uygunsuz maddeler.
import { esc, $, $$, fmtSayi, etiket, toast, bugun } from '../lib/ui.js';
import { rpc } from '../data/api.js';
import { dosyayaYazCoklu } from '../lib/xlsx-io.js';

export const BASLIK = 'İstatistikler';

// tek ölçü → tek renk; çubuk ucu 4 px yuvarlatılmış, değer metni mürekkep renginde
const cubuk = (deger, enBuyuk, aciklama, on = '') => `<div class="veri-cubuk" title="${esc(aciklama)}"><span style="width:${enBuyuk && deger > 0 ? Math.max(2, Math.round(100 * deger / enBuyuk)) : 0}%"></span><b>${on}${fmtSayi(deger, 1)}</b></div>`;
const oran = (a, b) => (b ? Math.round(1000 * a / b) / 10 : 0);

function tablo(kolonlar, satirlar, bos = 'Bu dönemde veri yok.') {
  if (!satirlar.length) return `<div class="tablo-kap"><div class="bos">${bos}</div></div>`;
  return `<div class="tablo-kap"><table class="tablo"><thead><tr>${kolonlar.map(k => `<th class="${k.sinif || ''}" style="${k.gen ? 'width:' + k.gen : ''}">${esc(k.b)}</th>`).join('')}</tr></thead>
    <tbody>${satirlar.map(s => `<tr>${kolonlar.map(k => `<td class="${k.sinif || ''}">${k.h(s)}</td>`).join('')}</tr>`).join('')}</tbody></table></div>`;
}

export async function render({ kok, sorgu }) {
  const yilBasi = `${new Date().getFullYear() - 1}-01-01`;
  const bas = sorgu.get('bas') || yilBasi, bit = sorgu.get('bit') || bugun();
  const s = await rpc('fn_istatistik', { p_baslangic: bas, p_bitis: bit });
  const t = s.toplam;
  const ayMax = Math.max(0, ...s.aylik.map(a => a.toplam));
  const perMax = Math.max(0, ...s.personel.map(p => p.kontrol));
  const talepMax = Math.max(0, ...s.talep_kaynagi.map(p => p.rapor));

  kok.innerHTML = `<div class="sayfa-baslik"><div><h1>İstatistikler</h1><p>Onaylanmış raporlar üzerinden (arşivden aktarılanlar dahil). Uygunsuzluk maddeleri yalnız sistemde doldurulan kontrol listelerinden sayılır.</p></div><span class="bosluk"></span>
      <label class="satir kucuk muted" style="gap:6px;flex-wrap:nowrap">Dönem <input type="date" id="bas" value="${bas}" style="width:150px"> – <input type="date" id="bit" value="${bit}" style="width:150px"></label>
      <button class="btn" id="excel">Excel</button></div>
    <div class="izgara g3" style="margin-bottom:16px">
      <div class="kart sayac"><b>${t.rapor}</b><span>Onaylı rapor</span></div>
      <div class="kart sayac"><b>${t.uygun_degil} <small style="font-size:1rem;color:var(--muted)">(%${oran(t.uygun_degil, t.rapor)})</small></b><span>Uygun değil sonuçlanan</span></div>
      <div class="kart sayac"><b>${t.arsiv}</b><span>Arşivden aktarılan</span></div></div>
    <section class="kart"><h2>Aylara göre raporlar</h2>${tablo([
      { b: 'Ay', h: a => `<span style="white-space:nowrap">${esc(a.ay)}</span>`, gen: '90px' },
      { b: 'Toplam', h: a => cubuk(a.toplam, ayMax, `${a.ay}: ${a.toplam} rapor`) },
      { b: 'Proje', sinif: 'sag num', h: a => a.proje }, { b: 'Montaj', sinif: 'sag num', h: a => a.montaj },
      { b: 'Periyodik', sinif: 'sag num', h: a => a.periyodik }, { b: 'Sızdırmazlık', sinif: 'sag num', h: a => a.sizdirmazlik },
      { b: 'Uygun değil', sinif: 'sag num', h: a => `${a.uygun_degil} <span class="muted">(%${oran(a.uygun_degil, a.toplam)})</span>` }], s.aylik)}</section>
    <div class="izgara g2" style="margin-top:16px">
      <section class="kart"><h2>Personel</h2>${tablo([
        { b: 'Personel', h: p => esc(p.ad) }, { b: 'Yaptığı kontrol', h: p => cubuk(p.kontrol, perMax, `${p.ad}: ${p.kontrol} kontrol`) },
        { b: 'Uygun değil', sinif: 'sag num', h: p => `${p.uygun_degil} <span class="muted">(%${oran(p.uygun_degil, p.kontrol)})</span>` },
        { b: 'Onayladığı', sinif: 'sag num', h: p => p.onay }], s.personel)}</section>
      <section class="kart"><h2>Montajcı firmaya göre uygunsuzluk</h2>${tablo([
        { b: 'Firma', h: f => esc(f.unvan) }, { b: 'Rapor', sinif: 'sag num', h: f => f.rapor },
        { b: 'Uygun değil oranı', h: f => cubuk(Number(f.oran), 100, `${f.unvan}: ${f.uygun_degil}/${f.rapor} uygun değil`, '%') }], s.montajci_firma, 'Montajcı firması kayıtlı baca yok.')}</section>
    </div>
    <div class="izgara g2" style="margin-top:16px">
      <section class="kart"><h2>En sık uygunsuz kontrol maddeleri</h2>${tablo([
        { b: 'Sıra', sinif: 'num', h: m => m.sira, gen: '50px' }, { b: 'Madde', h: m => `<span class="muted">${m.sira_no}.</span> ${esc(m.madde_metni)}` },
        { b: 'U.D.', sinif: 'sag num', h: m => m.uygun_degil }, { b: 'Oran', sinif: 'sag num', h: m => `%${fmtSayi(m.oran ?? 0, 1)}` }], s.sik_uygunsuzluk, 'Bu dönemde uygun değil işaretlenmiş madde yok.')}</section>
      <section class="kart"><h2>Talep kaynağına göre</h2>${tablo([
        { b: 'Kaynak', h: x => esc(etiket('talep_kaynagi', x.talep_kaynagi)) }, { b: 'Firma', h: x => esc(x.firma) },
        { b: 'Rapor', h: x => cubuk(x.rapor, talepMax, `${x.firma}: ${x.rapor} rapor`) }], s.talep_kaynagi)}</section>
    </div>`;
  const git = () => { location.hash = `#/istatistik?bas=${$('#bas').value}&bit=${$('#bit').value}`; };
  $('#bas').onchange = git; $('#bit').onchange = git;
  $('#excel').onclick = () => {
    dosyayaYazCoklu({
      'Aylık': s.aylik.map(a => ({ 'Ay': a.ay, 'Toplam': a.toplam, 'Proje': a.proje, 'Montaj': a.montaj, 'Periyodik': a.periyodik, 'Sızdırmazlık': a.sizdirmazlik, 'Uygun değil': a.uygun_degil })),
      'Personel': s.personel.map(p => ({ 'Personel': p.ad, 'Kontrol': p.kontrol, 'Uygun değil': p.uygun_degil, 'Onay': p.onay })),
      'Montajcı firma': s.montajci_firma.map(f => ({ 'Firma': f.unvan, 'Rapor': f.rapor, 'Uygun değil': f.uygun_degil, 'Oran %': Number(f.oran) })),
      'Sık uygunsuzluk': s.sik_uygunsuzluk.map(m => ({ 'Sıra': m.sira, 'Madde no': m.sira_no, 'Madde': m.madde_metni, 'Uygun değil': m.uygun_degil, 'Oran %': Number(m.oran) })),
      'Talep kaynağı': s.talep_kaynagi.map(x => ({ 'Kaynak': etiket('talep_kaynagi', x.talep_kaynagi), 'Firma': x.firma, 'Rapor': x.rapor })),
    }, `istatistik-${bas}-${bit}`);
    toast('İstatistikler Excel olarak indirildi.', 'basari');
  };
}
