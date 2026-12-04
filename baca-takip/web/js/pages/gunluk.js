// İşlem günlüğü (yalnız yönetici): kim, ne zaman, neyi değiştirdi.
import { esc, $, chip, fmtZaman, secenekler, modal } from '../lib/ui.js';
import { listeKur } from '../lib/liste.js';
import { liste } from '../data/api.js';

export const BASLIK = 'İşlem günlüğü';
const TABLOLAR = ['bina', 'musteri', 'firma', 'personel', 'kullanici', 'baca', 'yakici_cihaz', 'baca_hatti', 'hat_direnc_unsuru', 'kontrol', 'rapor', 'standart', 'kontrol_maddesi', 'not_sablonu', 'sistem_parametresi', 'ek_dosya'];

export async function render({ kok, sorgu }) {
  const kul = Object.fromEntries((await liste('v_kullanici_liste', { limit: 500, say: false })).satirlar.map(k => [k.kullanici_id, k.personel || k.eposta]));
  kok.innerHTML = '<div class="sayfa-baslik"><div><h1>İşlem günlüğü</h1><p>Kayıtlar eklenir, değiştirilir ve silinmez. Bir satıra tıklayarak eski/yeni değerleri görün.</p></div></div><div id="l"></div>';
  let satirlar = [];
  listeKur({ kok: kok.querySelector('#l'), kaynak: 'islem_logu', aramaAlani: 'kayit_anahtari', aramaIpucu: 'Kayıt no…', sira: 'log_id', artan: false, limit: 30, sorgu,
    filtreler: [{ alan: 'tablo_adi', etiket: 'Tablo', secenekler: TABLOLAR.map(t => [t, t]) }, { alan: 'islem_turu', etiket: 'İşlem', secenekler: secenekler('islem_turu') }],
    sutunlar: [{ baslik: 'Zaman', hucre: s => fmtZaman(s.islem_zamani) }, { baslik: 'Kullanıcı', hucre: s => esc(kul[s.kullanici_id] || (s.kullanici_id ? '#' + s.kullanici_id : 'sistem')) },
      { baslik: 'İşlem', hucre: s => chip('islem_turu', s.islem_turu, s.islem_turu === 'INSERT' ? 'yesil' : s.islem_turu === 'DELETE' ? 'kirmizi' : 'mavi') },
      { baslik: 'Tablo / kayıt', hucre: s => `<span class="kod">${esc(s.tablo_adi)}</span> #${esc(s.kayit_anahtari)}` },
      { baslik: 'Değişen alanlar', hucre: s => { const d = degisen(s); return d.length ? `<span class="muted kucuk">${d.slice(0, 4).map(esc).join(', ')}${d.length > 4 ? ' …' : ''}</span>` : ''; } }],
    yuklendi: (s) => { satirlar = s; kok.querySelectorAll('tbody tr').forEach((tr, i) => { tr.style.cursor = 'pointer'; tr.onclick = () => ayrinti(satirlar[i]); }); } });
}
const degisen = s => s.islem_turu === 'UPDATE' ? Object.keys(s.yeni_deger || {}).filter(k => !['surum', 'guncelleme_zamani'].includes(k) && JSON.stringify(s.yeni_deger[k]) !== JSON.stringify((s.eski_deger || {})[k])) : Object.keys(s.yeni_deger || s.eski_deger || {});
function ayrinti(s) {
  const alanlar = degisen(s);
  modal({ baslik: `${s.tablo_adi} #${s.kayit_anahtari} — ${s.islem_turu}`, genis: true, govde: `<table class="tablo"><thead><tr><th>Alan</th><th>Eski</th><th>Yeni</th></tr></thead><tbody>
    ${alanlar.map(a => `<tr><td class="kod">${esc(a)}</td><td>${s.eski_deger ? esc(JSON.stringify(s.eski_deger[a] ?? null)) : ''}</td><td>${s.yeni_deger ? esc(JSON.stringify(s.yeni_deger[a] ?? null)) : ''}</td></tr>`).join('')}</tbody></table>`, butonlar: [{ etiket: 'Kapat' }] });
}
