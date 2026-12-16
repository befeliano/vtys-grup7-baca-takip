// Periyodik kontrol takvimi: vadesi yaklaşan / geçen bacalar, hatırlatma e-postası kuyruğa alma.
import { esc, $, fmtTarih, tabloHtml, toast, yetkili } from '../lib/ui.js';
import { rpc } from '../data/api.js';
import { dosyayaYaz } from '../lib/xlsx-io.js';

export const BASLIK = 'Periyodik takvim';
export async function render({ kok, sorgu, kullanici }) {
  const gun = Number(sorgu.get('gun')) || 60;
  const yonetici = kullanici.rol === 'YONETICI', kontrolcu = yetkili('kontrol', kullanici.rol);
  const liste = await rpc('fn_yaklasan_periyodik', { p_gun: gun });
  const geciken = liste.filter(x => x.kalan_gun < 0), yaklasan = liste.filter(x => x.kalan_gun >= 0);
  const blok = (baslik, satirlar, bos) => `<section class="kart"><h2>${esc(baslik)} <span class="muted">(${satirlar.length})</span></h2>${tabloHtml({ kolonlar: [
    { baslik: 'Adres / müşteri', hucre: s => `<a href="#/baca/${s.baca_id}"><b>${esc(s.adres)}</b></a><div class="muted kucuk">${esc(s.musteri_adi)}${s.musteri_eposta ? ' · ' + esc(s.musteri_eposta) : ' · <span style="color:var(--ember)">e-posta yok</span>'}</div>` },
    { baslik: 'Son kontrol', hucre: s => `${fmtTarih(s.son_kontrol_tarihi)}<div class="muted kucuk">${esc(s.son_rapor_no)}</div>` },
    { baslik: 'Vade', sinif: 'sag num', hucre: s => `<b>${fmtTarih(s.vade)}</b><div class="kucuk" style="${s.kalan_gun < 0 ? 'color:var(--ember);font-weight:600' : 'color:var(--muted)'}">${s.kalan_gun < 0 ? Math.abs(s.kalan_gun) + ' gün gecikti' : s.kalan_gun + ' gün kaldı'}</div>` },
    { baslik: '', sinif: 'sag', hucre: s => kontrolcu ? `<a class="btn kucuk" href="#/kontrol/yeni?baca=${s.baca_id}&tur=PERIYODIK">Kontrol aç</a>` : '' },
  ], satirlar, bos })}</section>`;
  kok.innerHTML = `<div class="sayfa-baslik"><div><h1>Periyodik takvim</h1><p>Son onaylı periyodik veya sızdırmazlık muayenesinden itibaren periyodik süre (varsayılan 12 ay) dolan mevcut bacalar.</p></div><span class="bosluk"></span>
    <select id="gun" aria-label="Aralık">${[30, 60, 90, 180].map(g => `<option value="${g}" ${g === gun ? 'selected' : ''}>Önümüzdeki ${g} gün</option>`).join('')}</select>
    <button class="btn" id="aktar">Excel</button><button class="btn" id="aktar-csv">CSV</button>${yonetici ? '<button class="btn birincil" id="planla">Hatırlatma e-postalarını kuyruğa al</button>' : ''}</div>
    <div class="yigin">${blok('Vadesi geçmiş', geciken, 'Vadesi geçmiş baca yok.')}${blok('Vadesi yaklaşan', yaklasan, 'Bu aralıkta vadesi dolan baca yok.')}</div>`;
  $('#gun').onchange = e => { location.hash = `#/hatirlatma?gun=${e.target.value}`; };
  const aktar = bicim => dosyayaYaz(liste.map(s => ({ 'Adres': s.adres, 'Müşteri': s.musteri_adi, 'E-posta': s.musteri_eposta, 'Son Kontrol': s.son_kontrol_tarihi, 'Vade': s.vade, 'Kalan Gün': s.kalan_gun, 'Son Rapor': s.son_rapor_no })), 'periyodik-takvim', bicim);
  $('#aktar').onclick = () => aktar('xlsx'); $('#aktar-csv').onclick = () => aktar('csv');
  $('#planla')?.addEventListener('click', async () => { try { const n = await rpc('sp_hatirlatma_planla', { p_gun: gun }); toast(n ? `${n} hatırlatma e-postası kuyruğa alındı.` : 'Yeni hatırlatma yok (zaten kuyrukta olanlar tekrar eklenmez).', n ? 'basari' : '', 5500); } catch (e) { toast(e.message, 'hata'); } });
}
