// Service worker: uygulama kabuÄŸunu Ã¶nbelleÄŸe alÄ±r (Ã§evrimdÄ±ÅŸÄ± aÃ§Ä±lÄ±ÅŸ). Veri Ã§aÄŸrÄ±larÄ± (Supabase) Ã¶nbelleÄŸe alÄ±nmaz.
const SURUM = 'baca-takip-v10';
const KABUK = ['./', 'index.html', 'config.js', 'manifest.webmanifest', 'css/app.css', 'assets/adil-amblem.png', 'assets/favicon.png', 'assets/adil-logo.png',
  'assets/fonts/onest-latin.woff2', 'assets/fonts/onest-latin-ext.woff2',
  'vendor/supabase.js', 'vendor/xlsx.full.min.js', 'vendor/qrcode.js',
  'js/main.js', 'js/data/api.js', 'js/data/client.js', 'js/data/demo.js', 'js/lib/liste.js', 'js/lib/offline.js', 'js/lib/ortak.js', 'js/lib/router.js', 'js/lib/ui.js', 'js/lib/xlsx-io.js', 'js/lib/adres.js', 'js/lib/word-oku.js', 'js/pages/aktarim.js', 'js/pages/arsiv.js', 'js/pages/bacalar.js', 'js/pages/baca_detay.js', 'js/pages/binalar.js', 'js/pages/bina_detay.js', 'js/pages/dogrula.js', 'js/pages/eposta.js', 'js/pages/firmalar.js', 'js/pages/giris.js', 'js/pages/gunluk.js', 'js/pages/hatirlatma.js', 'js/pages/istatistik.js', 'js/pages/kontroller.js', 'js/pages/kontrol_form.js', 'js/pages/kontrol_yeni.js', 'js/pages/kullanicilar.js', 'js/pages/panel.js', 'js/pages/rapor_onizleme.js', 'js/pages/tanimlar.js', 'js/pages/taslaklar.js', 'js/pages/vt_nesneleri.js', 'assets/icon-192.png'];

self.addEventListener('install', e => {
  e.waitUntil(caches.open(SURUM).then(c => c.addAll(KABUK).catch(() => {})).then(() => self.skipWaiting()));
});
self.addEventListener('activate', e => {
  e.waitUntil(caches.keys().then(k => Promise.all(k.filter(x => x !== SURUM).map(x => caches.delete(x)))).then(() => self.clients.claim()));
});
self.addEventListener('fetch', e => {
  const u = new URL(e.request.url);
  if (e.request.method !== 'GET' || u.origin !== location.origin) return;           // Supabase vb. dÄ±ÅŸ Ã§aÄŸrÄ±lara dokunma
  if (u.pathname.startsWith('/demo-sql/')) return;
  // aÄŸ Ã¶ncelikli (gÃ¼ncel sÃ¼rÃ¼m), aÄŸ yoksa Ã¶nbellek; baÅŸarÄ±lÄ± yanÄ±tlar Ã¶nbelleÄŸe yazÄ±lÄ±r
  // navigate isteÄŸi RequestInit ile yeniden kurulamaz; diÄŸerleri HTTP Ã¶nbelleÄŸi atlanarak (no-cache) sorulur
  e.respondWith(fetch(e.request.mode === 'navigate' ? e.request : new Request(e.request, { cache: 'no-cache' })).then(r => {
    if (r.ok && r.type === 'basic') { const kopya = r.clone(); caches.open(SURUM).then(c => c.put(e.request, kopya)); }
    return r;
  }).catch(() => caches.match(e.request).then(r => r || (e.request.mode === 'navigate' ? caches.match('index.html') : Response.error()))));
});
