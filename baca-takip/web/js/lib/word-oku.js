// Word (.docx) geçmiş raporlarını doğrudan aktarım satırlarına çevirir.
// tools/word_xlsx (Python, python-docx) ayrıştırıcısının tarayıcıya taşınmış hâlidir: aynı etiketler, aynı kurallar,
// aynı alan adları ve aynı uyarı metinleri. Python aracını değiştirirseniz bu dosyayı da güncelleyin;
// supabase/tests/aktarim_word_docx.test.mjs iki ayrıştırıcının aynı çıktıyı verdiğini denetler.
//
// .docx bir zip arşividir; SheetJS'in CFB okuyucusu (XLSX.CFB) zip'i açar. XML, tarayıcıya ve Node'a bağımlı
// olmamak için küçük bir ayrıştırıcıyla okunur (DOMParser gerekmez; testler Node'da aynı kodu çalıştırır).

const W_NS = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
const R_NS = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const BELGE_ILISKI = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument';

// ===================================================================== zip + XML
const VARLIK = { lt: '<', gt: '>', amp: '&', quot: '"', apos: "'" };
const varlikCoz = s => s.indexOf('&') < 0 ? s : s.replace(/&(#[xX][0-9a-fA-F]+|#[0-9]+|[a-zA-Z]+);/g, (m, k) =>
  k[0] === '#' ? String.fromCodePoint(/x/i.test(k[1]) ? parseInt(k.slice(2), 16) : parseInt(k.slice(1), 10)) : (VARLIK[k] ?? m));

/** XML metnini { ad, att, cocuk[] } ağacına çevirir (metin düğümleri dize). Kök öğeyi döndürür. */
export function xmlAgac(metin) {
  const belge = { ad: '#belge', att: {}, cocuk: [] }; const yigin = [belge];
  const re = /<!--[\s\S]*?-->|<\?[\s\S]*?\?>|<!\[CDATA\[([\s\S]*?)\]\]>|<![^>]*>|<\/([^\s>]+)\s*>|<([^\s/>!?]+)((?:[^>"']|"[^"]*"|'[^']*')*?)(\/?)>|([^<]+)/g;
  const attRe = /([^\s=]+)\s*=\s*(?:"([^"]*)"|'([^']*)')/g;
  let m;
  while ((m = re.exec(metin))) {
    const ust = yigin[yigin.length - 1];
    if (m[1] != null) ust.cocuk.push(m[1]);
    else if (m[2]) { if (yigin.length > 1) yigin.pop(); }
    else if (m[3]) {
      const att = {}; let a; attRe.lastIndex = 0;
      while ((a = attRe.exec(m[4]))) att[a[1]] = varlikCoz(a[2] ?? a[3]);
      const d = { ad: m[3], att, cocuk: [] }; ust.cocuk.push(d);
      if (!m[5]) yigin.push(d);
    } else if (m[6] != null) ust.cocuk.push(varlikCoz(m[6]));
  }
  const kok = belge.cocuk.find(c => typeof c === 'object');
  if (!kok) throw new Error('XML okunamadı');
  return kok;
}

const ogeler = (el, ad) => el ? el.cocuk.filter(c => typeof c === 'object' && c.ad === ad) : [];
const ilk = (el, ad) => el ? el.cocuk.find(c => typeof c === 'object' && c.ad === ad) : undefined;

/** Parçanın kökündeki ad alanı bildirimlerinden w: ve r: öneklerini bulur (çoğu belgede "w" ve "r"). */
function adAlani(kok) {
  let w = 'w', r = 'r';
  for (const [k, v] of Object.entries(kok.att)) {
    if (v === W_NS) w = k === 'xmlns' ? '' : k.replace(/^xmlns:/, '');
    if (v === R_NS && k.startsWith('xmlns:')) r = k.slice(6);
  }
  return { w: l => (w ? w + ':' : '') + l, r: l => r + ':' + l };
}

/** .docx (zip) → { yol: Uint8Array }. X: SheetJS (window.XLSX ya da Node'da require('xlsx')). */
export function zipAc(veri, X = globalThis.XLSX) {
  if (!X?.CFB) throw new Error('SheetJS (XLSX.CFB) yüklenemedi.');
  const u8 = veri instanceof Uint8Array ? veri : new Uint8Array(veri);
  if (!(u8[0] === 0x50 && u8[1] === 0x4b)) {
    if (u8[0] === 0xd0 && u8[1] === 0xcf) throw new Error('Eski Word biçimi (.doc) okunamaz; dosyayı Word\'de .docx olarak kaydedin.');
    throw new Error('Dosya bir Word (.docx) belgesi değil.');
  }
  let cfb;
  try { cfb = X.CFB.read(u8, { type: 'array' }); } catch (e) { throw new Error('Word dosyası açılamadı: ' + e.message); }
  const dosyalar = {};
  cfb.FullPaths.forEach((p, i) => {
    const f = cfb.FileIndex[i];
    if (!f || f.type !== 2 || !f.content) return;
    dosyalar[p.replace(/^[^/]*\//, '')] = f.content instanceof Uint8Array ? f.content : new Uint8Array(f.content);
  });
  return dosyalar;
}

const utf8 = new TextDecoder('utf-8');

/** python-docx'in gördüğü yapı: gövde, bölümlerin varsayılan üst/alt bilgileri. */
function belgeAc(veri, X) {
  const dosyalar = zipAc(veri, X);
  const xml = yol => { const b = dosyalar[yol]; return b ? xmlAgac(utf8.decode(b)) : null; };
  // ana belge: _rels/.rels → officeDocument ilişkisi (çoğunlukla word/document.xml)
  let belgeYolu = 'word/document.xml';
  const kokIliski = xml('_rels/.rels');
  if (kokIliski) {
    const r = kokIliski.cocuk.find(c => typeof c === 'object' && c.att.Type === BELGE_ILISKI);
    if (r) belgeYolu = r.att.Target.replace(/^\//, '');
  }
  const belge = xml(belgeYolu);
  if (!belge) throw new Error('Word belgesinin gövdesi (word/document.xml) bulunamadı.');
  const klasor = belgeYolu.includes('/') ? belgeYolu.slice(0, belgeYolu.lastIndexOf('/') + 1) : '';
  const iliskiler = {};
  const rels = xml(klasor + '_rels/' + belgeYolu.slice(klasor.length) + '.rels');
  for (const r of rels ? rels.cocuk.filter(c => typeof c === 'object') : []) {
    const t = r.att.Target || '';
    iliskiler[r.att.Id] = t.startsWith('/') ? t.slice(1) : yolCoz(klasor + t);
  }
  const ns = adAlani(belge);
  const govde = ilk(belge, ns.w('body'));
  if (!govde) throw new Error('Word belgesinde gövde yok.');

  // bölümler: ./w:body/w:p/w:pPr/w:sectPr | ./w:body/w:sectPr (belge sırasıyla)
  const bolumler = [];
  for (const c of govde.cocuk) {
    if (typeof c !== 'object') continue;
    if (c.ad === ns.w('p')) { const s = ilk(ilk(c, ns.w('pPr')), ns.w('sectPr')); if (s) bolumler.push(s); }
    else if (c.ad === ns.w('sectPr')) bolumler.push(c);
  }
  // varsayılan üst/alt bilgi; bölümde yoksa öncekinden devralınır (python-docx: is_linked_to_previous)
  const parcalar = tur => {
    const sonuc = []; let onceki = null;
    for (const s of bolumler) {
      const ref = ogeler(s, ns.w(tur + 'Reference')).find(x => x.att[ns.w('type')] === 'default');
      const yol = ref && iliskiler[ref.att[ns.r('id')]];
      const parca = yol ? xml(yol) : null;
      const p = parca ? { kok: parca, ns: adAlani(parca) } : onceki;
      onceki = p; sonuc.push(p);
    }
    return sonuc;
  };
  return { govde: { kok: govde, ns }, ustBilgiler: parcalar('header'), altBilgiler: parcalar('footer') };
}
function yolCoz(yol) {
  const p = [];
  for (const s of yol.split('/')) { if (s === '..') p.pop(); else if (s && s !== '.') p.push(s); }
  return p.join('/');
}

// ---------- tablo / hücre / metin (python-docx ile aynı kurallar) ----------
function kosuMetni(r, w) {
  let s = '';
  for (const c of r.cocuk) {
    if (typeof c !== 'object') continue;
    if (c.ad === w('t')) s += c.cocuk.filter(x => typeof x === 'string').join('');
    else if (c.ad === w('tab') || c.ad === w('ptab')) s += '\t';
    else if (c.ad === w('cr')) s += '\n';
    else if (c.ad === w('br')) { const t = c.att[w('type')]; if (t == null || t === 'textWrapping') s += '\n'; }
    else if (c.ad === w('noBreakHyphen')) s += '-';
  }
  return s;
}
function paragrafMetni(p, w) {
  let s = '';
  for (const c of p.cocuk) {
    if (typeof c !== 'object') continue;
    if (c.ad === w('r')) s += kosuMetni(c, w);
    else if (c.ad === w('hyperlink')) for (const r of ogeler(c, w('r'))) s += kosuMetni(r, w);
  }
  return s;
}
const hucreMetni = (tc, w) => ogeler(tc, w('p')).map(p => paragrafMetni(p, w)).join('\n');
const tamSayiAtt = (el, w, ad, varsayilan) => { const v = ilk(el, w(ad))?.att[w('val')]; return v == null ? varsayilan : parseInt(v, 10); };
const gridSpan = (tc, w) => tamSayiAtt(ilk(tc, w('tcPr')), w, 'gridSpan', 1);
const gridBefore = (tr, w) => tamSayiAtt(ilk(tr, w('trPr')), w, 'gridBefore', 0);
function vMerge(tc, w) {
  const v = ilk(ilk(tc, w('tcPr')), w('vMerge'));
  return v ? (v.att[w('val')] ?? 'continue') : null;
}
// Dikey birleştirilmiş hücrenin devamı, üstteki satırdaki aynı ızgara konumundaki hücrenin içeriğini taşır.
function kokHucre(satirlar, i, tc, w) {
  if (vMerge(tc, w) !== 'continue') return tc;
  if (i === 0) throw new Error('no tr above topmost tr in w:tbl');
  const tr = satirlar[i];
  let ofset = gridBefore(tr, w);
  for (const t of ogeler(tr, w('tc'))) { if (t === tc) break; ofset += gridSpan(t, w); }
  const ust = satirlar[i - 1];
  let kalan = ofset - gridBefore(ust, w);
  for (const t of ogeler(ust, w('tc'))) {
    if (kalan < 0) break;
    if (kalan === 0) return kokHucre(satirlar, i - 1, t, w);
    kalan -= gridSpan(t, w);
  }
  throw new Error(`no \`tc\` element at grid_offset=${ofset}`);
}

const BOSLUK = '[\\t\\n\\v\\f\\r \\x1c-\\x1f\\x85\\xa0\\u1680\\u2000-\\u200a\\u2028\\u2029\\u202f\\u205f\\u3000]';
const kirpRe = new RegExp(`^${BOSLUK}+|${BOSLUK}+$`, 'g');
const kirp = s => s.replace(kirpRe, '');                       // Python str.strip()
const satirlaraBol = s => s.split(/\r\n|[\n\r\v\f\x1c\x1d\x1e\x85\u2028\u2029]/);   // Python str.splitlines()

/** Tablo → satırlar; her satır birleştirilmiş hücreleri tek sayan hücre metinleri (ortak.benzersiz_hucreler). */
function tabloSatirlari(tbl, w) {
  const satirlar = ogeler(tbl, w('tr'));
  return satirlar.map((tr, i) => {
    const metinler = []; let onceki = null;
    for (const tc of ogeler(tr, w('tc'))) {
      const kok = kokHucre(satirlar, i, tc, w);
      if (kok === onceki) continue;
      onceki = kok;
      metinler.push(kirp(hucreMetni(kok, w)));
    }
    return metinler;
  });
}
const tablolar = parca => parca ? ogeler(parca.kok, parca.ns.w('tbl')).map(t => tabloSatirlari(t, parca.ns.w)) : [];

// ===================================================================== ortak.py
const ONEK_TUR = [['B-PR-', 'Proje'], ['B-M-', 'Montaj'], ['B-PE-', 'Periyodik'], ['B-S-', 'Sızdırmazlık']];
const KOD_TUR = { RPR001: 'Proje', RPR002: 'Montaj', RPR003: 'Periyodik', RPR004: 'Sızdırmazlık' };

function raporTuruBelirle(raporNo, sablonKodu) {
  let onekten = null;
  if (raporNo) for (const [o, t] of ONEK_TUR) if (raporNo.startsWith(o)) { onekten = t; break; }
  const koddan = Object.hasOwn(KOD_TUR, sablonKodu ?? '') ? KOD_TUR[sablonKodu] : null;
  if (onekten && koddan && onekten !== koddan) return [onekten, `Rapor no öneki (${onekten}) ile şablon kodu (${sablonKodu} = ${koddan}) uyuşmuyor`];
  if (onekten) return [onekten, null];
  if (koddan) return [koddan, 'Rapor no öneki tanınmadı, tür şablon kodundan alındı'];
  return [null, 'Rapor türü belirlenemedi'];
}

function ustBilgiOku(b) {
  const bilgi = { rapor_no: null, sablon_kodu: null, rapor_tarihi: null, muayene_tarihi: null };
  const etiketler = { 'RAPOR NO': 'rapor_no', 'RAPOR TARİHİ': 'rapor_tarihi', 'MUAYENE TARİHİ': 'muayene_tarihi' };
  for (const parca of b.ustBilgiler) for (const tablo of tablolar(parca)) for (const hucreler of tablo) {
    hucreler.forEach((metin, i) => {
      if (Object.hasOwn(etiketler, metin) && i + 1 < hucreler.length) bilgi[etiketler[metin]] = hucreler[i + 1];
      if (/^RPR00[1-4]$/.test(metin)) bilgi.sablon_kodu = metin;
    });
  }
  return bilgi;
}

function imzaKutusundanAd(metin) {
  const satirlar = satirlaraBol(metin).map(kirp).filter(Boolean);
  for (let i = 0; i < satirlar.length; i++)
    if (satirlar[i].toLowerCase().startsWith('dijital olarak imzalayan') && i + 1 < satirlar.length) return satirlar[i + 1];
  return satirlar.length > 1 ? satirlar[1] : null;
}

function altBilgiOku(b) {
  const bilgi = { muayeneyi_yapan: null, onaylayan: null };
  for (const parca of b.altBilgiler) for (const tablo of tablolar(parca)) for (const hucreler of tablo) for (const metin of hucreler) {
    if (metin.startsWith('MUAYENEYİ GERÇEKLEŞTİREN')) bilgi.muayeneyi_yapan = imzaKutusundanAd(metin);
    else if (metin.startsWith('MUAYENEYİ ONAYLAYAN')) bilgi.onaylayan = imzaKutusundanAd(metin);
  }
  return bilgi;
}

const trBuyuk = s => s.replace(/i/g, 'İ').replace(/ı/g, 'I').toUpperCase();
const trKucuk = s => s.replace(/I/g, 'ı').replace(/İ/g, 'i').toLowerCase();
function etiketDuzelt(metin) {
  let s = trBuyuk(metin);
  s = s.replace(/\s+/g, ' ').trim();
  return s.replace(/\s*\/\s*/g, '/');
}
const bosMu = d => d == null || ['', '-'].includes(kirp(d));

function govdeSozlugu(tablolarListesi) {
  const sozluk = Object.create(null);
  for (const tablo of tablolarListesi) for (const hucreler of tablo) {
    if (hucreler.length < 2) continue;
    const etiket = etiketDuzelt(hucreler[0]);
    const degerler = hucreler.slice(1).map(h => bosMu(h) ? null : satirlaraBol(h).map(kirp).filter(Boolean).join(' / '));
    if (etiket && !(etiket in sozluk)) sozluk[etiket] = degerler;
  }
  return sozluk;
}
const sozlukDegerleri = (sozluk, etiket) => sozluk[etiketDuzelt(etiket)] ?? [];
const eksikEtiketler = (sozluk, etiketler) => etiketler.filter(e => !(etiketDuzelt(e) in sozluk)).map(e => `Etiket bulunamadı: '${e}'`);
function degerAl(sozluk, etiket, sira = 1) {
  const d = sozluk[etiketDuzelt(etiket)];
  if (!d || d.length < sira) return null;
  return d[sira - 1];
}

function ilIlceAyir(adres) {
  if (!adres) return [null, null];
  const m = /([A-ZÇĞİÖŞÜ]+)\s*\/\s*([A-ZÇĞİÖŞÜ]+)\s*$/.exec(adres);
  return m ? [m[2], m[1]] : [null, null];
}

function musteriOku(sozluk) {
  const uyarilar = [];
  const adres = degerAl(sozluk, 'UYGULAMA ADRESİ');
  const [il, ilce] = ilIlceAyir(adres);
  const e = 'TELEFON NUMARASI/ABONE NO/E-POSTA';
  const bilgi = { musteri_adi: degerAl(sozluk, 'UYGULAMANIN YAPILDIĞI FİRMA/ŞAHIS ADI'), adres, il, ilce,
    telefon: degerAl(sozluk, e, 1), tesisat_no: degerAl(sozluk, e, 2), eposta: degerAl(sozluk, e, 3) };
  if (bilgi.tesisat_no) bilgi.tesisat_no = bilgi.tesisat_no.replace(/^\s*T\.?\s*N\.?\s*:\s*/, '');
  if (!bilgi.musteri_adi) uyarilar.push('Müşteri adı bulunamadı');
  if (!adres) uyarilar.push('Uygulama adresi bulunamadı');
  else if (!il) uyarilar.push('Adresten il/ilçe ayrılamadı');
  return [bilgi, uyarilar];
}

function standartlarOku(sozluk) {
  const metin = degerAl(sozluk, 'İLGİLİ STANDARTLAR');
  if (!metin) return [[], ['İlgili standartlar bulunamadı']];
  return [metin.split(',').map(kirp).filter(Boolean), []];
}

const BOLUM_BASLIKLARI = new Set(['SONUÇ', 'NOTLAR', 'İLAVE BİLGİLER']);
function baslikMetniBul(tablolarListesi, baslik) {
  const aranan = etiketDuzelt(baslik);
  for (const satirlar of tablolarListesi) {
    for (let i = 0; i < satirlar.length; i++) {
      const hucreler = satirlar[i];
      if (etiketDuzelt(hucreler[0] ?? '') !== aranan) continue;
      for (const h of hucreler.slice(1)) if (!bosMu(h)) return h;
      for (const sonraki of satirlar.slice(i + 1)) {
        if (BOLUM_BASLIKLARI.has(etiketDuzelt(sonraki[0] ?? ''))) return null;
        for (const h of sonraki) if (!bosMu(h)) return h;
      }
    }
  }
  return null;
}

function standartTutarliligi(standartlar, sonucMetni) {
  if (!standartlar.length || !sonucMetni) return [];
  const metindekiler = sonucMetni.match(/TS(?: EN)? \d+(?:-\d+)?(?:\+A\d+)?/g) || [];
  const kok = s => kirp(s).replace(/\+A\d+$/, '');
  const listedekiler = Object.create(null); for (const s of standartlar) listedekiler[kok(s)] = s;
  const uyarilar = [];
  for (const m of [...new Set(metindekiler)]) {
    const l = listedekiler[kok(m)];
    if (l && l !== m) uyarilar.push(`Standart farklı yazılmış: listede '${l}', sonuç metninde '${m}'`);
  }
  return uyarilar;
}

const OLUMSUZ = ['uygun olmadığı', 'uygun değil', 'yeterli olmadığı', 'yetersiz', 'sağlamadığı'];
const OLUMLU = ['uygun olduğu', 'yeterli olduğu', 'sağladığı'];
function sonucYorumla(metin) {
  if (!metin) return [null, ['Sonuç metni bulunamadı']];
  const k = trKucuk(metin);
  const olumsuz = OLUMSUZ.some(i => k.includes(i)), olumlu = OLUMLU.some(i => k.includes(i));
  if (olumsuz && !olumlu) return ['UYGUN DEĞİL', []];
  if (olumlu && !olumsuz) return ['UYGUN', []];
  return [null, ['Sonuç cümlesinden UYGUN/UYGUN DEĞİL çıkarılamadı, elle kontrol edin']];
}

/** '154.4 kw', '90.000 kcal/h', '73,2 m3/h', '65°C' → [sayı, birim, uyarılar] (ortak.sayi_ayir ile aynı). */
export function sayiAyir(metin) {
  if (metin == null) return [null, null, []];
  metin = String(metin);
  if (bosMu(metin)) return [null, null, []];
  const m = /^\s*([0-9][0-9.,]*)\s*([^\s\d(),-][^\s(),]*)?\s*$/.exec(metin);
  if (!m) return [null, null, [`Sayı okunamadı, ham değer korunmalı: '${metin}'`]];
  let s = m[1]; const birim = m[2] ?? null; const uyarilar = [];
  if (s.includes(',') && !s.includes('.')) s = s.replace(/,/g, '.');
  else if (/^\d{1,3}(\.\d{3})+$/.test(s)) { uyarilar.push(`'${metin}' içindeki nokta binlik ayracı kabul edildi, kontrol edin`); s = s.replace(/\./g, ''); }
  else if (s.includes(',') || (s.match(/\./g) || []).length > 1) return [null, birim, [`Sayı biçimi anlaşılamadı: '${metin}'`]];
  const n = Number(s);
  if (!Number.isFinite(n)) return [null, birim, [`Sayı okunamadı: '${metin}'`]];
  return [n, birim, uyarilar];
}

const MADDE_SONUCLARI = { 'U': 'U', 'U.D': 'UD', 'U.D.': 'UD', 'UD': 'UD', 'NU': 'NU', 'N.U': 'NU', 'N.U.': 'NU' };
const maddeSonucuDuzelt = m => { if (bosMu(m)) return null; const k = trBuyuk(m).replace(/ /g, ''); return Object.hasOwn(MADDE_SONUCLARI, k) ? MADDE_SONUCLARI[k] : null; };

// ===================================================================== cihaz_hat.py
function ikiliSatir(sozluk, sol, sag) {
  const d = sozlukDegerleri(sozluk, sol);
  if (!d.length) return [null, null];
  const s = etiketDuzelt(sag);
  for (let i = 0; i < d.length; i++)
    if (d[i] && etiketDuzelt(d[i]) === s) return [i > 0 ? d[i - 1] : null, i + 1 < d.length ? d[i + 1] : null];
  return [d[0], null];
}
function sayiliAlan(bilgi, uyarilar, anahtar, metin) {
  const [sayi, birim, u] = sayiAyir(metin);
  bilgi[anahtar + '_ham'] = metin; bilgi[anahtar] = sayi; bilgi[anahtar + '_birim'] = birim;
  uyarilar.push(...u);
}
function hatOku(sozluk, bilgi, uyarilar, onEk, ad) {
  const e1 = `${ad} Üreticisi / Modeli/ Bölüm Sayısı`;
  bilgi[`${onEk}_uretici`] = degerAl(sozluk, e1, 1);
  bilgi[`${onEk}_model`] = degerAl(sozluk, e1, 2);
  bilgi[`${onEk}_bolum_sayisi`] = degerAl(sozluk, e1, 3);
  const e2 = `${ad} Çapı/ Etkili Yükseklik/ Toplam Uzunluk`;
  sayiliAlan(bilgi, uyarilar, `${onEk}_cap`, degerAl(sozluk, e2, 1));
  sayiliAlan(bilgi, uyarilar, `${onEk}_etkili_yukseklik`, degerAl(sozluk, e2, 2));
  sayiliAlan(bilgi, uyarilar, `${onEk}_toplam_uzunluk`, degerAl(sozluk, e2, 3));
  const e3 = `${ad} Direnç Unsurları/ Sistem Tanımı`;
  bilgi[`${onEk}_direnc_unsurlari`] = degerAl(sozluk, e3, 1);
  bilgi[`${onEk}_sistem_tanimi`] = degerAl(sozluk, e3, 2);
}
const CIHAZ_HAT_ETIKETLERI = [
  'Cihazın Markası/Modeli/Yakıt Türü', 'Cihazın Isıl Gücü/Atık Gaz Sıcaklığı/Cihaz Çıkış Çapı',
  'Yakıcı Cihaz İlave Bilgileri / Şaft Ölçüleri', 'Bacanın Bulunduğu Şehir / Rakım',
  'Yatay Hat Üreticisi / Modeli/ Bölüm Sayısı', 'Yatay Hat Çapı/ Etkili Yükseklik/ Toplam Uzunluk', 'Yatay Hat Direnç Unsurları/ Sistem Tanımı',
  'Dikey Hat Üreticisi / Modeli/ Bölüm Sayısı', 'Dikey Hat Çapı/ Etkili Yükseklik/ Toplam Uzunluk', 'Dikey Hat Direnç Unsurları/ Sistem Tanımı',
];
function yapiOku(sozluk, bilgi, uyarilar) {
  const [yakma, konum] = ikiliSatir(sozluk, 'BACANIN UYGULANDIĞI YAKMA TERTİBATININ TÜRÜ', 'BACA KONUMU');
  bilgi.yakma_tertibati = yakma ? kirp(yakma.replace(/TİPİ/g, '')) : null;
  bilgi.baca_konumu = konum;
  if (konum && konum.includes('/')) uyarilar.push(`Baca konumu birden fazla değer içeriyor: '${konum}'`);
  const [imalatci, montajci] = ikiliSatir(sozluk, 'BACA İMALATINI YAPAN FİRMA', 'BACA MONTAJINI YAPAN FİRMA');
  bilgi.imalatci_firma = imalatci; bilgi.montajci_firma = montajci;
  bilgi.ek_bilgiler = degerAl(sozluk, 'EK BİLGİLER');
}
function cihazVeHatOku(sozluk, bilgi, uyarilar) {
  let e = 'Cihazın Markası/Modeli/Yakıt Türü';
  bilgi.cihaz_marka = degerAl(sozluk, e, 1); bilgi.cihaz_model = degerAl(sozluk, e, 2); bilgi.yakit_turu = degerAl(sozluk, e, 3);
  e = 'Cihazın Isıl Gücü/Atık Gaz Sıcaklığı/Cihaz Çıkış Çapı';
  sayiliAlan(bilgi, uyarilar, 'isil_guc', degerAl(sozluk, e, 1));
  sayiliAlan(bilgi, uyarilar, 'atik_gaz_sicakligi', degerAl(sozluk, e, 2));
  sayiliAlan(bilgi, uyarilar, 'cikis_capi', degerAl(sozluk, e, 3));
  if (bilgi.isil_guc != null && !bilgi.isil_guc_birim) uyarilar.push('Isıl güç birimi yok (VG-75)');
  e = 'Cihaz Sayısı/ Cihazın Brülör Tipi /Cihaz Seri Numarası';
  if (!sozlukDegerleri(sozluk, e).length) e = 'Cihaz Sayısı/ Cihazın Brülör Tipi';
  bilgi.cihaz_sayisi = degerAl(sozluk, e, 1); bilgi.brulor_tipi = degerAl(sozluk, e, 2); bilgi.seri_no = degerAl(sozluk, e, 3);
  e = 'Yakıcı Cihaz İlave Bilgileri / Şaft Ölçüleri';
  bilgi.cihaz_ilave_bilgi = degerAl(sozluk, e, 1); bilgi.saft_olculeri = degerAl(sozluk, e, 2);
  e = 'Bacanın Bulunduğu Şehir / Rakım';
  bilgi.sehir = degerAl(sozluk, e, 1);
  sayiliAlan(bilgi, uyarilar, 'rakim', degerAl(sozluk, e, 2));
  hatOku(sozluk, bilgi, uyarilar, 'yatay', 'Yatay Hat');
  hatOku(sozluk, bilgi, uyarilar, 'dikey', 'Dikey Hat');
  bilgi.hat_ilave_bilgiler = degerAl(sozluk, 'İlave Bilgiler');
}

// ===================================================================== tip_montaj_periyodik.py
function mykAyir(metin) {
  if (bosMu(metin)) return [null, null];
  const i = metin.indexOf(' / ');
  if (i >= 0) return [kirp(metin.slice(0, i)), kirp(metin.slice(i + 3))];
  return [kirp(metin), null];
}
function kontrolListesiOku(tablolarListesi) {
  const montaj = []; let sizdirmazlik = null; let bolum = null;
  for (const tablo of tablolarListesi) for (const hucreler of tablo) {
    const baslik = etiketDuzelt(hucreler[0] ?? '');
    if (baslik === 'BACA MONTAJ UYGUNLUK KONTROLÜ') { bolum = 'montaj'; continue; }
    if (baslik === 'YAPILAN TESTLER VE ÖLÇÜMLER') { bolum = 'test'; continue; }
    if (hucreler.length < 2 || bolum == null) continue;
    const sonuc = maddeSonucuDuzelt(hucreler[hucreler.length - 1]);
    if (sonuc == null) continue;
    if (bolum === 'montaj') montaj.push(sonuc);
    else if (bolum === 'test' && baslik.includes('SIZDIRMAZLIK')) sizdirmazlik = sonuc;
  }
  const uyarilar = [];
  if (montaj.length !== 19) uyarilar.push(`Kontrol listesinde 19 yerine ${montaj.length} madde bulundu, sıralama kontrol edilmeli`);
  const sonuclar = {};
  montaj.slice(0, 19).forEach((s, i) => { sonuclar['M' + String(i + 1).padStart(2, '0')] = s; });
  sonuclar.M20 = sizdirmazlik;
  if (sizdirmazlik == null) uyarilar.push('Sızdırmazlık testi maddesi (M20) bulunamadı');
  const ud = Object.values(sonuclar).filter(s => s === 'UD').length;
  if (ud) uyarilar.push(`${ud} madde 'Uygun Değil'; sistem bu maddeler için açıklama ister (VG-59)`);
  return [sonuclar, uyarilar];
}
function montajPeriyodikOku(tl, sozluk) {
  const bilgi = {};
  const uyarilar = eksikEtiketler(sozluk, [...CIHAZ_HAT_ETIKETLERI, 'BACANIN UYGULANDIĞI YAKMA TERTİBATININ TÜRÜ',
    'BACA İMALATINI YAPAN FİRMA', 'MYK SEVİYE-3 PERSONELİ/BELGE NO', 'Cihaz Sayısı/ Cihazın Brülör Tipi /Cihaz Seri Numarası']);
  yapiOku(sozluk, bilgi, uyarilar);
  const [myk3, myk4] = ikiliSatir(sozluk, 'MYK SEVİYE-3 PERSONELİ/BELGE NO', 'MYK SEVİYE-4 PERSONELİ/BELGE NO');
  [bilgi.myk3_ad, bilgi.myk3_belge_no] = mykAyir(myk3);
  [bilgi.myk4_ad, bilgi.myk4_belge_no] = mykAyir(myk4);
  cihazVeHatOku(sozluk, bilgi, uyarilar);
  const [maddeler, u] = kontrolListesiOku(tl);
  Object.assign(bilgi, maddeler); uyarilar.push(...u);
  bilgi.notlar = baslikMetniBul(tl, 'NOTLAR');
  return [bilgi, uyarilar];
}

// ===================================================================== tip_proje.py
const CEKIS_MADDELERI = ['cekis_basinc_sarti', 'cekis_geri_basinc', 'cekis_sicaklik_sarti'];
const PROJE_MADDELERI = ['proje_performans_beyani', 'proje_fuk_belgesi', 'proje_montaj_kilavuzu', 'proje_cihaz_dogrulama'];
function projeListesiOku(tl) {
  const bolumler = { cekis: [], proje: [] }; let bolum = null;
  for (const tablo of tl) for (const hucreler of tablo) {
    const baslik = etiketDuzelt(hucreler[0] ?? '');
    if (baslik === 'BACA ÇEKİŞİ') { bolum = 'cekis'; continue; }
    if (baslik === 'BACA PROJE UYGUNLUK KONTROLÜ') { bolum = 'proje'; continue; }
    if (BOLUM_BASLIKLARI.has(baslik)) { bolum = null; continue; }
    if (bolum == null || hucreler.length < 2) continue;
    const s = maddeSonucuDuzelt(hucreler[hucreler.length - 1]);
    if (s != null) bolumler[bolum].push(s);
  }
  const sonuclar = {}, uyarilar = [];
  for (const [ad, anahtarlar] of [['cekis', CEKIS_MADDELERI], ['proje', PROJE_MADDELERI]]) {
    const b = bolumler[ad];
    if (b.length !== anahtarlar.length) uyarilar.push(`'${ad}' bölümünde ${anahtarlar.length} yerine ${b.length} madde bulundu`);
    anahtarlar.forEach((a, i) => { sonuclar[a] = i < b.length ? b[i] : null; });
  }
  if (Object.values(sonuclar).includes('UD')) uyarilar.push("Proje kontrolünde 'Uygun Değil' madde var");
  return [sonuclar, uyarilar];
}
function projeOku(tl, sozluk) {
  const bilgi = {};
  const uyarilar = eksikEtiketler(sozluk, [...CIHAZ_HAT_ETIKETLERI, 'BACANIN UYGULANDIĞI YAKMA TERTİBATININ TÜRÜ',
    'BACA İMALATINI YAPAN FİRMA', 'Cihaz Sayısı/ Cihazın Brülör Tipi']);
  yapiOku(sozluk, bilgi, uyarilar);
  cihazVeHatOku(sozluk, bilgi, uyarilar);
  const [maddeler, u] = projeListesiOku(tl);
  Object.assign(bilgi, maddeler); uyarilar.push(...u);
  bilgi.notlar = baslikMetniBul(tl, 'NOTLAR');
  return [bilgi, uyarilar];
}

// ===================================================================== tip_sizdirmazlik.py
function kesitAyir(metin) {
  if (bosMu(metin)) return [null, null];
  const m = /^\s*([^\d]+?)\s+(\d.*)$/.exec(metin);
  return m ? [kirp(m[1]), kirp(m[2])] : [null, metin];
}
function sizdirmazlikOku(tl, sozluk) {
  const bilgi = {};
  const uyarilar = eksikEtiketler(sozluk, ['MARKA', 'MODEL', 'SERİ NUMARASI', 'BACANIN KESİT ŞEKLİ VE ÖLÇÜLERİ',
    'UYGULANAN TEST TÜRÜ', 'BACA UZUNLUĞU', 'İZİN VERİLEN SIZDIRMAZLIK DEĞERİ', 'TEST SONUCU']);
  bilgi.test_cihazi_marka = degerAl(sozluk, 'MARKA');
  bilgi.test_cihazi_model = degerAl(sozluk, 'MODEL');
  bilgi.test_cihazi_seri_no = degerAl(sozluk, 'SERİ NUMARASI');
  bilgi.kullanilan_aparat = degerAl(sozluk, 'KULLANILAN APARAT');
  uyarilar.push('Raporda test cihazının kalibrasyon tarihi yok; sistemde ayrıca girilmeli');
  const [sekil, olcusu] = kesitAyir(degerAl(sozluk, 'BACANIN KESİT ŞEKLİ VE ÖLÇÜLERİ'));
  bilgi.kesit_sekli = sekil;
  sayiliAlan(bilgi, uyarilar, 'baca_capi', olcusu);
  bilgi.test_turu = degerAl(sozluk, 'UYGULANAN TEST TÜRÜ');
  sayiliAlan(bilgi, uyarilar, 'test_edilen_uzunluk', degerAl(sozluk, 'BACA UZUNLUĞU'));
  sayiliAlan(bilgi, uyarilar, 'izin_verilen_kacak', degerAl(sozluk, 'İZİN VERİLEN SIZDIRMAZLIK DEĞERİ'));
  sayiliAlan(bilgi, uyarilar, 'olculen_kacak', degerAl(sozluk, 'TEST SONUCU'));
  const izin = bilgi.izin_verilen_kacak, olculen = bilgi.olculen_kacak;
  if (izin != null && olculen != null) {
    if (bilgi.izin_verilen_kacak_birim !== bilgi.olculen_kacak_birim) uyarilar.push('İzin verilen ve ölçülen kaçağın birimleri farklı');
    bilgi.hesaplanan_test_sonucu = olculen <= izin ? 'SAĞLADI' : 'SAĞLAMADI';
  } else {
    bilgi.hesaplanan_test_sonucu = null;
    uyarilar.push('Kaçak değerleri okunamadığı için test sonucu hesaplanamadı');
  }
  bilgi.ilave_bilgiler = baslikMetniBul(tl, 'İLAVE BİLGİLER');
  return [bilgi, uyarilar];
}

// ===================================================================== donustur.py
const TIP_OKUYUCU = Object.assign(Object.create(null), { 'Proje': projeOku, 'Montaj': montajPeriyodikOku, 'Periyodik': montajPeriyodikOku, 'Sızdırmazlık': sizdirmazlikOku });

/** Bir Word raporunu okur (donustur.rapor_oku). Dönüş: { satir, uyarilar } — alan adları Python aracıyla aynı. */
export function raporOku(veri, X = globalThis.XLSX) {
  const b = belgeAc(veri, X);
  const satir = {}, uyarilar = [];
  const ust = ustBilgiOku(b);
  const [tur, u] = raporTuruBelirle(ust.rapor_no, ust.sablon_kodu);
  if (u) uyarilar.push(u);
  satir.rapor_no = ust.rapor_no; satir.rapor_tipi = tur; satir.rapor_tarihi = ust.rapor_tarihi; satir.muayene_tarihi = ust.muayene_tarihi;
  for (const alan of ['rapor_no', 'rapor_tarihi', 'muayene_tarihi']) if (!satir[alan]) uyarilar.push(`Üst bilgide '${alan}' bulunamadı`);
  Object.assign(satir, altBilgiOku(b));
  const tl = tablolar(b.govde);
  const sozluk = govdeSozlugu(tl);
  const [musteri, um] = musteriOku(sozluk);
  Object.assign(satir, musteri); uyarilar.push(...um);
  const [standartlar, us] = standartlarOku(sozluk);
  satir.standartlar = standartlar.join('; '); uyarilar.push(...us);
  const sonucMetni = baslikMetniBul(tl, 'SONUÇ');
  const [sonuc, uy] = sonucYorumla(sonucMetni);
  satir.sonuc = sonuc; satir.sonuc_metni = sonucMetni; uyarilar.push(...uy);
  uyarilar.push(...standartTutarliligi(standartlar, sonucMetni));
  const okuyucu = TIP_OKUYUCU[tur];
  if (!okuyucu) { uyarilar.push('Rapor türü bilinmediği için türe özel bilgiler okunmadı'); return { satir, uyarilar }; }
  const [ozel, uo] = okuyucu(tl, sozluk);
  Object.assign(satir, ozel); uyarilar.push(...uo);
  const hesap = satir.hesaplanan_test_sonucu;
  if (hesap && sonuc && ((hesap === 'SAĞLADI') !== (sonuc === 'UYGUN')))
    uyarilar.push(`Rapordaki sonuç (${sonuc}) ile ölçümden hesaplanan sonuç (${hesap}) çelişiyor`);
  return { satir, uyarilar };
}

// Aktarım şablonundaki sütun adları (donustur.SABLON_SUTUNLARI)
export const SABLON_SUTUNLARI = {
  rapor_no: 'Rapor No', rapor_tipi: 'Rapor Tipi', rapor_tarihi: 'Rapor Tarihi', muayene_tarihi: 'Muayene Tarihi',
  musteri_adi: 'Müşteri Adı', telefon: 'Müşteri Telefon', eposta: 'Müşteri E-posta', tesisat_no: 'Tesisat No',
  il: 'İl', ilce: 'İlçe', adres: 'Adres', sonuc: 'Sonuç', muayeneyi_yapan: 'Muayeneyi Yapan', onaylayan: 'Onaylayan', standartlar: 'Standartlar',
};
const SUTUN_GRUPLARI = [
  [0, ['kaynak_dosya', 'uyari_sayisi']], [1, Object.keys(SABLON_SUTUNLARI)],
  [2, ['yakma_tertibati', 'baca_konumu', 'imalatci_firma', 'montajci_firma', 'ek_bilgiler']], [3, ['myk']],
  [4, ['cihaz_', 'yakit_', 'isil_guc', 'atik_gaz', 'cikis_capi', 'brulor', 'seri_no', 'saft_', 'sehir', 'rakim']],
  [5, ['yatay_']], [6, ['dikey_', 'hat_ilave']], [7, ['M0', 'M1', 'M2']], [8, ['cekis_', 'proje_']],
  [9, ['test_', 'kullanilan_aparat', 'kesit_', 'baca_capi', 'izin_verilen', 'olculen_', 'hesaplanan_', 'ilave_bilgiler']],
  [10, ['notlar', 'sonuc_metni']],
];
function sutunGrubu(a) {
  for (const [sira, adlar] of SUTUN_GRUPLARI) if (adlar.includes(a)) return sira;
  for (const [sira, adlar] of SUTUN_GRUPLARI.slice(2)) for (const ad of adlar) if (a.startsWith(ad)) return sira;
  return 99;
}
function sutunlariSirala(satirlar) {
  const gorulen = [];
  for (const s of satirlar) for (const a of Object.keys(s)) if (!gorulen.includes(a)) gorulen.push(a);
  for (const a of Object.keys(SABLON_SUTUNLARI)) if (!gorulen.includes(a)) gorulen.push(a);
  const anahtar = a => { const g = sutunGrubu(a);
    return [g, g === 1 ? Object.keys(SABLON_SUTUNLARI).indexOf(a) : g === 0 ? SUTUN_GRUPLARI[0][1].indexOf(a) : gorulen.indexOf(a)]; };
  return [...gorulen].sort((x, y) => { const a = anahtar(x), b = anahtar(y); return a[0] - b[0] || a[1] - b[1]; });
}

/**
 * Okunan raporları, Python aracının Excel "Veri" sayfasıyla aynı sütunlu satırlara çevirir.
 * okunanlar: [{ ad, satir, uyarilar } | { ad, hata }]
 * Dönüş: { satirlar: [{başlık: değer}], uyarilar: [{dosya, rapor_no, uyari}], hatalar: [{dosya, hata}] }
 */
export function wordSatirlari(okunanlar) {
  const ham = [], uyarilar = [], hatalar = [];
  for (const o of okunanlar) {
    if (o.hata) { hatalar.push({ dosya: o.ad, hata: o.hata }); continue; }
    ham.push({ kaynak_dosya: o.ad, ...o.satir, uyari_sayisi: o.uyarilar.length });
    for (const u of o.uyarilar) uyarilar.push({ dosya: o.ad, rapor_no: o.satir.rapor_no, uyari: u });
  }
  const sira = sutunlariSirala(ham);
  const satirlar = ham.map(s => Object.fromEntries(sira.map(a => [SABLON_SUTUNLARI[a] ?? a, s[a] ?? null])));
  return { satirlar, uyarilar, hatalar };
}

/** Tarayıcı: File[] → okunanlar. Bir dosyanın hatası diğerlerini durdurmaz (Python aracının "Hatalar" sayfası gibi). */
export async function wordDosyalariniOku(dosyalar, X = globalThis.XLSX) {
  const sonuc = [];
  for (const f of dosyalar) {
    if (f.name.startsWith('~$')) continue;          // Word açıkken oluşan geçici dosya
    try { sonuc.push({ ad: f.name, ...raporOku(new Uint8Array(await f.arrayBuffer()), X) }); }
    catch (e) { sonuc.push({ ad: f.name, hata: e.message }); }
  }
  return sonuc;
}
