// Yapılandırmaya göre gerçek Supabase istemcisini veya tarayıcı içi demo istemcisini üretir.
export async function istemciOlustur(cfg, ilerleme) {
  const gercek = cfg.mod === 'supabase' || (cfg.mod !== 'demo' && cfg.supabaseUrl && cfg.supabaseAnonKey);
  if (gercek) {
    if (!window.supabase) throw new Error('supabase-js yüklenemedi.');
    const ist = window.supabase.createClient(cfg.supabaseUrl, cfg.supabaseAnonKey, {
      auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true, flowType: 'pkce' },
    });
    ist.mod = 'supabase';
    return ist;
  }
  const { demoIstemciOlustur } = await import('./demo.js');
  return demoIstemciOlustur(ilerleme);
}
