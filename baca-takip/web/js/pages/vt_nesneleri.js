// Veri tabanı nesneleri (yalnız yönetici): saklı yordamlar, fonksiyonlar ve tetikleyiciler; açıklamaları
// (COMMENT ON, 0015) ve kodları veri tabanı kataloğundan canlı okunur (fn_vt_nesneleri, fn_vt_nesne_kullanim).
// Adres: #/vt-nesneleri?sekme=tetikleyici&ara=tg_99_log  (ara tek nesneye uyuyorsa kodu açık gelir)
import { esc, $, $$, toast, trSade, fmtZaman, debounce } from '../lib/ui.js';
import { rpc } from '../data/api.js';

export const BASLIK = 'Veri tabanı nesneleri';

const SEKMELER = [
  { k: 'yordam', ad: 'Saklı yordamlar' },
  { k: 'fonksiyon', ad: 'Fonksiyonlar' },
  { k: 'tetikleyici', ad: 'Tetikleyiciler' },
];
const OLAY = { INSERT: 'Ekleme', UPDATE: 'Güncelleme', DELETE: 'Silme', TRUNCATE: 'Boşaltma' };

// "Amaç. Kullanıldığı yer: … Gereksinim: …" metnini parçalara ayırır
function parcala(metin) {
  const m = String(metin || '');
  const i = m.indexOf('Kullanıldığı yer:'), g = m.indexOf('Gereksinim:');
  const son = (a, b) => m.slice(a, b < 0 ? undefined : b).trim().replace(/\.$/, '');
  return {
    amac: (i >= 0 ? m.slice(0, i) : g >= 0 ? m.slice(0, g) : m).trim(),
    yer: i >= 0 ? son(i + 17, g > i ? g : -1) : '',
    gereksinim: g >= 0 ? son(g + 11, -1) : '',
  };
}

async function kopyala(metin) {
  try { await navigator.clipboard.writeText(metin); }
  catch {
    const t = document.createElement('textarea'); t.value = metin; t.style.position = 'fixed'; t.style.opacity = '0';
    document.body.appendChild(t); t.select(); document.execCommand('copy'); t.remove();
  }
  toast('Kod panoya kopyalandı.', 'basari');
}

export async function render({ kok, sorgu, kullanici }) {
  const [v, kullanim] = await Promise.all([
    rpc('fn_vt_nesneleri', {}),
    kullanici.rol === 'YONETICI' ? rpc('fn_vt_nesne_kullanim', { p_gun: 30 }).catch(() => null) : null,
  ]);
  const tgFonk = Object.fromEntries(v.tetikleyici_fonksiyonlari.map(f => [f.ad, f]));
  const veri = {
    yordam: v.yordamlar.filter(y => y.tur === 'yordam'),
    fonksiyon: v.yordamlar.filter(y => y.tur !== 'yordam'),
    tetikleyici: v.tetikleyiciler,
  };
  const islem = Object.fromEntries((kullanim?.tablolar || []).map(t => [t.tablo, t]));
  let sekme = SEKMELER.some(s => s.k === sorgu.get('sekme')) ? sorgu.get('sekme') : 'yordam';
  let ara = sorgu.get('ara') || '';
  const o = v.ozet;

  const sayac = (n, ad, ipucu = '') => `<div class="kart sayac" title="${esc(ipucu)}"><b class="num">${n}</b><span>${esc(ad)}</span></div>`;
  kok.innerHTML = `<div class="sayfa-baslik"><div><h1>Veri tabanı nesneleri</h1>
      <p>Saklı yordam, fonksiyon ve tetikleyiciler veri tabanı kataloğundan canlı okunur. Açıklamalar <span class="kod">COMMENT ON</span> ile
      veri tabanında saklanır; bir satıra tıklayınca kodu açılır.</p></div></div>
    <div class="izgara vt-ozet" style="margin-bottom:16px">
      ${sayac(o.tablo, 'Tablo')}${sayac(o.gorunum, 'Görünüm')}
      ${sayac(o.yordam, 'Saklı yordam (sp_)')}${sayac(o.fonksiyon - o.yordam, 'Fonksiyon (fn_)')}
      ${sayac(o.tetikleyici_fonksiyonu, 'Tetikleyici fonksiyonu')}
      ${sayac(o.tetikleyici + (o.tetikleyici_diger_sema ? `<small style="font-size:1rem;color:var(--muted)"> +${o.tetikleyici_diger_sema}</small>` : ''), 'Tetikleyici', o.tetikleyici_diger_sema ? `public şemasında ${o.tetikleyici}, auth.users üzerinde ${o.tetikleyici_diger_sema}` : '')}
      ${sayac(o.politika, 'RLS politikası')}${sayac(o.dizin, 'Dizin')}</div>
    <section class="kart">
      <div class="sekmeler" role="tablist">${SEKMELER.map(s => `<button class="sekme" role="tab" data-sekme="${s.k}">${esc(s.ad)} <span class="muted kucuk">(${veri[s.k].length})</span></button>`).join('')}</div>
      <div class="arac satir" style="margin-bottom:12px"><input type="search" id="vt-ara" placeholder="Ad, açıklama, ekran veya tablo ara… (ör. onayla, rapor, VG-31)" value="${esc(ara)}" style="flex:1;min-width:220px">
        <span class="muted kucuk" id="vt-sayi"></span></div>
      <div id="vt-liste"></div>
    </section>
    <section class="kart" id="vt-kullanim" style="margin-top:16px" hidden></section>`;

  const ciz = () => {
    $$('.sekme', kok).forEach(b => b.classList.toggle('aktif', b.dataset.sekme === sekme));
    const a = trSade(ara).toLocaleLowerCase('tr-TR').trim();
    const uy = x => !a || trSade([x.ad, x.aciklama, x.tablo, x.fonksiyon, x.argumanlar].filter(Boolean).join(' ')).toLocaleLowerCase('tr-TR').includes(a);
    const satirlar = veri[sekme].filter(uy);
    $('#vt-sayi', kok).textContent = `${satirlar.length} / ${veri[sekme].length}`;
    const tet = sekme === 'tetikleyici';
    const bas = tet ? '<th style="width:190px">Tetikleyici</th><th style="width:150px">Tablo</th><th style="width:170px">Zaman / olay</th><th>Açıklama ve kullanıldığı yer</th>'
      : '<th style="width:250px">Ad</th><th style="width:120px">Güvenlik</th><th>Açıklama ve kullanıldığı yer</th>';
    const govde = satirlar.map((x, i) => {
      const p = parcala(x.aciklama);
      const acik = `<div>${esc(p.amac) || '<span class="faint">Açıklama yok.</span>'}</div>
        ${p.yer ? `<div class="kucuk" style="margin-top:3px"><b>Kullanıldığı yer:</b> ${esc(p.yer)}</div>` : ''}
        ${p.gereksinim ? `<div class="kucuk muted">Gereksinim: ${esc(p.gereksinim)}</div>` : ''}`;
      const hucre = tet
        ? `<td><span class="kod">${esc(x.ad)}</span><div class="kucuk muted" style="margin-top:3px">→ ${esc(x.fonksiyon)}()</div></td>
           <td><span class="kod">${esc(x.tablo)}</span>${islem[x.tablo] && x.fonksiyon === 'tg_islem_logu' ? `<div class="kucuk muted" style="margin-top:3px">son 30 gün: ${islem[x.tablo].toplam} işlem</div>` : ''}</td>
           <td><span class="etiket ${x.zaman === 'BEFORE' ? 'mavi' : 'yesil'}">${esc(x.zaman)}</span><div class="kucuk" style="margin-top:3px">${x.olaylar.map(e => esc(OLAY[e] || e)).join(', ')}</div></td>`
        : `<td><span class="kod">${esc(x.ad)}</span><div class="kucuk muted" style="margin-top:3px;word-break:break-word">(${esc(x.argumanlar)}) → ${esc(x.donus)}</div></td>
           <td><span class="etiket ${x.guvenlik === 'definer' ? 'turuncu' : ''}" title="${x.guvenlik === 'definer' ? 'SECURITY DEFINER: sahibinin yetkisiyle çalışır, yetkiyi kendisi denetler' : 'SECURITY INVOKER: çağıranın yetkisiyle, RLS geçerli'}">${x.guvenlik === 'definer' ? 'DEFINER' : 'INVOKER'}</span>
             <div class="kucuk muted" style="margin-top:3px">${x.anonim ? 'anonim + oturum' : x.istemci ? 'uygulamadan çağrılır' : 'yalnız içeriden'}</div></td>`;
      return `<tr class="vt-satir" data-i="${i}" tabindex="0">${hucre}<td>${acik}</td></tr><tr class="vt-kod" data-kod="${i}" hidden><td colspan="${tet ? 4 : 3}"></td></tr>`;
    }).join('');
    $('#vt-liste', kok).innerHTML = satirlar.length
      ? `<div class="tablo-kap"><table class="tablo"><thead><tr>${bas}</tr></thead><tbody>${govde}</tbody></table></div>`
      : '<div class="bos">Aramaya uyan nesne yok.</div>';

    const ac = (i) => {
      const x = satirlar[i], tr = $(`tr[data-kod="${i}"]`, kok);
      if (!tr.hidden) { tr.hidden = true; return; }
      const parca = [{ baslik: tet ? 'Tetikleyici tanımı (pg_get_triggerdef)' : 'Kod (pg_get_functiondef)', kod: x.kod }];
      if (tet && tgFonk[x.fonksiyon]) parca.push({ baslik: `Tetikleyici fonksiyonu: ${x.fonksiyon}() · ${tgFonk[x.fonksiyon].guvenlik === 'definer' ? 'SECURITY DEFINER' : 'SECURITY INVOKER'} · ${tgFonk[x.fonksiyon].tetikleyici_sayisi} tetikleyicide kullanılıyor`, kod: tgFonk[x.fonksiyon].kod });
      tr.firstElementChild.innerHTML = parca.map((p, j) => `<div class="satir" style="margin:${j ? 14 : 2}px 0 6px"><b class="kucuk">${esc(p.baslik)}</b><span class="bosluk"></span>
          <button class="btn kucuk" data-kopyala="${j}">Kopyala</button></div><pre class="kod-blok">${esc(p.kod)}</pre>`).join('');
      $$('[data-kopyala]', tr).forEach(b => b.onclick = () => kopyala(parca[Number(b.dataset.kopyala)].kod));
      tr.hidden = false;
    };
    $$('.vt-satir', kok).forEach(tr => {
      tr.onclick = () => ac(Number(tr.dataset.i));
      tr.onkeydown = e => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); ac(Number(tr.dataset.i)); } };
    });
    // adresle gelen arama tek nesneye uyuyorsa (ya da adı birebir eşleşiyorsa) kodu açık göster
    const tam = satirlar.findIndex(x => x.ad === ara.trim());
    if (satirlar.length === 1) ac(0); else if (tam >= 0 && satirlar.filter(x => x.ad === ara.trim()).length === 1) ac(tam);

    const k = $('#vt-kullanim', kok);
    k.hidden = !(tet && kullanim);
    if (tet && kullanim) {
      k.innerHTML = `<h2>Son ${kullanim.gun} günde tetikleyicilerin işlem günlüğüne yazdığı satırlar</h2>
        <p class="muted kucuk" style="margin:4px 0 12px">Her satırı <span class="kod">tg_99_log</span> tetikleyicisi (<span class="kod">tg_islem_logu</span>) yazar;
        <span class="kod">kontrol_ayrinti</span> satırlarını <span class="kod">sp_kontrol_kaydet</span> yazar. Toplam: <b>${kullanim.toplam}</b></p>
        ${kullanim.tablolar.length ? `<div class="tablo-kap"><table class="tablo"><thead><tr><th>Tablo</th><th class="sag">Ekleme</th><th class="sag">Güncelleme</th><th class="sag">Silme</th><th class="sag">Toplam</th><th>Son işlem</th></tr></thead><tbody>
        ${kullanim.tablolar.map(t => `<tr><td><a href="#/gunluk?tablo_adi=${encodeURIComponent(t.tablo)}" class="kod">${esc(t.tablo)}</a></td><td class="sag num">${t.ekleme}</td><td class="sag num">${t.guncelleme}</td><td class="sag num">${t.silme}</td><td class="sag num"><b>${t.toplam}</b></td><td class="kucuk">${fmtZaman(t.son_islem)}</td></tr>`).join('')}
        </tbody></table></div>` : '<div class="bos">Bu dönemde günlüğe yazılmış işlem yok.</div>'}`;
    }
  };

  $$('.sekme', kok).forEach(b => b.onclick = () => { sekme = b.dataset.sekme; ciz(); });
  $('#vt-ara', kok).addEventListener('input', debounce(e => { ara = e.target.value; ciz(); }, 150));
  // aranan nesne başka sekmedeyse o sekmeye geç
  if (ara && !sorgu.get('sekme')) {
    const bul = SEKMELER.find(s => veri[s.k].some(x => x.ad === ara.trim()));
    if (bul) sekme = bul.k;
  }
  ciz();
  return { baslik: BASLIK };
}
