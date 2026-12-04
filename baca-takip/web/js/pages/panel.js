// Ana panel: sayaçlar, bekleyen işler, yaklaşan periyodik kontroller.
import { esc, chip, fmtTarih, tabloHtml, $, $$, IKON, yetkili } from '../lib/ui.js';
import { rpc, liste } from '../data/api.js';

export const BASLIK = 'Panel';

export async function render({ kok, kullanici, durum, git }) {
  const [ozet, yaklasan, acik, taslak] = await Promise.all([
    rpc('fn_panel_ozeti'),
    rpc('fn_yaklasan_periyodik', { p_gun: 60 }),
    liste('v_kontrol_liste', { filtre: q => q.eq('durum', 'ACIK'), sira: 'muayene_tarihi', artan: false, limit: 6, say: false }),
    liste('v_rapor_liste', { filtre: q => q.eq('durum', 'TASLAK'), sira: 'rapor_tarihi', artan: false, limit: 6, say: false }),
  ]);
  durum.ozet = ozet;
  const onayYetkili = yetkili('onay', kullanici.rol);
  const yazabilir = yetkili('kontrol', kullanici.rol);
  const son12 = ozet.son_12_ay || {};
  const toplam12 = Object.values(son12).reduce((a, b) => a + b, 0);

  kok.innerHTML = `
  <div class="sayfa-baslik"><div><h1>Merhaba, ${esc((kullanici.ad_soyad || '').split(' ')[0])}</h1><p>${esc(new Date().toLocaleDateString('tr-TR', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' }))}</p></div>
    <span class="bosluk"></span>${yazabilir ? `<a class="btn birincil" href="#/kontrol/yeni">${IKON.arti.replace('<svg', '<svg width="18" height="18"')} Yeni kontrol</a>` : ''}</div>
  <div class="izgara g4" style="margin-bottom:18px">
    <a class="kart sayac" href="#/kontroller?durum=ACIK"><b>${ozet.acik_kontrol}</b><span>Açık kontrol</span></a>
    <a class="kart sayac ${ozet.onay_bekleyen_rapor && onayYetkili ? 'uyari' : ''}" href="#/arsiv?durum=TASLAK"><b>${ozet.onay_bekleyen_rapor}</b><span>Onay bekleyen rapor</span></a>
    <a class="kart sayac" href="#/hatirlatma"><b>${ozet.yaklasan_periyodik}</b><span>Önümüzdeki ${esc(30)} günde vadesi dolan</span></a>
    <a class="kart sayac ${ozet.geciken_periyodik ? 'uyari' : ''}" href="#/hatirlatma"><b>${ozet.geciken_periyodik}</b><span>Vadesi geçmiş periyodik</span></a>
  </div>
  ${kullanici.rol === 'YONETICI' && (ozet.bekleyen_kullanici || ozet.elle_esleme_bekleyen) ? `<div class="uyari-kutu" style="margin-bottom:18px">
    ${ozet.bekleyen_kullanici ? `<a href="#/kullanicilar"><b>${ozet.bekleyen_kullanici}</b> kullanıcı onayınızı bekliyor</a>` : ''}
    ${ozet.bekleyen_kullanici && ozet.elle_esleme_bekleyen ? ' · ' : ''}${ozet.elle_esleme_bekleyen ? `<a href="#/aktarim"><b>${ozet.elle_esleme_bekleyen}</b> aktarım satırı elle eşleştirme bekliyor</a>` : ''}</div>` : ''}
  <div class="izgara g2">
    <section class="kart"><div class="kart-baslik"><h2>Vadesi yaklaşan / geçen bacalar</h2><span class="bosluk"></span><a class="kucuk" href="#/hatirlatma">Tümü</a></div>
      ${tabloHtml({ kolonlar: [
        { baslik: 'Adres', hucre: s => `<a href="#/baca/${s.baca_id}">${esc(s.adres)}</a><div class="muted kucuk">${esc(s.musteri_adi)}</div>` },
        { baslik: 'Vade', sinif: 'sag num', hucre: s => `${fmtTarih(s.vade)}<div class="kucuk ${s.kalan_gun < 0 ? '' : 'muted'}" style="${s.kalan_gun < 0 ? 'color:var(--ember);font-weight:600' : ''}">${s.kalan_gun < 0 ? Math.abs(s.kalan_gun) + ' gün gecikti' : s.kalan_gun + ' gün kaldı'}</div>` },
      ], satirlar: yaklasan.slice(0, 6), bos: 'Yaklaşan vade yok.' })}</section>
    <section class="kart"><div class="kart-baslik"><h2>Son 12 ayda onaylanan raporlar</h2></div>
      <div style="font-size:2.1rem;font-weight:650;letter-spacing:-.03em">${toplam12}</div>
      <div class="satir" style="margin:8px 0 14px">${['RPR001', 'RPR002', 'RPR003', 'RPR004'].map(t => `<span class="etiket">${t === 'RPR001' ? 'Proje' : t === 'RPR002' ? 'Montaj' : t === 'RPR003' ? 'Periyodik' : 'Sızdırmazlık'}: <b>${son12[t] || 0}</b></span>`).join('')}</div>
      <div class="muted kucuk">Bunların <b>${ozet.uygun_degil_son_12_ay}</b> tanesi "uygun değil" sonuçlandı.</div>
      <hr class="ayrac"><div class="kart-baslik"><h2 style="font-size:1rem">Bu sistemde ne yapılır?</h2></div>
      <ol class="muted kucuk" style="margin:8px 0 0;padding-left:18px;line-height:1.7"><li>Müşteri, bina ve bacayı kaydedin</li><li>Yeni bacada sırayla proje → montaj → sızdırmazlık kontrolü yapın</li><li>Raporu üretin; ikinci bir mühendis onaylasın</li><li>Onaylı rapor değişmez; düzeltme için revizyon açılır</li></ol></section>
  </div>
  <div class="izgara g2" style="margin-top:16px">
    <section class="kart"><div class="kart-baslik"><h2>Açık kontroller</h2><span class="bosluk"></span><a class="kucuk" href="#/kontroller?durum=ACIK">Tümü</a></div>
      ${tabloHtml({ kolonlar: [
        { baslik: 'Kontrol', hucre: s => `${chip('kontrol_turu', s.kontrol_turu, 'mavi')}<div class="kucuk" style="margin-top:3px">${esc(s.adres_ham)}</div>` },
        { baslik: 'Tarih', sinif: 'sag', hucre: s => fmtTarih(s.muayene_tarihi) },
      ], satirlar: acik.satirlar, git: s => '#/kontrol/' + s.kontrol_id, bos: 'Açık kontrol yok.' })}</section>
    <section class="kart"><div class="kart-baslik"><h2>Onay bekleyen raporlar</h2><span class="bosluk"></span><a class="kucuk" href="#/arsiv?durum=TASLAK">Tümü</a></div>
      ${tabloHtml({ kolonlar: [
        { baslik: 'Rapor', hucre: s => `<b>${esc(s.rapor_no)}</b> ${s.revizyon_no ? `<span class="etiket mor">Rev.${s.revizyon_no}</span>` : ''}<div class="kucuk muted">${esc(s.adres_ham)}</div>` },
        { baslik: 'Hazırlayan', hucre: s => esc(s.yapan) },
      ], satirlar: taslak.satirlar, git: s => '#/rapor/' + s.rapor_id, bos: 'Onay bekleyen rapor yok.' })}</section>
  </div>`;
  $$('[data-git]', kok).forEach(tr => tr.onclick = () => git(tr.dataset.git.replace(/^#/, '')));
}
