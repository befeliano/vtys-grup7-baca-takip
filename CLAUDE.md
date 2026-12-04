# VTYS Proje — Grup 7 (Baca Takip ve Kontrol Sistemi)

ESOGÜ Veri Tabanı Yönetim Sistemleri, A şubesi, Grup 7. Müşteri: Adil Muayene Kontrol ve Eğitim Hizmetleri.
Ekip: Mustafa Erdem SOLMAZ (koordinatör, iş analizi), Burak Efe ŞAHİN (front-end), Eren KARAGÜL (back-end),
Kıvanç Erdem ARSLAN (entegrasyon).

## Klasörler
- `baca-takip/` — uygulama (Supabase PostgreSQL migrasyonları + vanilla JS PWA). Ayrıntı: `baca-takip/README.md`.
- `baca-takip/docs/rapor/` — rapor v3.1'in 6–10. bölüm metinleri (md) ve görselleri; `docs/er/` E/R diyagramları;
  `docs/final/` final sunumu hazırlığı.
- `baca-takip/tools/word_xlsx/` — eski Word raporlarını aktarım Excel'ine çeviren Python betiği (Kıvanç).
- Kökteki `grp_A_7_*` dosyaları — teslim edilen rapor ve sunum sürümleri.
- `.claude/agents/` — raporu ve uygulamayı birlikte düzenleyen Claude alt ajan tanımları.

## Komutlar (baca-takip içinde)
- `npm install && npm run build` — kütüphaneleri `web/vendor`'a, SQL'i `web/demo-sql`'e kopyalar.
- `npm start` — http://localhost:5173 (demo: `?demo=ayse.demir`).
- `npm test` — PGlite veri tabanı testleri; `npm run e2e` — Edge ile uçtan uca senaryo (`npm start` açıkken).
- Rapor: `node tools/rapor/docx_parca.mjs` → `powershell -File tools\rapor\rapor31.ps1` (Word gerekir; v3.0'dan v3.1 üretir).
- E/R: `node tools/er/sema.mjs && node tools/er/ciz.mjs`.

## Kurallar
- Adlar Türkçe ve `snake_case`. Hiçbir tabloda DELETE yok; onaylı kayıt değişmez (revizyon).
- Rol yetkileri raporun Tablo 5.17 (VG-99) matrisine göre: yönetici kontrol/raporu yalnız okur, onayı yalnız onay
  mühendisi, arşiv aktarımını yalnız büro yapar.
- Arayüz: lacivert sol menü, krem/beyaz yazı, 3–4 px köşe yarıçapı (yuvarlak buton yok).
- Gerçek müşteri belgeleri (RPR*.docx, e-imzalı PDF'ler) ve parola/anahtar hiçbir zaman depoya girmez.
- Rapor metni dürüst olmalı: canlı ortamda denenmemiş özellik "doğrulandı" diye yazılmaz.
