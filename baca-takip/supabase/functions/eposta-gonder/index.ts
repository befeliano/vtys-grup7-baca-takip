// Supabase Edge Function: bekleyen hatırlatma e-postalarını gönderir.
// Zamanlama: Supabase > Integrations > Cron (veya pg_cron + pg_net) ile günde bir kez bu fonksiyonu çağırın.
// Ortam değişkenleri (supabase secrets set ...):
//   EPOSTA_SAGLAYICI = brevo | mailtrap      (demo/test için mailtrap: mesajlar gerçek kişiye gitmez, kutuda görülür)
//   BREVO_API_KEY    = ...                   (brevo seçiliyse)
//   MAILTRAP_TOKEN   = ...                   (mailtrap seçiliyse)
//   GONDEREN_EPOSTA  = ornek@alanadiniz.com  GONDEREN_AD = Adil Muayene
// SUPABASE_URL ve SUPABASE_SERVICE_ROLE_KEY Supabase tarafından otomatik verilir.
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.119.0';

const sb = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: { persistSession: false } });
const SAGLAYICI = Deno.env.get('EPOSTA_SAGLAYICI') ?? 'mailtrap';
const GONDEREN = { email: Deno.env.get('GONDEREN_EPOSTA') ?? 'noreply@example.com', name: Deno.env.get('GONDEREN_AD') ?? 'Adil Muayene' };
const AZAMI_DENEME = 3;

async function gonder(alici: string, konu: string, metin: string) {
  if (SAGLAYICI === 'brevo') {
    const r = await fetch('https://api.brevo.com/v3/smtp/email', {
      method: 'POST', headers: { 'api-key': Deno.env.get('BREVO_API_KEY')!, 'content-type': 'application/json' },
      body: JSON.stringify({ sender: GONDEREN, to: [{ email: alici }], subject: konu, textContent: metin }),
    });
    if (!r.ok) throw new Error(`Brevo ${r.status}: ${await r.text()}`);
  } else {
    const r = await fetch('https://send.api.mailtrap.io/api/send', {
      method: 'POST', headers: { Authorization: `Bearer ${Deno.env.get('MAILTRAP_TOKEN')}`, 'content-type': 'application/json' },
      body: JSON.stringify({ from: GONDEREN, to: [{ email: alici }], subject: konu, text: metin }),
    });
    if (!r.ok) throw new Error(`Mailtrap ${r.status}: ${await r.text()}`);
  }
}

Deno.serve(async () => {
  // 1) yaklaşan vadeler için kuyruk kayıtlarını oluştur (aynı baca+vade için tekrar eklenmez)
  const planli = await sb.rpc('sp_hatirlatma_planla', {});
  // 2) bekleyenleri ve hata alıp hakkı kalanları gönder
  const { data: kuyruk, error } = await sb.from('eposta_kaydi').select('*')
    .in('durum', ['BEKLIYOR', 'HATA']).lt('deneme_sayisi', AZAMI_DENEME).order('eposta_id').limit(100);
  if (error) return new Response(JSON.stringify({ hata: error.message }), { status: 500 });
  let gonderilen = 0, hatali = 0;
  for (const k of kuyruk ?? []) {
    // satırı sahiplen: deneme sayısı yalnız okuduğumuz değerdeyse artar; aynı anda çalışan ikinci çağrı bu satırı atlar
    // (aynı e-postanın iki kez gitmesini önler)
    const { data: alindi } = await sb.from('eposta_kaydi').update({ deneme_sayisi: k.deneme_sayisi + 1 })
      .eq('eposta_id', k.eposta_id).eq('deneme_sayisi', k.deneme_sayisi).in('durum', ['BEKLIYOR', 'HATA']).select('eposta_id');
    if (!alindi?.length) continue;
    try {
      await gonder(k.alici_adresi, k.konu,
        `Merhaba,\n\n${k.konu}\nPeriyodik kontrol vadesi: ${k.planlanan_vade}\n\n` +
        `Müşteriyle randevu planlamak için Baca Takip > Periyodik takvim ekranını kullanabilirsiniz.\n\nBaca Takip (otomatik bildirim)`);
      await sb.from('eposta_kaydi').update({ durum: 'GONDERILDI', gonderim_zamani: new Date().toISOString(), hata_mesaji: null }).eq('eposta_id', k.eposta_id);
      gonderilen++;
    } catch (e) {
      await sb.from('eposta_kaydi').update({ durum: 'HATA', hata_mesaji: String(e.message).slice(0, 500) }).eq('eposta_id', k.eposta_id);
      hatali++;
    }
  }
  return new Response(JSON.stringify({ yeni_kuyruk: planli.data ?? 0, gonderilen, hatali }), { headers: { 'content-type': 'application/json' } });
});
