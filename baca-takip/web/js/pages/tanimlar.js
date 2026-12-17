// Yönetici tanımları: standartlar, kontrol maddeleri, not şablonları, adres kısaltmaları, ilçeler, sistem parametreleri.
import { esc, $, $$, chip, chipMetin, secenekler, etiket, toast, tabloHtml, IKON, modal, onayla } from '../lib/ui.js';
import { liste, ekle, guncelle, rpc } from '../data/api.js';
import { formPenceresi, onbellekTemizle, iller } from '../lib/ortak.js';

export const BASLIK = 'Tanımlar';
const evet = v => v ? chipMetin('✓', 'yesil') : '<span class="faint">—</span>';

const TANIMLAR = {
  standart: { ad: 'Standartlar', tablo: 'standart', pk: 'standart_id', sira: 'standart_kodu', onbellek: 'standart', aciklama: 'Rapora yazılan dayanak standartlar; "varsayılan" işaretliler yeni kontrolde önceden seçilir.',
    alanlar: [{ ad: 'standart_kodu', etiket: 'Kod', tip: 'metin', zorunlu: true, s: 2, max: 40 }, { ad: 'standart_adi', etiket: 'Adı', tip: 'metin', s: 4, max: 250 },
      { ad: 'proje_varsayilan', etiket: 'Proje için varsayılan', tip: 'onay', s: 3 }, { ad: 'montaj_varsayilan', etiket: 'Montaj için varsayılan', tip: 'onay', s: 3 },
      { ad: 'periyodik_varsayilan', etiket: 'Periyodik için varsayılan', tip: 'onay', s: 3 }, { ad: 'sizdirmazlik_varsayilan', etiket: 'Sızdırmazlık için varsayılan', tip: 'onay', s: 3 }, { ad: 'aktif_mi', etiket: 'Aktif', tip: 'onay', s: 6, varsayilan: true }],
    sutunlar: [{ baslik: 'Kod', hucre: s => `<b>${esc(s.standart_kodu)}</b>` }, { baslik: 'Adı', alan: 'standart_adi' }, { baslik: 'Proje', hucre: s => evet(s.proje_varsayilan) }, { baslik: 'Montaj', hucre: s => evet(s.montaj_varsayilan) },
      { baslik: 'Periyodik', hucre: s => evet(s.periyodik_varsayilan) }, { baslik: 'Sızd.', hucre: s => evet(s.sizdirmazlik_varsayilan) }, { baslik: 'Aktif', hucre: s => evet(s.aktif_mi) }] },
  madde: { ad: 'Kontrol maddeleri', tablo: 'kontrol_maddesi', pk: 'madde_id', sira: 'sira_no', onbellek: 'madde', aciklama: 'Montaj ve periyodik kontrol listesi (U / U.D. / N.U.). Eski raporlar onay anında kopyalandığı için bir maddeyi değiştirmek geçmişi etkilemez.',
    alanlar: [{ ad: 'sira_no', etiket: 'Sıra', tip: 'sayi', zorunlu: true, s: 1, min: 1, step: 1 }, { ad: 'madde_metni', etiket: 'Madde metni', tip: 'metin', zorunlu: true, s: 5, max: 250 },
      { ad: 'madde_grubu', etiket: 'Grup', tip: 'secim', zorunlu: true, s: 3, secenekler: secenekler('madde_grubu') }, { ad: 'aktif_mi', etiket: 'Aktif', tip: 'onay', s: 3, varsayilan: true }],
    sutunlar: [{ baslik: 'No', alan: 'sira_no', sinif: 'num' }, { baslik: 'Madde', alan: 'madde_metni' }, { baslik: 'Grup', hucre: s => etiket('madde_grubu', s.madde_grubu) }, { baslik: 'Aktif', hucre: s => evet(s.aktif_mi) }] },
  not: { ad: 'Not şablonları', tablo: 'not_sablonu', pk: 'not_id', sira: 'not_id', onbellek: 'not', aciklama: 'Rapor notlarına tek tıkla eklenen hazır cümleler.',
    alanlar: [{ ad: 'not_metni', etiket: 'Not metni', tip: 'uzunmetin', zorunlu: true, s: 6 }, { ad: 'varsayilan_mi', etiket: 'Yeni kontrole otomatik ekle', tip: 'onay', s: 3 }, { ad: 'aktif_mi', etiket: 'Aktif', tip: 'onay', s: 3, varsayilan: true }],
    sutunlar: [{ baslik: 'Not', alan: 'not_metni' }, { baslik: 'Varsayılan', hucre: s => evet(s.varsayilan_mi) }, { baslik: 'Aktif', hucre: s => evet(s.aktif_mi) }] },
  kisaltma: { ad: 'Adres kısaltmaları', tablo: 'adres_kisaltma', pk: 'kisaltma_id', sira: 'acik_hali', aciklama: 'Tekrarlı bina denetimi için adres sözcükleri birleştirilir (cd → cadde). Sol sütun aksansız, küçük harf yazılır. Boş karşılık, o sözcüğün atılması demektir (mah → boş).',
    alanlar: [{ ad: 'kisaltma', etiket: 'Kısaltma (küçük, aksansız)', tip: 'metin', zorunlu: true, s: 3, max: 15 }, { ad: 'acik_hali', etiket: 'Açık hali (boş bırakılabilir)', tip: 'metin', s: 3, max: 30 }, { ad: 'aktif_mi', etiket: 'Aktif', tip: 'onay', s: 6, varsayilan: true }],
    sutunlar: [{ baslik: 'Kısaltma', hucre: s => `<span class="kod">${esc(s.kisaltma)}</span>` }, { baslik: 'Açık hali', hucre: s => s.acik_hali ? esc(s.acik_hali) : '<span class="faint">(atılır)</span>' }, { baslik: 'Aktif', hucre: s => evet(s.aktif_mi) }],
    uyar: 'Kısaltma kaydedilince var olan binaların adres anahtarları da yeniden hesaplanır (VG-33). Yeni anahtarı başka bir binayla aynı çıkan bina değiştirilmez, mükerrer adayı olarak bildirilir.',
    sonra: async () => {
      const r = await rpc('sp_adres_anahtarlarini_yenile');
      const n = (r.cakisan || []).length;
      if (n) toast(`Adres anahtarları yenilendi. ${n} bina başka bir binayla aynı adrese düştü (ör. #${r.cakisan[0].bina_id} ↔ #${r.cakisan[0].ayni_anahtarli_bina_id}); bina ayrıntısından birleştirin.`, 'hata', 9000);
      else toast('Var olan binaların adres anahtarları yeni kısaltmaya göre güncellendi.', 'basari');
    } },
  ilce: { ad: 'İlçeler', tablo: 'ilce', pk: 'ilce_id', sira: 'ilce_adi', onbellek: 'ilce', aciklama: 'Eskişehir, Ankara, Afyonkarahisar, Bilecik ve Kütahya ilçeleri tanımlıdır. İlçeleri görmek ya da eklemek için ilin satırını açın; listede olmayan bir ilden kontrol gelirse "İl seçerek ekle" ile ilçesini ekleyin.', gruplu: true,
    alanlar: async () => [{ ad: 'il_id', etiket: 'İl', tip: 'secim', zorunlu: true, s: 3, secenekler: (await iller()).map(i => [i.il_id, i.il_adi]) }, { ad: 'ilce_adi', etiket: 'İlçe adı', tip: 'metin', zorunlu: true, s: 3, max: 50 }],
    sutunlar: [{ baslik: 'İlçe', alan: 'ilce_adi' }, { baslik: 'İl no', alan: 'il_id', sinif: 'num' }] },
  param: { ad: 'Sistem parametreleri', tablo: 'sistem_parametresi', pk: 'parametre_adi', sira: 'parametre_adi', onbellek: 'param', yalnizDuzenle: true, aciklama: 'Eşikler ve süreler. Değişiklikler işlem günlüğüne yazılır.',
    alanlar: [{ ad: 'deger', etiket: 'Değer', tip: 'metin', zorunlu: true, s: 6, max: 100 }],
    sutunlar: [{ baslik: 'Parametre', hucre: s => `<span class="kod">${esc(s.parametre_adi)}</span>` }, { baslik: 'Değer', hucre: s => `<b>${esc(s.deger)}</b>` }, { baslik: 'Açıklama', hucre: s => `<span class="muted kucuk">${esc(s.aciklama || '')}</span>` }] },
};

// =====================================================================================================
// SINIF SUNUMU (GEÇİCİ): test verisi yükleme ve tüm verileri sıfırlama kartı. Firmaya teslimden önce
// SINIF_SUNUMU = false yapın ve supabase/guncellemeler/teslim_oncesi_sifirlamayi_kaldir.sql'i çalıştırın.
// =====================================================================================================
const SINIF_SUNUMU = true;
const SIFIRLA_METNI = 'TÜM VERİLERİ SİL';

function sinifSunumuKarti() {
  return `<section class="kart" id="sinif-sunumu" style="margin-bottom:18px;border-left:4px solid var(--kirmizi)">
    <div class="kart-baslik"><h2 style="margin:0">Sınıf sunumu (geçici)</h2>${chipMetin('Teslimde kaldırılacak', 'kirmizi')}</div>
    <p class="muted" style="margin:6px 0 12px">Sunum için uydurma Eskişehir verisi yükler (9 müşteri, 12 bina, 15 baca, 20 kontrol: açık taslak, onay bekleyen,
      onaylı, uygun değil, revizyonlu; vadesi yaklaşan/geçen periyodik; tamamlanmamış yeni baca; benzer adres örnekleri).
      Sıfırlama bütün iş verilerini (müşteri, bina, baca, kontrol, rapor, aktarım, e-posta kuyruğu, işlem günlüğü) siler;
      kullanıcılar, kullanıcıya bağlı personel, muayene firması ve tanımlar korunur.</p>
    <div class="satir" style="gap:10px;flex-wrap:wrap">
      <button class="btn birincil" id="test-yukle">Test verisi yükle</button>
      <button class="btn tehlike" id="tum-sifirla">Tüm verileri sıfırla</button>
    </div></section>`;
}

function sinifSunumuBagla(kok) {
  $('#test-yukle', kok)?.addEventListener('click', async e => {
    const b = e.currentTarget;
    if (!await onayla('Uydurma test verisi bu veri tabanına eklenecek. Sınıf sunumundan sonra "Tüm verileri sıfırla" ile silinebilir.', { evet: 'Yükle', baslik: 'Test verisi yüklensin mi?' })) return;
    b.disabled = true;
    try {
      const r = await rpc('sp_test_verisi_yukle');
      toast(`Test verisi yüklendi: ${r.musteri} müşteri, ${r.bina} bina, ${r.baca} baca, ${r.kontrol} kontrol (${r.onayli_rapor} onaylı, ${r.taslak_rapor} onay bekleyen rapor).`, 'basari', 7000);
      onbellekTemizle(); setTimeout(() => location.reload(), 900);
    } catch (h) { toast(h.message, 'hata'); } finally { b.disabled = false; }
  });
  $('#tum-sifirla', kok)?.addEventListener('click', () => {
    const m = modal({ baslik: 'Tüm verileri sıfırla', govde: `<div class="hata-kutu" style="margin-bottom:12px"><b>Bu işlem geri alınamaz.</b> Bütün müşteri, bina, baca,
        kontrol ve rapor kayıtları, aktarımlar, e-posta kuyruğu ve işlem günlüğü silinir; rapor numaraları baştan başlar.
        Kullanıcılar, kullanıcıya bağlı personel, muayene firması ve tanımlar korunur. Depodaki ek dosyalar silinmez.</div>
        <label class="kucuk">Onaylamak için <b class="kod">${esc(SIFIRLA_METNI)}</b> yazın</label>
        <input type="text" id="sifirla-metin" autocomplete="off" spellcheck="false" style="width:100%;margin-top:6px" aria-label="Onay metni">`,
      butonlar: [{ etiket: 'Vazgeç' }, { etiket: 'Tüm verileri sil', sinif: 'tehlike', tikla: async n => {
        const v = $('#sifirla-metin', n.govde).value.trim();
        if (v !== SIFIRLA_METNI) { toast(`Onay metni eşleşmiyor: tam olarak "${SIFIRLA_METNI}" yazın.`, 'hata'); return false; }
        const r = await rpc('sp_tum_verileri_sifirla', { p_onay: v });
        toast(`Veriler sıfırlandı (${r.silinen?.kontrol ?? 0} kontrol, ${r.silinen?.bina ?? 0} bina silindi).`, 'basari', 7000);
        onbellekTemizle(); setTimeout(() => location.reload(), 900);
      } }] });
    const sil = m.el.querySelector('.modal-alt .btn.tehlike'), giris = $('#sifirla-metin', m.govde);
    if (sil && giris) { sil.disabled = true; giris.addEventListener('input', () => { sil.disabled = giris.value.trim() !== SIFIRLA_METNI; }); giris.focus(); }
  });
}

// İlçeler: il başına tek satır; ilçeler açılır pencerede (sekme şişmesin).
async function ilceGruplu(ic, t, satirlar, yenile) {
  const ilListe = await iller();
  const gruplar = new Map();
  satirlar.forEach(r => { if (!gruplar.has(r.il_id)) gruplar.set(r.il_id, []); gruplar.get(r.il_id).push(r); });
  const ilAdi = id => ilListe.find(i => Number(i.il_id) === Number(id))?.il_adi || String(id);
  const sirali = [...gruplar.keys()].sort((a, b) => ilAdi(a).localeCompare(ilAdi(b), 'tr'));
  const form = async (kayit, varsayilan) => {
    const alanlar = await t.alanlar();
    const r = await formPenceresi({ baslik: kayit ? 'İlçe — düzenle' : 'İlçe — ekle', alanlar, kayit: kayit || varsayilan || {}, genis: true,
      kaydet: v => kayit ? guncelle(t.tablo, t.pk, kayit[t.pk], v) : ekle(t.tablo, v) });
    if (r) { onbellekTemizle(t.onbellek); yenile(); }
    return r;
  };
  ic.innerHTML = `<div class="satir" style="margin-bottom:12px"><p class="muted" style="margin:0;flex:1">${esc(t.aciklama)}</p>
      <button class="btn birincil" id="ekle">${IKON.arti.replace('<svg', '<svg width="16" height="16"')} İl seçerek ekle</button></div>
    ${tabloHtml({ kolonlar: [
      { baslik: 'İl', hucre: id => `<b>${esc(ilAdi(id))}</b>` },
      { baslik: 'Plaka', sinif: 'num', hucre: id => String(id).padStart(2, '0') },
      { baslik: 'İlçe sayısı', sinif: 'num', hucre: id => String(gruplar.get(id).length) },
      { baslik: 'İlçeler', hucre: id => `<span class="muted kucuk">${esc(gruplar.get(id).slice(0, 5).map(x => x.ilce_adi).join(', '))}${gruplar.get(id).length > 5 ? ' …' : ''}</span>` },
      { baslik: '', sinif: 'sag', hucre: id => `<button class="btn kucuk" data-il="${esc(id)}">İlçeleri aç</button>` }], satirlar: sirali })}`;
  $('#ekle', ic).onclick = () => form(null);
  $$('[data-il]', ic).forEach(b => b.onclick = () => {
    const id = Number(b.dataset.il), liste_ = [...gruplar.get(id)].sort((a, c) => a.ilce_adi.localeCompare(c.ilce_adi, 'tr'));
    const m = modal({ baslik: `${ilAdi(id)} ilçeleri (${liste_.length})`, genis: true,
      govde: `<div class="satir" style="margin-bottom:10px"><input type="search" id="ilce-ara" placeholder="İlçe ara…" style="flex:1"><button class="btn birincil kucuk" id="ilce-ekle">Bu ile ilçe ekle</button></div>
        <div style="max-height:55vh;overflow:auto">${tabloHtml({ kolonlar: [{ baslik: 'İlçe', alan: 'ilce_adi' }, { baslik: '', sinif: 'sag', hucre: s => `<button class="btn kucuk" data-d="${esc(s.ilce_id)}">Düzenle</button>` }], satirlar: liste_ })}</div>` });
    const g = m.govde;
    $('#ilce-ara', g).oninput = e => { const q = e.target.value.toLocaleLowerCase('tr'); $$('tbody tr', g).forEach(tr => { tr.hidden = !tr.textContent.toLocaleLowerCase('tr').includes(q); }); };
    $('#ilce-ekle', g).onclick = () => { m.kapat(); form(null, { il_id: id }); };
    $$('[data-d]', g).forEach(x => x.onclick = () => { m.kapat(); form(liste_.find(r => String(r.ilce_id) === x.dataset.d)); });
  });
}

export async function render({ kok, sorgu, kullanici }) {
  let anah = TANIMLAR[sorgu.get('t')] ? sorgu.get('t') : 'standart';
  const sunum = SINIF_SUNUMU && kullanici?.rol === 'YONETICI';
  kok.innerHTML = `<div class="sayfa-baslik"><div><h1>Tanımlar</h1><p>Rapor ve kontrol davranışını belirleyen yönetici ayarları.</p></div></div>
    ${sunum ? sinifSunumuKarti() : ''}
    <div class="sekmeler">${Object.entries(TANIMLAR).map(([k, t]) => `<button class="sekme" data-t="${k}">${esc(t.ad)}</button>`).join('')}</div><div id="ic"></div>`;
  if (sunum) sinifSunumuBagla(kok);
  async function ciz() {
    $$('.sekme', kok).forEach(b => b.classList.toggle('aktif', b.dataset.t === anah));
    const t = TANIMLAR[anah], ic = $('#ic', kok); ic.innerHTML = '<div class="iskelet"></div>';
    const { satirlar } = await liste(t.tablo, { sira: t.sira, artan: true, limit: 2000, say: false });
    if (t.gruplu) return ilceGruplu(ic, t, satirlar, ciz);
    ic.innerHTML = `<div class="satir" style="margin-bottom:12px"><p class="muted" style="margin:0;flex:1">${esc(t.aciklama)}</p>${t.yalnizDuzenle ? '' : `<button class="btn birincil" id="ekle">${IKON.arti.replace('<svg', '<svg width="16" height="16"')} Ekle</button>`}</div>
      ${t.uyar ? `<div class="bilgi-kutu" style="margin-bottom:12px">${esc(t.uyar)}</div>` : ''}
      ${tabloHtml({ kolonlar: [...t.sutunlar, { baslik: '', sinif: 'sag', hucre: s => `<button class="btn kucuk" data-d="${esc(s[t.pk])}">Düzenle</button>` }], satirlar })}`;
    const form = async kayit => {
      const alanlar = typeof t.alanlar === 'function' ? await t.alanlar() : t.alanlar;
      const r = await formPenceresi({ baslik: kayit ? t.ad + ' — düzenle' : t.ad + ' — ekle', alanlar, kayit: kayit || {}, genis: true,
        kaydet: v => kayit ? guncelle(t.tablo, t.pk, kayit[t.pk], v) : ekle(t.tablo, v) });
      if (r) {
        if (t.onbellek) onbellekTemizle(t.onbellek);
        if (t.sonra) { try { await t.sonra(); } catch (e) { toast(e.message, 'hata'); } }
        ciz();
      }
    };
    $('#ekle', ic)?.addEventListener('click', () => form(null));
    $$('[data-d]', ic).forEach(b => b.onclick = () => form(satirlar.find(x => String(x[t.pk]) === b.dataset.d)));
  }
  $$('.sekme', kok).forEach(b => b.onclick = () => { anah = b.dataset.t; ciz(); });
  ciz();
}
