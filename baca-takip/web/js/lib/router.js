// Hash tabanlı yönlendirici. Rota: '/bina/:id' biçimi; sayfa modülleri ihtiyaç anında yüklenir.
export const ROTALAR = [
  { yol: '/panel',            modul: 'panel' },
  { yol: '/binalar',          modul: 'binalar' },
  { yol: '/bina/:id',         modul: 'bina_detay' },
  { yol: '/bacalar',          modul: 'bacalar' },
  { yol: '/baca/:id',         modul: 'baca_detay' },
  { yol: '/kontroller',       modul: 'kontroller' },
  { yol: '/kontrol/yeni',     modul: 'kontrol_yeni', roller: ['MUAYENE_MUHENDISI', 'ONAY_MUHENDISI'] },
  { yol: '/kontrol/:id',      modul: 'kontrol_form' },
  { yol: '/rapor/:id',        modul: 'rapor_onizleme' },
  { yol: '/arsiv',            modul: 'arsiv' },
  { yol: '/hatirlatma',       modul: 'hatirlatma' },
  { yol: '/istatistik',       modul: 'istatistik' },
  { yol: '/aktarim',          modul: 'aktarim', roller: ['YONETICI', 'BURO'] },
  { yol: '/firmalar',         modul: 'firmalar' },
  { yol: '/kullanicilar',     modul: 'kullanicilar', roller: ['YONETICI'] },
  { yol: '/tanimlar',         modul: 'tanimlar', roller: ['YONETICI'] },
  { yol: '/gunluk',           modul: 'gunluk', roller: ['YONETICI'] },
  { yol: '/vt-nesneleri',     modul: 'vt_nesneleri', roller: ['YONETICI'] },
  { yol: '/eposta',           modul: 'eposta', roller: ['YONETICI', 'BURO'] },
  { yol: '/taslaklar',        modul: 'taslaklar', roller: ['MUAYENE_MUHENDISI', 'ONAY_MUHENDISI'] },
];

function eslestir(yol) {
  const parcalar = yol.split('/').filter(Boolean);
  for (const r of ROTALAR) {
    const rp = r.yol.split('/').filter(Boolean);
    if (rp.length !== parcalar.length) continue;
    const prm = {}; let ok = true;
    rp.forEach((p, i) => { if (p.startsWith(':')) prm[p.slice(1)] = decodeURIComponent(parcalar[i]); else if (p !== parcalar[i]) ok = false; });
    if (ok) return { rota: r, prm };
  }
  return null;
}

export function mevcutKonum() {
  const ham = location.hash.replace(/^#/, '') || '/';
  const [yol, sorgu = ''] = ham.split('?');
  return { yol, sorgu: new URLSearchParams(sorgu), ham };
}
export const git = (yol, degistir = false) => { if (degistir) location.replace('#' + yol); else location.hash = yol; };

export async function yonlendir(ctx) {
  const { yol, sorgu } = mevcutKonum();
  const e = eslestir(yol);
  if (!e) return { bulunamadi: true, yol };
  if (e.rota.roller && !e.rota.roller.includes(ctx.kullanici.rol)) return { yetkisiz: true };
  const mod = await import(`../pages/${e.rota.modul}.js`);
  return { mod, prm: e.prm, sorgu, rota: e.rota, yol };
}
