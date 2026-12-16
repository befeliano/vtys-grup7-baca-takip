// Aranabilir, filtrelenebilir, sayfalı liste bileşeni + Excel/CSV dışa aktarım.
import { esc, $, $$, tabloHtml, sayfalamaHtml, debounce, trSade, toast, iskelet } from './ui.js';
import { liste as listeGetir } from '../data/api.js';
import { dosyayaYaz } from './xlsx-io.js';

/**
 * ayar: { kok, kaynak, sutunlar, aramaAlani, aramaIpucu, filtreler:[{alan,etiket,secenekler:[[v,l]],varsayilan}],
 *         sira, artan, limit, git(satir)->hash, bos, disaAktar:{ad, satir(s)->obje}, sorgu: URLSearchParams, ek: q=>q }
 */
// Aramada adres kısaltmaları, veri tabanındaki adres_kisaltma tablosuyla aynı biçimde açılır ("Cd." → "cadde",
// "Mah." → atılır); böylece "Atatürk Cd." araması "atatürk cadde" olarak saklanan adresi bulur (VG-82).
const KISALTMA = { cd: 'cadde', cad: 'cadde', caddesi: 'cadde', sk: 'sokak', sok: 'sokak', sokagi: 'sokak', mah: '', mh: '', mahalle: '', mahallesi: '',
  bulv: 'bulvar', blv: 'bulvar', bulvari: 'bulvar', apt: 'apartman', apartmani: 'apartman', sitesi: 'site' };
export const aramaParcalari = q => trSade(q).replace(/[.,:;/]+/g, ' ').split(' ').filter(Boolean).map(p => p in KISALTMA ? KISALTMA[p] : p).filter(Boolean);

export function listeKur(ayar) {
  const { kok, kaynak, sutunlar, aramaAlani = 'ara', limit = 25 } = ayar;
  const durum = { q: '', sayfa: 0, filtre: {} };
  (ayar.filtreler || []).forEach(f => { durum.filtre[f.alan] = ayar.sorgu?.get(f.alan) ?? f.varsayilan ?? ''; });
  kok.innerHTML = `<div class="arac">
      ${aramaAlani ? `<input type="search" class="ara" placeholder="${esc(ayar.aramaIpucu || 'Ara…')}" aria-label="Ara">` : '<span class="ara"></span>'}
      ${(ayar.filtreler || []).map(f => `<select data-filtre="${f.alan}" aria-label="${esc(f.etiket)}"><option value="">${esc(f.etiket)}: tümü</option>${f.secenekler.map(([v, l]) => `<option value="${esc(v)}" ${String(durum.filtre[f.alan]) === String(v) ? 'selected' : ''}>${esc(l)}</option>`).join('')}</select>`).join('')}
      ${ayar.tarih ? `<label class="satir kucuk muted" style="gap:6px;flex-wrap:nowrap">${esc(ayar.tarih.etiket || 'Tarih')}
        <input type="date" data-tarih="bas" style="width:150px" value="${esc(ayar.sorgu?.get('bas') || '')}" aria-label="Başlangıç tarihi"> –
        <input type="date" data-tarih="bit" style="width:150px" value="${esc(ayar.sorgu?.get('bit') || '')}" aria-label="Bitiş tarihi"></label>` : ''}
      ${ayar.ustSag || ''}
      ${ayar.disaAktar ? `<span class="bosluk"></span><button class="btn kucuk" data-aktar="xlsx" title="Excel (.xlsx)">Excel</button><button class="btn kucuk" data-aktar="csv" title="CSV">CSV</button>` : ''}
    </div><div data-icerik>${iskelet(5)}</div>`;
  const icerik = $('[data-icerik]', kok);

  const filtreUygula = q => {
    if (aramaAlani && durum.q) { aramaParcalari(durum.q).forEach(p => { q = q.ilike(aramaAlani, `%${p}%`); }); }
    for (const [alan, v] of Object.entries(durum.filtre)) if (v !== '' && v != null) q = q.eq(alan, v === 'true' ? true : v === 'false' ? false : v);
    if (ayar.tarih && durum.bas) q = q.gte(ayar.tarih.alan, durum.bas);
    if (ayar.tarih && durum.bit) q = q.lte(ayar.tarih.alan, durum.bit);
    return ayar.ek ? ayar.ek(q) || q : q;
  };
  async function yukle() {
    try {
      const { satirlar, toplam } = await listeGetir(kaynak, { sec: ayar.sec || '*', filtre: filtreUygula, sira: ayar.sira, artan: ayar.artan ?? false, limit, sayfa: durum.sayfa });
      icerik.innerHTML = tabloHtml({ kolonlar: sutunlar, satirlar, git: ayar.git, bos: ayar.bos }) + sayfalamaHtml(toplam, durum.sayfa, limit);
      $$('[data-git]', icerik).forEach(tr => tr.onclick = e => { if (e.target.closest('a,button')) return; location.hash = tr.dataset.git.replace(/^#/, ''); });
      $$('[data-sayfa]', icerik).forEach(b => b.onclick = () => { durum.sayfa = Number(b.dataset.sayfa); yukle(); });
      ayar.yuklendi?.(satirlar, toplam);
    } catch (e) { icerik.innerHTML = `<div class="hata-kutu">${esc(e.message)}</div>`; }
  }
  const ara = $('.ara', kok);
  if (aramaAlani) ara.addEventListener('input', debounce(() => { durum.q = ara.value; durum.sayfa = 0; yukle(); }, 280));
  $$('[data-filtre]', kok).forEach(s => s.onchange = () => { durum.filtre[s.dataset.filtre] = s.value; durum.sayfa = 0; yukle(); });
  durum.bas = ayar.sorgu?.get('bas') || ''; durum.bit = ayar.sorgu?.get('bit') || '';
  $$('[data-tarih]', kok).forEach(i => i.onchange = () => { durum[i.dataset.tarih] = i.value; durum.sayfa = 0; yukle(); });
  $$('[data-aktar]', kok).forEach(b => b.onclick = async () => {
    b.disabled = true;
    try {
      // sunucu tek istekte en çok 1000 satır döndürür (Supabase varsayılanı); dışa aktarım sayfa sayfa tamamını alır
      const satirlar = [];
      for (let sayfa = 0; sayfa < 100; sayfa++) {
        const p = await listeGetir(kaynak, { sec: ayar.sec || '*', filtre: filtreUygula, sira: ayar.sira, artan: ayar.artan ?? false, limit: 1000, sayfa, say: false });
        satirlar.push(...p.satirlar); if (p.satirlar.length < 1000) break;
      }
      if (!satirlar.length) return toast('Dışa aktarılacak kayıt yok.', 'uyari');
      dosyayaYaz(satirlar.map(ayar.disaAktar.satir), `${ayar.disaAktar.ad}-${new Date().toISOString().slice(0, 10)}`, b.dataset.aktar, ayar.disaAktar.ad);
      toast(`${satirlar.length} kayıt dışa aktarıldı.`, 'basari');
    } catch (e) { toast(e.message, 'hata'); } finally { b.disabled = false; }
  });
  yukle();
  return { yenile: yukle, durum };
}
