// Yeni kontrol sihirbazı: baca → tür (süreç sırasına göre) → müşteri → talep bilgisi.
import { esc, $, $$, chip, bugun, etiket, secenekler, toast, formHtml, formOku, formDogrula, debounce, trSade, uuid } from '../lib/ui.js';
import { liste, rpc, tek } from '../data/api.js';
import { musteriFormAc, firmalar, personeller } from '../lib/ortak.js';

export const BASLIK = 'Yeni kontrol';

function uygunTurler(baca, kontroller) {
  // veri tabanındaki kuralla aynı (FR-22, FR-23, FR-25): bir sonraki adım için önceki adımın onaylı ve UYGUN olması gerekir
  const onayli = new Set(kontroller.filter(k => k.rapor_durumu === 'ONAYLANDI' && k.sonuc === 'UYGUN').map(k => k.kontrol_turu));
  const acik = new Set(kontroller.filter(k => k.durum === 'ACIK').map(k => k.kontrol_turu));
  let t;
  if (baca.baca_statusu === 'YENI') t = [!onayli.has('PROJE') ? 'PROJE' : !onayli.has('MONTAJ') ? 'MONTAJ' : 'SIZDIRMAZLIK'];
  else t = ['PERIYODIK', 'SIZDIRMAZLIK'];
  return t.map(x => ({ tur: x, acik: acik.has(x), kontrol: kontroller.find(k => k.durum === 'ACIK' && k.kontrol_turu === x) }));
}

export async function render({ kok, sorgu, kullanici, git }) {
  const [firmaListe, perListe] = await Promise.all([firmalar(), personeller()]);
  const s = { baca: null, kontroller: [], tur: sorgu.get('tur') || null, musteri: null };
  kok.innerHTML = `<div class="sayfa-baslik"><div><h1>Yeni kontrol</h1><p>Önce bacayı seçin; sistem, yeni bacalarda proje → montaj → sızdırmazlık sırasını uygular.</p></div></div>
  <div class="izgara" style="max-width:860px">
    <section class="kart"><h2>1. Baca</h2><div id="baca-sec"></div></section>
    <section class="kart" id="adim2" hidden><h2>2. Kontrol türü</h2><div id="turler" class="satir"></div><div id="tur-not" class="muted kucuk" style="margin-top:8px"></div></section>
    <section class="kart" id="adim3" hidden><h2>3. Müşteri ve talep</h2><div id="m-alan"></div><hr class="ayrac"><div id="talep"></div></section>
    <div id="alt" hidden class="satir"><button class="btn birincil" id="baslat">Kontrolü başlat</button><a class="btn" href="#/kontroller">Vazgeç</a></div></div>`;

  // ---- 1. baca seçimi ----
  const bacaKutu = $('#baca-sec', kok);
  function bacaAramaCiz() {
    bacaKutu.innerHTML = `<input type="search" id="baca-ara" placeholder="Adres, tesisat no veya abone no yazın…" autocomplete="off"><div id="baca-sonuc" style="margin-top:10px"></div>`;
    const ara = debounce(async () => {
      const girdi = $('#baca-ara'); if (!girdi) return;      // sayfadan ayrılınmış olabilir
      const q = trSade(girdi.value); const kutu = $('#baca-sonuc');
      if (q.length < 2) { kutu.innerHTML = '<div class="muted kucuk">En az 2 karakter yazın.</div>'; return; }
      const r = await liste('v_baca_ozet', { filtre: x => { q.split(' ').forEach(p => { x = x.ilike('ara', `%${p}%`); }); return x.eq('aktif_mi', true); }, sira: 'adres_ham', artan: true, limit: 8, say: false });
      kutu.innerHTML = r.satirlar.length ? r.satirlar.map(b => `<button class="demo-kisi" style="margin-bottom:8px" data-baca="${b.baca_id}"><span style="flex:1"><b>${esc(b.adres_ham)}</b> <span class="muted">· ${esc(b.baca_tanimi || 'Baca #' + b.baca_id)}</span><br><span class="muted kucuk">${esc(b.ilce_adi)} · Tesisat ${esc(b.tesisat_no || '—')}</span></span>${chip('baca_statusu', b.baca_statusu)}</button>`).join('')
        : '<div class="muted">Eşleşen baca yok. Önce <a href="#/binalar">bina ve baca ekleyin</a>.</div>';
      $$('[data-baca]', kutu).forEach(bt => bt.onclick = () => sec(Number(bt.dataset.baca)));
    }, 250);
    $('#baca-ara').addEventListener('input', ara); ara();
  }
  async function sec(bacaId) {
    const [b, k] = await Promise.all([tek('v_baca_ozet', 'baca_id', bacaId), liste('v_kontrol_liste', { filtre: q => q.eq('baca_id', bacaId), sira: 'muayene_tarihi', artan: false, limit: 100, say: false })]);
    s.baca = b; s.kontroller = k.satirlar;
    bacaKutu.innerHTML = `<div class="satir"><div><b>${esc(b.adres_ham)}</b> · ${esc(b.baca_tanimi || 'Baca #' + b.baca_id)}<div class="muted kucuk">${esc(b.ilce_adi)} · ${chip('baca_statusu', b.baca_statusu)} ${etiket('yakma_tertibati', b.yakma_tertibati)}</div></div><span class="bosluk"></span><button class="btn kucuk" id="degistir">Değiştir</button></div>`;
    $('#degistir').onclick = () => { s.baca = null; $('#adim2').hidden = $('#adim3').hidden = $('#alt').hidden = true; bacaAramaCiz(); };
    turCiz();
    // müşteri varsayılanı: bu bacanın son kontrolündeki müşteri
    const son = s.kontroller[0]; if (son) { const m = await tek('musteri', 'musteri_id', son.musteri_id); if (m) musteriSec(m); } else musteriAramaCiz();
  }
  function turCiz() {
    const t = uygunTurler(s.baca, s.kontroller); $('#adim2').hidden = false;
    if (!s.tur || !t.some(x => x.tur === s.tur)) s.tur = t[0]?.tur;
    $('#turler').innerHTML = t.map(x => `<label class="demo-kisi" style="width:auto;cursor:pointer;${s.tur === x.tur ? 'border-color:var(--teal);background:#f1f8f6' : ''}"><input type="radio" name="tur" value="${x.tur}" ${s.tur === x.tur ? 'checked' : ''}><span><b>${esc(etiket('kontrol_turu', x.tur))}</b>${x.acik ? '<br><span class="kucuk" style="color:var(--ember)">açık kontrol var</span>' : ''}</span></label>`).join('') || '<span class="muted">Bu baca için açılabilecek kontrol yok.</span>';
    $$('[name=tur]', kok).forEach(r => r.onchange = () => { s.tur = r.value; turCiz(); });
    $('#tur-not').textContent = s.baca.baca_statusu === 'YENI' ? 'Yeni bacada adımlar atlanamaz: önceki adımın raporu onaylanmış ve sonucu "uygun" olmalıdır. Sızdırmazlık testi uygun çıkınca baca "mevcut" olur ve periyodik kontrole geçer.' : 'Mevcut bacada periyodik kontrol yapılır; gerekirse ayrıca sızdırmazlık testi eklenebilir.';
    const acikK = t.find(x => x.tur === s.tur && x.acik);
    if (acikK) { $('#alt').hidden = false; $('#baslat').textContent = 'Açık kontrole git'; $('#baslat').onclick = () => git('/kontrol/' + acikK.kontrol.kontrol_id); $('#adim3').hidden = true; return; }
    $('#baslat').textContent = 'Kontrolü başlat'; $('#adim3').hidden = false; $('#alt').hidden = !s.tur; $('#baslat').onclick = baslat; talepCiz();
  }
  // ---- müşteri ----
  function musteriAramaCiz() {
    $('#m-alan').innerHTML = `<div class="alan"><label>Müşteri</label><div class="satir" style="flex-wrap:nowrap"><input type="search" id="m-ara" placeholder="Müşteri adı yazın…" autocomplete="off"><button class="btn" id="m-yeni" type="button">Yeni müşteri</button></div></div><div id="m-sonuc" style="margin-top:8px"></div>`;
    const ara = debounce(async () => {
      const mg = $('#m-ara'); if (!mg) return;
      const q = trSade(mg.value); if (q.length < 2) { $('#m-sonuc').innerHTML = ''; return; }
      const r = await liste('musteri', { filtre: x => x.ilike('ad_normalize', `%${q}%`).eq('aktif_mi', true), sira: 'ad_unvan', artan: true, limit: 6, say: false });
      $('#m-sonuc').innerHTML = r.satirlar.map(m => `<button class="demo-kisi" style="margin-bottom:6px" data-m="${m.musteri_id}"><b>${esc(m.ad_unvan)}</b><span class="muted kucuk">${esc(m.telefon || '')}</span></button>`).join('') || '<div class="muted kucuk">Eşleşme yok; "Yeni müşteri" ile ekleyin.</div>';
      $$('[data-m]', $('#m-sonuc')).forEach(b => b.onclick = async () => musteriSec(r.satirlar.find(x => x.musteri_id == b.dataset.m)));
    }, 250);
    $('#m-ara').addEventListener('input', ara);
    $('#m-yeni').onclick = async () => { const m = await musteriFormAc(); if (m) musteriSec(m); };
  }
  function musteriSec(m) {
    s.musteri = m;
    $('#m-alan').innerHTML = `<div class="alan"><label>Müşteri</label><div class="satir"><b>${esc(m.ad_unvan)}</b><span class="muted">${esc(m.telefon || '')} ${esc(m.eposta || '')}</span><span class="bosluk"></span><button class="btn kucuk" id="m-degis">Değiştir</button></div></div>`;
    $('#m-degis').onclick = () => { s.musteri = null; musteriAramaCiz(); };
  }
  function talepCiz() {
    const alanlar = [
      { ad: 'talep_kaynagi', etiket: 'Talep kaynağı', tip: 'secim', zorunlu: true, s: 2, secenekler: secenekler('talep_kaynagi'), varsayilan: s.baca.baca_statusu === 'YENI' ? 'MONTAJ_FIRMASI' : 'SAHSI' },
      { ad: 'talep_eden_firma_id', etiket: 'Talep eden firma', tip: 'secim', s: 2, secenekler: firmaListe.filter(f => f.firma_turu !== 'MUAYENE').map(f => [f.firma_id, f.unvan]), yardim: 'Talep şahsi değilse zorunlu.' },
      { ad: 'talep_tarihi', etiket: 'Talep tarihi', tip: 'tarih', s: 2, max: bugun() },
      { ad: 'muayene_tarihi', etiket: 'Muayene tarihi', tip: 'tarih', zorunlu: true, s: 2, max: bugun(), varsayilan: bugun() },
      { ad: 'yapan_personel_id', etiket: 'Kontrolü yapan', tip: 'secim', zorunlu: true, s: 4, secenekler: perListe.map(p => [p.personel_id, `${p.ad} ${p.soyad}${p.unvan ? ' — ' + p.unvan : ''}`]), varsayilan: kullanici.personel_id },
    ];
    $('#talep').innerHTML = formHtml(alanlar, {}); $('#talep').dataset.alanlar = JSON.stringify(alanlar.map(a => a.ad));
  }
  async function baslat() {
    if (!s.musteri) return toast('Müşteri seçin.', 'uyari');
    if (!formDogrula($('#talep'))) return;
    const v = formOku($('#talep'), JSON.parse($('#talep').dataset.alanlar).map(ad => ({ ad })));
    if (v.talep_kaynagi !== 'SAHSI' && !v.talep_eden_firma_id) return toast('Talep eden firmayı seçin.', 'uyari');
    $('#baslat').disabled = true;
    try {
      const r = await rpc('sp_kontrol_kaydet', { p_payload: { kontrol: { ...v, baca_id: s.baca.baca_id, musteri_id: s.musteri.musteri_id, kontrol_turu: s.tur, istemci_kimligi: uuid() } } });
      toast('Kontrol açıldı.', 'basari'); git('/kontrol/' + r.kontrol_id);
    } catch (e) { toast(e.message, 'hata'); $('#baslat').disabled = false; }
  }

  bacaAramaCiz();
  if (sorgu.get('baca')) await sec(Number(sorgu.get('baca')));
}
