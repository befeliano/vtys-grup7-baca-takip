// Uygulama yapılandırması. Supabase proje bilgileri girilirse gerçek modda, boş bırakılırsa tarayıcıda çalışan DEMO modunda açılır.
// anon anahtarı herkese açık olabilecek bir anahtardır; asıl güvenlik veritabanındaki satır düzeyi güvenlik (RLS) kurallarıdır.
window.APP_CONFIG = {
  supabaseUrl: '',          // örn. https://abcd1234.supabase.co
  supabaseAnonKey: '',      // Supabase > Project Settings > API > anon public
  firmaAdi: 'Adil Muayene Kontrol ve Eğitim Hizmetleri',
  // 'otomatik': url ve anahtar doluysa gerçek mod, değilse demo. 'demo' yazarak zorla demo açılabilir.
  mod: 'otomatik',
  // Raporlardaki QR kodunun işaret edeceği adres; boşsa uygulamanın kendi adresi kullanılır
  dogrulamaTabanUrl: 'https://adilmuayeneyonetim.com/'
};
