// İşlem günlüğü (yalnız yönetici): kim, ne zaman, neyi değiştirdi; ayrıca veri tabanının reddettiği denemeler (NFR-11, VG-38).
import { esc, $, $$, chip, chipMetin, fmtZaman, secenekler, modal } from '../lib/ui.js';
import { listeKur } from '../lib/liste.js';
import { liste } from '../data/api.js';

export const BASLIK = 'İşlem günlüğü';
const TABLOLAR = ['bina', 'musteri', 'firma', 'personel', 'kullanici', 'baca', 'yakici_cihaz', 'baca_hatti', 'hat_direnc_unsuru', 'kontrol', 'kontrol_ayrinti', 'rapor', 'standart', 'kontrol_maddesi', 'not_sablonu', 'sistem_parametresi', 'ek_dosya', 'tum_veriler'];
// Reddedilen denemelerde hata kodunun anlamı (0004_fonksiyonlar.sql'deki VT kodları ve PostgreSQL sınıfları)
const KOD = { VT001: 'Süreç sırası', VT002: 'Tarih', VT003: 'Sonuç/açıklama', VT004: 'Onaylı kayıt kilidi', VT005: 'Rapor tipi', VT006: 'Yetki',
  VT007: 'Kalibrasyon', VT008: 'Ayrıntı türü', VT009: 'Son yönetici', VT010: 'Bina birleştirme', VT011: 'Eksik veri', VT012: 'Revizyon',
  VT013: 'Sürüm çakışması', VT014: 'Onaysız kullanıcı', VT015: 'Sunum aracı', 23505: 'Tekrarlı kayıt', 23503: 'İlişkili kayıt', 23514: 'Kural (CHECK)',
  23502: 'Zorunlu alan', 42501: 'Yetki (RLS)', 22001: 'Metin çok uzun', P0001: 'İş kuralı' };

export async function render({ kok, sorgu }) {
  const kul = Object.fromEntries((await liste('v_kullanici_liste', { limit: 500, say: false })).satirlar.map(k => [k.kullanici_id, k.personel || k.ad_soyad || k.eposta]));
  let sekme = sorgu.get('s') === 'red' ? 'red' : 'log';
  kok.innerHTML = `<div class="sayfa-baslik"><div><h1>İşlem günlüğü</h1><p>Kayıtlar eklenir, değiştirilir ve silinmez. Bir satıra tıklayarak ayrıntıyı görün.</p></div></div>
    <div class="sekmeler"><button class="sekme" data-s="log">Değişiklikler</button><button class="sekme" data-s="red">Reddedilen denemeler</button></div>
    <p class="muted kucuk" id="aciklama" style="margin:-8px 0 12px"></p><div id="l"></div>`;
  const kisi = id => esc(kul[id] || (id ? '#' + id : 'sistem'));

  function ciz() {
    $$('.sekme', kok).forEach(b => b.classList.toggle('aktif', b.dataset.s === sekme));
    const l = $('#l', kok);
    let satirlar = [];
    const tikla = ayrintiFn => (s) => { satirlar = s; l.querySelectorAll('tbody tr').forEach((tr, i) => { tr.style.cursor = 'pointer'; tr.onclick = () => ayrintiFn(satirlar[i]); }); };
    if (sekme === 'log') {
      $('#aciklama', kok).textContent = 'Tetikleyicilerin (tg_99_log) yazdığı başarılı ekleme, güncelleme ve silmeler.';
      listeKur({ kok: l, kaynak: 'islem_logu', aramaAlani: 'kayit_anahtari', aramaIpucu: 'Kayıt no…', sira: 'log_id', artan: false, limit: 30, sorgu,
        filtreler: [{ alan: 'tablo_adi', etiket: 'Tablo', secenekler: TABLOLAR.map(t => [t, t]) }, { alan: 'islem_turu', etiket: 'İşlem', secenekler: secenekler('islem_turu') }],
        sutunlar: [{ baslik: 'Zaman', hucre: s => fmtZaman(s.islem_zamani) }, { baslik: 'Kullanıcı', hucre: s => kisi(s.kullanici_id) },
          { baslik: 'İşlem', hucre: s => chip('islem_turu', s.islem_turu, s.islem_turu === 'INSERT' ? 'yesil' : s.islem_turu === 'DELETE' ? 'kirmizi' : 'mavi') },
          { baslik: 'Tablo / kayıt', hucre: s => `<span class="kod">${esc(s.tablo_adi)}</span> #${esc(s.kayit_anahtari)}` },
          { baslik: 'Değişen alanlar', hucre: s => { const d = degisen(s); return d.length ? `<span class="muted kucuk">${d.slice(0, 4).map(esc).join(', ')}${d.length > 4 ? ' …' : ''}</span>` : ''; } }],
        yuklendi: tikla(ayrinti) });
    } else {
      $('#aciklama', kok).textContent = 'Veri tabanının reddettiği ve geri alınan denemeler (iş kuralı, kısıt, yetki). İşlem geri alındığı için değişiklikler sekmesinde görünmez; uygulama bunları ayrı bir çağrıyla (sp_hata_kaydet) kaydeder.';
      listeKur({ kok: l, kaynak: 'hata_kaydi', aramaAlani: 'islem', aramaIpucu: 'İşlem (ör. sp_raporu_onayla)…', sira: 'hata_id', artan: false, limit: 30, sorgu,
        sutunlar: [{ baslik: 'Zaman', hucre: s => fmtZaman(s.hata_zamani) }, { baslik: 'Kullanıcı', hucre: s => kisi(s.kullanici_id) },
          { baslik: 'İşlem', hucre: s => `<span class="kod">${esc(s.islem)}</span>` },
          { baslik: 'Kod', hucre: s => s.sqlstate ? `${chipMetin(s.sqlstate, /^VT/.test(s.sqlstate) ? 'kirmizi' : '')}<div class="kucuk muted">${esc(KOD[s.sqlstate] || '')}</div>` : '' },
          { baslik: 'İleti', hucre: s => `<span class="kucuk">${esc(String(s.ileti).slice(0, 160))}</span>` }],
        yuklendi: tikla(reddedilen) });
    }
  }
  $$('.sekme', kok).forEach(b => b.onclick = () => { sekme = b.dataset.s; ciz(); });
  ciz();
}
const degisen = s => s.islem_turu === 'UPDATE' ? Object.keys(s.yeni_deger || {}).filter(k => !['surum', 'guncelleme_zamani'].includes(k) && JSON.stringify(s.yeni_deger[k]) !== JSON.stringify((s.eski_deger || {})[k])) : Object.keys(s.yeni_deger || s.eski_deger || {});
function ayrinti(s) {
  const alanlar = degisen(s);
  modal({ baslik: `${s.tablo_adi} #${s.kayit_anahtari} — ${s.islem_turu}`, genis: true, govde: `<table class="tablo"><thead><tr><th>Alan</th><th>Eski</th><th>Yeni</th></tr></thead><tbody>
    ${alanlar.map(a => `<tr><td class="kod">${esc(a)}</td><td>${s.eski_deger ? esc(JSON.stringify(s.eski_deger[a] ?? null)) : ''}</td><td>${s.yeni_deger ? esc(JSON.stringify(s.yeni_deger[a] ?? null)) : ''}</td></tr>`).join('')}</tbody></table>`, butonlar: [{ etiket: 'Kapat' }] });
}
function reddedilen(s) {
  const a = s.ayrinti || {};
  modal({ baslik: `Reddedilen deneme — ${s.islem}`, genis: true, govde: `<table class="tablo"><tbody>
    <tr><th>Zaman</th><td>${fmtZaman(s.hata_zamani)}</td></tr>
    <tr><th>Hata kodu</th><td><span class="kod">${esc(s.sqlstate || '')}</span> ${esc(KOD[s.sqlstate] || '')}</td></tr>
    <tr><th>İleti</th><td>${esc(s.ileti)}</td></tr>
    ${a.ayrinti ? `<tr><th>Ayrıntı</th><td>${esc(a.ayrinti)}</td></tr>` : ''}${a.ipucu ? `<tr><th>İpucu</th><td>${esc(a.ipucu)}</td></tr>` : ''}
    ${a.parametreler ? `<tr><th>Gönderilen değerler</th><td><code class="kucuk" style="white-space:pre-wrap;word-break:break-all">${esc(a.parametreler)}</code></td></tr>` : ''}
    </tbody></table>`, butonlar: [{ etiket: 'Kapat' }] });
}
