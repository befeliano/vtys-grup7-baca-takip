// Giden e-posta kuyruğu (hatırlatmalar). Gönderimi Edge Function yapar; burada izlenir.
import { esc, chip, fmtTarih, fmtZaman, secenekler, toast, $ } from '../lib/ui.js';
import { listeKur } from '../lib/liste.js';
import { rpc } from '../data/api.js';

export const BASLIK = 'E-posta kayıtları';
export async function render({ kok, sorgu, kullanici, durum }) {
  kok.innerHTML = `<div class="sayfa-baslik"><div><h1>E-posta kayıtları</h1><p>Periyodik kontrol hatırlatmaları. Aynı baca ve vade için yalnızca bir e-posta kuyruğa alınır.</p></div><span class="bosluk"></span>
    ${kullanici.rol === 'YONETICI' ? '<button class="btn birincil" id="planla">Yeni hatırlatmaları kuyruğa al</button>' : ''}</div>
    <div class="${durum.mod === 'demo' ? 'bilgi-kutu' : 'bilgi-kutu'}" style="margin-bottom:14px">${durum.mod === 'demo' ? '<b>Demo:</b> e-posta gönderimi yapılmaz; kuyruk kayıtları gösterilir.' : 'Gönderim, zamanlanmış Supabase Edge Function ile (Brevo) yapılır. Test için Mailtrap kullanılabilir.'}</div><div id="l"></div>`;
  listeKur({ kok: kok.querySelector('#l'), kaynak: 'eposta_kaydi', aramaAlani: 'alici_adresi', aramaIpucu: 'Alıcı e-posta…', sira: 'olusturma_zamani', artan: false, sorgu,
    filtreler: [{ alan: 'durum', etiket: 'Durum', secenekler: secenekler('eposta_durumu') }],
    sutunlar: [{ baslik: 'Alıcı', hucre: s => `<b>${esc(s.alici_adresi)}</b><div class="kucuk muted">${esc(s.konu)}</div>` },
      { baslik: 'Vade', hucre: s => fmtTarih(s.planlanan_vade) }, { baslik: 'Durum', hucre: s => `${chip('eposta_durumu', s.durum)}${s.hata_mesaji ? `<div class="kucuk" style="color:var(--kirmizi)">${esc(s.hata_mesaji)}</div>` : ''}` },
      { baslik: 'Deneme', sinif: 'sag num', alan: 'deneme_sayisi' }, { baslik: 'Gönderim', hucre: s => fmtZaman(s.gonderim_zamani) || '<span class="faint">—</span>' }] });
  $('#planla')?.addEventListener('click', async () => { try { const n = await rpc('sp_hatirlatma_planla', {}); toast(n ? `${n} e-posta kuyruğa alındı.` : 'Eklenecek yeni hatırlatma yok.', n ? 'basari' : ''); if (n) location.reload(); } catch (e) { toast(e.message, 'hata'); } });
}
