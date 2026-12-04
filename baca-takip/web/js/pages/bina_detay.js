// Bina ayrıntısı: adres bilgisi, bacalar, geçmiş raporlar; düzenle / pasife al / birleştir.
import { esc, $, $$, chip, fmtTarih, fmtSayi, tabloHtml, onayla, toast, modal, IKON, etiket, yetkili } from '../lib/ui.js';
import { rpc, tek, liste, guncelle, ekle } from '../data/api.js';
import { binaFormAc } from '../lib/ortak.js';
import { bacaFormAc } from './baca_detay.js';

export const BASLIK = 'Bina';

export async function render({ kok, prm, kullanici, yenile, git }) {
  const id = Number(prm.id);
  const [b, bacalar, gecmis] = await Promise.all([
    tek('v_bina_ozet', 'bina_id', id),
    liste('v_baca_ozet', { filtre: q => q.eq('bina_id', id), sira: 'baca_id', artan: true, limit: 100, say: false }),
    rpc('fn_bina_gecmisi', { p_bina_id: id }),
  ]);
  if (!b) { kok.innerHTML = '<div class="kart bos">Bina bulunamadı.</div>'; return; }
  const yazar = yetkili('kayit', kullanici.rol), yonetici = kullanici.rol === 'YONETICI';
  kok.innerHTML = `
  <div class="sayfa-baslik"><div><div class="muted kucuk"><a href="#/binalar">Müşteri ve bina</a> ›</div><h1>${esc(b.adres_ham)}</h1>
    <p>${esc(b.ilce_adi)} / ${esc(b.il_adi)}${b.bina_adi ? ' · ' + esc(b.bina_adi) : ''} ${b.aktif_mi ? '' : chip('kullanici_durum', 'PASIF')}</p></div><span class="bosluk"></span>
    ${yazar ? `<button class="btn" id="duzenle">Düzenle</button><button class="btn birincil" id="baca-ekle">${IKON.arti.replace('<svg', '<svg width="16" height="16"')} Baca ekle</button>` : ''}
    ${yonetici ? `<button class="btn" id="birlestir">Başka binayla birleştir</button><button class="btn tehlike" id="pasif">${b.aktif_mi ? 'Pasife al' : 'Aktifleştir'}</button>` : ''}</div>
  <div class="izgara g3" style="margin-bottom:16px">
    <div class="kart sayac"><b>${b.baca_sayisi}</b><span>Baca</span></div>
    <div class="kart sayac"><b>${gecmis.length}</b><span>Rapor kaydı</span></div>
    <div class="kart sayac"><b style="font-size:1.4rem">${b.rakim != null ? fmtSayi(b.rakim, 0) + ' m' : '—'}</b><span>Rakım</span></div></div>
  <div class="izgara g32">
    <section class="kart"><h2>Bacalar</h2>${tabloHtml({ kolonlar: [
      { baslik: 'Baca', hucre: s => `<a href="#/baca/${s.baca_id}"><b>${esc(s.baca_tanimi || 'Baca #' + s.baca_id)}</b></a><div class="muted kucuk">Tesisat: ${esc(s.tesisat_no || '—')}</div>` },
      { baslik: 'Tertibat', hucre: s => `${etiket('yakma_tertibati', s.yakma_tertibati)} · ${etiket('baca_konumu', s.baca_konumu)}` },
      { baslik: 'Güç', sinif: 'sag num', hucre: s => s.toplam_kcal_h ? fmtSayi(s.toplam_kcal_h, 0) + ' kcal/h' : '—' },
      { baslik: 'Durum', hucre: s => chip('baca_statusu', s.baca_statusu) },
    ], satirlar: bacalar.satirlar, git: s => '#/baca/' + s.baca_id, bos: 'Bu binada kayıtlı baca yok.' })}</section>
    <section class="kart"><h2>Rapor geçmişi</h2>${gecmis.length ? `<div class="zaman-cizgisi">${gecmis.map(r => `
      <div class="zaman ${r.sonuc === 'UYGUN_DEGIL' ? 'kotu' : r.durum !== 'ONAYLANDI' ? 'eski' : ''}">
        <a href="#/rapor/${r.rapor_id}"><b>${esc(r.rapor_no)}</b></a>${r.revizyon_no ? ` <span class="etiket mor">Rev.${r.revizyon_no}</span>` : ''}
        <div class="kucuk muted">${fmtTarih(r.rapor_tarihi)} · ${esc(etiket('rapor_tipi', r.rapor_tipi))}</div>
        <div style="margin-top:3px">${chip('rapor_durumu', r.durum)} ${chip('kontrol_sonucu', r.sonuc)} ${r.kaynak === 'ARSIV' ? chip('rapor_kaynagi', 'ARSIV') : ''}</div></div>`).join('')}</div>` : '<div class="bos">Henüz rapor yok.</div>'}</section>
  </div>`;
  $('#duzenle')?.addEventListener('click', async () => { if (await binaFormAc(b)) yenile(); });
  $('#baca-ekle')?.addEventListener('click', async () => { const r = await bacaFormAc({ bina_id: id }); if (r) git('/baca/' + r.baca_id); });
  $('#pasif')?.addEventListener('click', async () => {
    if (!await onayla(b.aktif_mi ? 'Bina pasife alınacak; aramalarda varsayılan olarak görünmez. Kayıtlar silinmez.' : 'Bina yeniden aktifleştirilecek.', { tehlike: b.aktif_mi })) return;
    await guncelle('bina', 'bina_id', id, { aktif_mi: !b.aktif_mi }); toast('Güncellendi.', 'basari'); yenile();
  });
  $('#birlestir')?.addEventListener('click', async () => {
    const adaylar = (await liste('v_bina_ozet', { filtre: q => q.eq('aktif_mi', true).neq('bina_id', id), sira: 'adres_ham', artan: true, limit: 500, say: false })).satirlar;
    const m = modal({ baslik: 'Binaları birleştir', govde: `<p class="muted" style="margin-top:0">Bu bina (<b>${esc(b.adres_ham)}</b>) pasife alınır; bacaları ve aktarım kayıtları seçeceğiniz hedef binaya taşınır. Bu işlem günlüğe yazılır.</p>
      <div class="alan"><label for="hedef">Hedef bina</label><select id="hedef">${adaylar.map(x => `<option value="${x.bina_id}">${esc(x.adres_ham)} — ${esc(x.ilce_adi)}</option>`).join('')}</select></div>`,
      butonlar: [{ etiket: 'Vazgeç' }, { etiket: 'Birleştir', sinif: 'tehlike', tikla: async () => {
        const hedef = Number($('#hedef', m.el).value); await rpc('sp_bina_birlestir', { p_kaynak: id, p_hedef: hedef }); toast('Binalar birleştirildi.', 'basari'); git('/bina/' + hedef); } }] });
  });
}
