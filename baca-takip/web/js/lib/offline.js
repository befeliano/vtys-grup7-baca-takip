// Çevrimdışı kontrol taslakları: IndexedDB kuyruğu + bağlantı gelince otomatik eşitleme (PWA).
import { rpc, ag_hatasi_mi } from '../data/api.js';
import { toast } from './ui.js';

const DB_AD = 'baca-takip-offline', DEPO = 'taslaklar';
function ac() {
  return new Promise((res, rej) => {
    const r = indexedDB.open(DB_AD, 1);
    r.onupgradeneeded = () => r.result.createObjectStore(DEPO, { keyPath: 'istemci_kimligi' });
    r.onsuccess = () => res(r.result); r.onerror = () => rej(r.error);
  });
}
async function islem(mod, fn) {
  const db = await ac();
  return new Promise((res, rej) => {
    const t = db.transaction(DEPO, mod); const s = t.objectStore(DEPO); const r = fn(s);
    t.oncomplete = () => { db.close(); res(r?.result); }; t.onerror = () => { db.close(); rej(t.error); };
  });
}
export const kaydet = (kayit) => islem('readwrite', s => s.put({ durum: 'BEKLIYOR', deneme: 0, olusturma: new Date().toISOString(), ...kayit }));
export const liste = () => islem('readonly', s => s.getAll()).then(l => (l || []).sort((a, b) => a.olusturma.localeCompare(b.olusturma)));
export const sil = id => islem('readwrite', s => s.delete(id));
export const getir = id => islem('readonly', s => s.get(id));
export async function bekleyenSayisi() { try { return (await liste()).filter(k => k.durum !== 'CAKISMA').length + (await liste()).filter(k => k.durum === 'CAKISMA').length; } catch { return 0; } }

let calisiyor = false;
/** Bekleyen taslakları sunucuya gönderir. Ağ yoksa sessizce durur. */
export async function senkronla(durum) {
  if (calisiyor || !navigator.onLine || !durum.kullanici) return { gonderilen: 0 };
  calisiyor = true;
  let tamam = 0, sorun = 0;
  try {
    for (const k of await liste()) {
      if (k.durum === 'CAKISMA') continue;
      try {
        const s = await rpc('sp_taslak_esitle', { p_payload: k.payload, p_cihaz: (navigator.userAgent.match(/\(([^)]+)\)/) || [, 'tarayıcı'])[1].slice(0, 90), p_istemci_zamani: k.olusturma });
        if (s.sonuc === 'BASARILI') { await sil(k.istemci_kimligi); tamam++; }
        else if (s.sonuc === 'CAKISMA') { await kaydet({ ...k, durum: 'CAKISMA', mesaj: s.mesaj, sunucu_surumu: s.sunucu_surumu }); sorun++; }
        else { await kaydet({ ...k, durum: 'HATA', mesaj: s.mesaj, deneme: (k.deneme || 0) + 1 }); sorun++; }
      } catch (e) {
        if (ag_hatasi_mi(e)) break;
        await kaydet({ ...k, durum: 'HATA', mesaj: e.message, deneme: (k.deneme || 0) + 1 }); sorun++;
      }
    }
  } finally { calisiyor = false; }
  if (tamam) toast(`${tamam} çevrimdışı taslak sunucuya gönderildi.`, 'basari');
  if (sorun) toast(`${sorun} taslak gönderilemedi; "Çevrimdışı taslaklar" sayfasına bakın.`, 'uyari');
  return { gonderilen: tamam, sorun };
}
