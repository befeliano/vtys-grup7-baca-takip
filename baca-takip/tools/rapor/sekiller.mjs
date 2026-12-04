// Rapor için mimari ve yaşam döngüsü şekilleri: docs/rapor/sekil_mimari.png, sekil_yasam.png
import { writeFileSync, mkdirSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { tarayici } from '../cdp.mjs';

const kok = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const cikti = join(kok, 'docs/rapor'); mkdirSync(cikti, { recursive: true });
const font = pathToFileURL(join(kok, 'web/assets/fonts')).href;

// kutu: [id, x, y, w, h, başlık, satırlar[], tema]
const TEMA = { mavi: ['#3B5A82', '#E4EBF4'], yesil: ['#1E5E5A', '#E2EEEB'], turuncu: ['#C2551F', '#FBE8DC'], mor: ['#7B4F7D', '#F1E7F1'], gri: ['#6F757E', '#ECECEA'], zeytin: ['#687A2B', '#EDF0DD'] };
const MIMARI = {
  w: 1900, h: 1040,
  gruplar: [[20, 20, 520, 1000, 'İstemci (tarayıcı / telefon, PWA)'], [600, 20, 1280, 700, 'Supabase (barındırılan arka uç)'], [600, 750, 1280, 270, 'Dış servisler ve işletim']],
  kutular: [
    ['ui', 50, 80, 460, 180, 'Arayüz (HTML · CSS · JS modülleri)', ['22 ekran, hash yönlendirme, role göre menü', 'Form doğrulama + sunucu hata kodu çevirisi', 'SheetJS: XLSX/CSV içe-dışa aktarım', 'QR kodlu A4 rapor, Yazdır → PDF'], 'mavi'],
    ['sb', 50, 300, 460, 170, 'supabase-js istemcisi', ['Oturum (JWT) saklama ve yenileme', 'from(...) tablo/görünüm, rpc(...) yordam', 'storage: ek dosya yükleme'], 'mavi'],
    ['sw', 50, 510, 460, 110, 'Service Worker', ['Uygulama kabuğu önbelleği', 'Bağlantı yokken uygulama açılır'], 'gri'],
    ['idb', 50, 660, 460, 150, 'IndexedDB — çevrimdışı kuyruk', ['Kaydedilen kontrol + istemci_kimligi (uuid)', 'Bağlantı gelince sp_taslak_esitle', 'Çakışma: surum karşılaştırması'], 'gri'],
    ['pub', 50, 860, 460, 130, 'Herkese açık doğrulama', ['QR → #/dogrula/KOD (oturumsuz)', 'PostgREST üzerinden anon rolle fn_rapor_dogrula', 'Kişisel veri döndürmez'], 'zeytin'],
    ['auth', 640, 80, 360, 170, 'Supabase Auth', ['Google OAuth 2.0 ile giriş', 'JWT üretir (sub = kullanıcı uuid)', 'auth.users → kullanici (BEKLIYOR)'], 'yesil'],
    ['rest', 640, 300, 360, 170, 'PostgREST (otomatik REST API)', ['Tablo / görünüm okuma-yazma', 'rpc: saklı yordam çağrısı', 'JWT → rol: authenticated / anon'], 'yesil'],
    ['stor', 640, 520, 360, 170, 'Storage — ek-dosyalar', ['PDF / fotoğraf, en çok 20 MB', 'Okuma/yükleme kuralları fn_aktif_mi', 'Meta veri: ek_dosya tablosu'], 'yesil'],
    ['pg', 1060, 80, 790, 390, 'PostgreSQL 17', [
      '31 tablo · 44 yabancı anahtar · 32 ENUM tipi',
      '95 dizin (B-tree, kısmi benzersiz, pg_trgm GIN)',
      '53 tetikleyici: normalizasyon, süreç sırası, onaylı kayıt kilidi,',
      '   sürüm denetimi, sonuç türetme, işlem günlüğü',
      '45 fonksiyon / saklı yordam + 20 tetikleyici fonksiyonu',
      '   sp_kontrol_kaydet · sp_rapor_olustur · sp_raporu_onayla',
      '   sp_revizyon_ac · sp_arsiv_satiri_aktar · fn_benzer_bina_bul',
      '7 görünüm (security_invoker) · hata kodları VT001–VT014',
      'Onayda veri_goruntusu (JSONB) değişmez kopya'], 'turuncu'],
    ['rls', 1060, 520, 790, 170, 'Yetki modeli (RLS · 63 politika)', ['anon: yalnız fn_rapor_dogrula   ·   service_role: Edge Function, yedek',
      'authenticated: kullanici.durum = AKTIF ve role göre okuma/yazma', 'Hiçbir rolde DELETE yok: aktif_mi / IPTAL / GECERSIZ ile kapatılır'], 'turuncu'],
    ['cf', 640, 800, 330, 190, 'Cloudflare Pages', ['web/ klasörünü HTTPS ile sunar', 'Derleme adımı yok (statik)', 'Ücretsiz katman'], 'gri'],
    ['edge', 1000, 800, 290, 190, 'Edge Function + Cron', ['eposta-gonder (günde bir)', 'sp_hatirlatma_planla', 'eposta_kaydi durumunu yazar'], 'mor'],
    ['mail', 1320, 800, 250, 190, 'Brevo / Mailtrap', ['Hatırlatma e-postası', 'Mailtrap: test kutusu'], 'mor'],
    ['gh', 1600, 800, 250, 190, 'GitHub Actions', ['Günlük pg_dump, gpg AES-256', '30 gün saklama (NFR-12)', 'Aylık geri yükleme (NFR-13)'], 'gri'],
  ],
  oklar: [
    ['sb', 'auth', 'yatay', 'giriş / JWT', 575], ['sb', 'rest', 'yatay', 'HTTPS + JWT'], ['sb', 'stor', 'yatay', 'dosya', 575],
    ['auth', 'pg', 'yatay', 'tetikleyici'], ['rest', 'pg', 'yatay', 'SQL'], ['stor', 'rls', 'yatay', 'politika'],
    ['cf', null, 'ozel', 'statik dosyalar', 'M640,895 H540'], ['edge', 'rls', 'yukari', 'service_role'], ['edge', 'mail', 'yatay', 'API'], ['gh', 'rls', 'yukari', 'pg_dump'],
  ],
};
const YASAM = {
  w: 1900, h: 760,
  gruplar: [[20, 20, 1860, 230, 'Yeni baca süreci (tetikleyici tg_kontrol_denetim zorlar · VT001)'], [20, 280, 1860, 460, 'Kontrol ve rapor durumları']],
  kutular: [
    ['p', 60, 90, 300, 120, 'Proje kontrolü (RPR001)', ['Çekiş hesabı (EN 13384)', 'B-PR-yıl+sıra'], 'turuncu'],
    ['m', 440, 90, 300, 120, 'Montaj kontrolü (RPR002)', ['20 maddelik liste', 'B-M-…'], 'turuncu'],
    ['s', 820, 90, 300, 120, 'Sızdırmazlık testi (RPR004)', ['Ölçüm, kalibrasyon ≤ 365 gün', 'B-S-…; UYGUN ise baca MEVCUT'], 'turuncu'],
    ['pe', 1200, 90, 300, 120, 'Periyodik kontrol (RPR003)', ['Her 12 ayda bir (parametre)', 'B-PE-…'], 'turuncu'],
    ['h', 1580, 90, 270, 120, 'Hatırlatma', ['Vade − 30 gün', 'e-posta kuyruğu'], 'mor'],
    ['ka', 60, 360, 300, 150, 'Kontrol: ACIK', ['sp_kontrol_kaydet', 'Muayene / Onay mühendisi düzenler', 'çevrimdışı: sp_taslak_esitle'], 'mavi'],
    ['rt', 460, 360, 300, 150, 'Rapor: TASLAK', ['sp_rapor_olustur', 'eksik veri → VT011', 'sonuç ölçümden türetilir'], 'mavi'],
    ['ro', 860, 360, 300, 150, 'Rapor: ONAYLANDI', ['sp_raporu_onayla', 'Onay mühendisi, hazırlayan ≠ onaylayan', 'veri_goruntusu (JSONB)'], 'yesil'],
    ['kt', 860, 570, 300, 130, 'Kontrol: TAMAMLANDI', ['Kontrol ve ayrıntılar kilitli', 'değişiklik → VT004'], 'yesil'],
    ['rv', 1260, 360, 300, 150, 'Revizyon: TASLAK', ['sp_revizyon_ac (gerekçe zorunlu)', 'Aynı numara, revizyon_no + 1', 'yeni kontrol kopyası (ACIK)'], 'mor'],
    ['rg', 1600, 570, 250, 130, 'Eski rapor: GECERSIZ', ['Yeni sürüm onaylanınca', 'doğrulamada "değiştirildi"'], 'gri'],
    ['ki', 60, 570, 300, 130, 'Kontrol: IPTAL', ['sp_kontrol_iptal (gerekçe)', 'taslak rapor → GECERSIZ'], 'gri'],
  ],
  oklar: [
    ['p', 'm', 'yatay', 'onaylı proje'], ['m', 's', 'yatay', 'onaylı montaj'], ['s', 'pe', 'yatay', '12 ay sonra'], ['pe', 'h', 'yatay', ''],
    ['ka', 'rt', 'yatay', 'rapor üret'], ['rt', 'ro', 'yatay', 'onayla'], ['ro', 'kt', 'asagi', 'aynı işlemde'], ['ro', 'rv', 'yatay', 'revizyon aç'],
    ['rv', 'rg', 'asagi', 'onaylanınca eskisi'], ['ka', 'ki', 'asagi', 'iptal'],
  ],
};

function sahneHtml(s) {
  const K = Object.fromEntries(s.kutular.map(k => [k[0], k]));
  const kutu = ([id, x, y, w, h, b, satir, tm]) => `<div class="k" style="left:${x}px;top:${y}px;width:${w}px;height:${h}px;--r:${TEMA[tm][0]};--s:${TEMA[tm][1]}"><b>${b}</b>${satir.map(t => `<div>${t.replace(/^ +/, m => '&nbsp;'.repeat(m.length * 2))}</div>`).join('')}</div>`;
  const grup = ([x, y, w, h, b]) => `<div class="g" style="left:${x}px;top:${y}px;width:${w}px;height:${h}px"><span>${b}</span></div>`;
  let svg = '';
  for (const [a, b, tur, et, ek] of s.oklar) {
    if (tur === 'ozel') { svg += `<path d="${ek}" fill="none" stroke="#5E6774" stroke-width="2" marker-end="url(#uc)"/>`; const m = ek.match(/M(\d+),(\d+) H(\d+)/); svg += `<text x="${(+m[1] + +m[3]) / 2}" y="${+m[2] - 8}" text-anchor="middle" class="et">${et}</text>`; continue; }
    const [, ax, ay, aw, ah] = K[a], [, bx, by, bw, bh] = K[b];
    let x1, y1, x2, y2, d;
    if (tur === 'yatay') { y1 = Math.max(ay, by) + Math.min(ay + ah, by + bh) - Math.max(ay, by); y1 = (Math.max(ay, by) + Math.min(ay + ah, by + bh)) / 2;
      if (Math.min(ay + ah, by + bh) - Math.max(ay, by) < 20) { y1 = ay + ah / 2; y2 = by + bh / 2; } else y2 = y1;
      if (ax < bx) { x1 = ax + aw; x2 = bx; } else { x1 = ax; x2 = bx + bw; }
      const mx = ek ?? (x1 + x2) / 2; d = y1 === y2 ? `M${x1},${y1} H${x2}` : `M${x1},${y1} H${mx} V${y2} H${x2}`; if (ek) { x1 = mx; y1 = y2; } }
    else if (tur === 'asagi') { x1 = ax + aw / 2; x2 = bx + bw / 2; y1 = ay + ah; y2 = by; d = `M${x1},${y1} V${(y1 + y2) / 2} H${x2} V${y2}`; }
    else if (tur === 'yukari') { x1 = ax + aw / 2; x2 = Math.min(Math.max(x1, bx + 30), bx + bw - 30); y1 = ay; y2 = by + bh; d = `M${x1},${y1} V${(y1 + y2) / 2 + 6} H${x2} V${y2}`; }
    else { x1 = ax + aw / 2; y1 = ay + ah; x2 = bx + bw / 2; y2 = by; d = `M${x1},${y1} V${y2}`; }       // 'sol': aynı sütunda alt alta
    svg += `<path d="${d}" fill="none" stroke="#5E6774" stroke-width="2" marker-end="url(#uc)"/>`;
    if (et) { const lx = tur === 'yatay' ? (x1 + x2) / 2 : x2 + 8, ly = tur === 'yatay' ? Math.min(y1, y2) - 8 : (y1 + y2) / 2 - 4;
      svg += `<text x="${lx}" y="${ly}" text-anchor="${tur === 'yatay' ? 'middle' : 'start'}" class="et">${et}</text>`; }
  }
  return `<div class="sahne" style="width:${s.w}px;height:${s.h}px">${s.gruplar.map(grup).join('')}
    <svg width="${s.w}" height="${s.h}"><defs><marker id="uc" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="8" markerHeight="8" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="#5E6774"/></marker></defs>${svg}</svg>
    ${s.kutular.map(kutu).join('')}</div>`;
}
const html = `<!doctype html><html><head><meta charset="utf-8"><style>
@font-face{font-family:Onest;src:url(${font}/onest-latin-ext.woff2) format("woff2");unicode-range:U+0100-02BA,U+1E00-1E9F}
@font-face{font-family:Onest;src:url(${font}/onest-latin.woff2) format("woff2");unicode-range:U+0000-00FF,U+0131,U+2000-206F,U+2190-21FF,U+2212}
body{margin:0;background:#fff;font:15px/1.35 Onest,sans-serif;color:#1B2430}
.sahne{position:relative;background:#FAF7F2;margin-bottom:30px}.sahne svg{position:absolute;left:0;top:0;z-index:1}
.g{position:absolute;border:1.5px dashed #CFC5B4;border-radius:16px}.g span{position:absolute;left:16px;top:-12px;background:#FAF7F2;padding:0 8px;color:#5E6774;font-weight:600;font-size:15px}
.k{position:absolute;box-sizing:border-box;background:#fff;border:1.8px solid var(--r);border-radius:12px;padding:10px 14px;z-index:2;overflow:hidden}
.k b{display:block;color:var(--r);background:var(--s);margin:-10px -14px 8px;padding:8px 14px;font-size:16px;border-bottom:1.4px solid var(--r)}
.k div{color:#3c4654;font-size:14px;margin:2px 0}.et{font:600 13px Onest,sans-serif;fill:#5E6774;paint-order:stroke;stroke:#FAF7F2;stroke-width:5px}
</style></head><body><div id="m">${sahneHtml(MIMARI)}</div><div id="y">${sahneHtml(YASAM)}</div></body></html>`;
const yol = join(cikti, 'sekiller.html'); writeFileSync(yol, html);
const t = await tarayici({ genislik: 2000, yukseklik: 2000, port: 9341 });
try {
  await t.git(pathToFileURL(yol).href); await t.ev('document.fonts.ready.then(()=>1)');
  for (const [id, ad] of [['m', 'sekil_mimari'], ['y', 'sekil_yasam']]) {
    const r = await t.ev(`(()=>{const b=document.querySelector('#${id} .sahne').getBoundingClientRect();return {x:b.left,y:b.top+scrollY,w:b.width,h:b.height}})()`);
    await t.goruntu(join(cikti, ad + '.png'), { ...r, scale: 2 }); console.log('ok', ad);
  }
} finally { await t.kapat(); }
