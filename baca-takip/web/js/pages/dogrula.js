// Herkese açık rapor doğrulama (QR kodundan açılır). Kişisel veri göstermez.
import { esc, $, chip, fmtTarih, etiket } from '../lib/ui.js';
import { rpc } from '../data/api.js';

export async function render({ kok, kod }) {
  kok.innerHTML = `<div class="bekliyor-sayfa" style="align-items:start;padding-top:8vh"><div class="bekliyor-kutu yigin" style="width:min(520px,100%);text-align:left">
    <div class="satir"><img class="amblem " src="assets/adil-amblem.png" width="36" height="36" alt="Adil Muayene"><b>Baca Takip · Rapor doğrulama</b></div>
    <h1>Raporu doğrulayın</h1><p class="muted">Raporun üzerindeki doğrulama kodunu girin ya da QR kodu okutun.</p>
    <form id="f" class="satir" style="flex-wrap:nowrap"><input type="text" id="kod" placeholder="Doğrulama kodu" value="${esc(kod)}" autocomplete="off" style="text-transform:uppercase"><button class="btn birincil" type="submit">Sorgula</button></form>
    <div id="sonuc"></div></div></div>`;
  const sorgula = async () => {
    const k = $('#kod').value.trim(); if (!k) return;
    $('#sonuc').innerHTML = '<div class="iskelet"></div>';
    try {
      const r = await rpc('fn_rapor_dogrula', { p_kod: k });
      if (!r.bulundu) { $('#sonuc').innerHTML = '<div class="hata-kutu"><b>Bu kodla kayıtlı bir rapor bulunamadı.</b><br>Kodu kontrol edin; rapor sahte veya hatalı olabilir.</div>'; return; }
      const gecerli = r.guncel_mi;
      $('#sonuc').innerHTML = `<div class="${gecerli ? 'basari-kutu' : 'uyari-kutu'}"><b>${gecerli ? 'Rapor sistemde kayıtlı ve geçerli.' : r.daha_yeni_surum_var ? 'Rapor sistemde kayıtlı ancak yeni bir revizyonla değiştirilmiş.' : 'Rapor sistemde kayıtlı ancak geçerli değil.'}</b></div>
        <div class="kart"><table class="tablo"><tbody>
        <tr><td class="muted">Rapor no</td><td><b>${esc(r.rapor_no)}</b></td></tr>
        <tr><td class="muted">Rapor türü</td><td>${esc(etiket('rapor_tipi', r.rapor_tipi))}</td></tr>
        <tr><td class="muted">Rapor tarihi</td><td>${fmtTarih(r.rapor_tarihi)}</td></tr>
        <tr><td class="muted">Revizyon</td><td>${r.revizyon_no === 0 ? 'İlk düzenleme' : r.revizyon_no + '. revizyon'}</td></tr>
        <tr><td class="muted">Sonuç</td><td>${chip('kontrol_sonucu', r.sonuc)}</td></tr>
        <tr><td class="muted">Durum</td><td>${chip('rapor_durumu', r.durum)}</td></tr>
        <tr><td class="muted">Yer</td><td>${esc(r.ilce)} / ${esc(r.il)}</td></tr></tbody></table></div>
        <p class="faint kucuk">Güvenlik gereği müşteri adı ve açık adres bu sayfada gösterilmez.</p>`;
    } catch (e) { $('#sonuc').innerHTML = `<div class="hata-kutu">${esc(e.message)}</div>`; }
  };
  $('#f').onsubmit = e => { e.preventDefault(); history.replaceState(null, '', '#/dogrula/' + encodeURIComponent($('#kod').value.trim())); sorgula(); };
  if (kod) sorgula();
}
