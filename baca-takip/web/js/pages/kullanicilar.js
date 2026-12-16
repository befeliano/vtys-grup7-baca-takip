// Kullanıcı yönetimi: onay bekleyenler, rol atama, pasife alma.
import { esc, $, $$, chip, fmtZaman, secenekler, etiket, toast, onayla, modal, tabloHtml, adSoyadBas } from '../lib/ui.js';
import { rpc, liste, ekle } from '../data/api.js';
import { personeller, firmalar, onbellekTemizle } from '../lib/ortak.js';

export const BASLIK = 'Kullanıcılar';

async function onayPenceresi(k, yenile) {
  const [per, firma, tum] = await Promise.all([personeller(), firmalar(), liste('v_kullanici_liste', { limit: 500, say: false })]);
  const bagli = new Set(tum.satirlar.filter(x => x.personel_id).map(x => x.personel_id));
  const bos = per.filter(p => !bagli.has(p.personel_id));
  const onEk = k.ad_soyad ? k.ad_soyad.trim().split(/\s+/) : k.eposta.split('@')[0].split('.');   // Google'daki ad varsa o önerilir
  const m = modal({ baslik: 'Kullanıcıyı onayla', genis: true, govde: `<p style="margin-top:0"><b>${esc(k.eposta)}</b> uygulamaya erişebilsin diye bir personel kaydıyla eşleştirin ve rol verin.</p>
    <div class="form-izgara">
      <div class="alan s6"><label>Personel</label><select id="p-sec"><option value="__yeni">+ Yeni personel olarak ekle</option>${bos.map(p => `<option value="${p.personel_id}">${esc(p.ad)} ${esc(p.soyad)} — ${esc(p.firma)}</option>`).join('')}</select></div>
      <div id="yeni-p" class="s6 form-izgara" style="grid-column:span 6">
        <div class="alan s2"><label>Ad</label><input id="y-ad" value="${esc((onEk[0] || '').replace(/^./, c => c.toLocaleUpperCase('tr')))}"></div><div class="alan s2"><label>Soyad</label><input id="y-soyad" value="${esc((onEk[1] || '').replace(/^./, c => c.toLocaleUpperCase('tr')))}"></div>
        <div class="alan s2"><label>Firma</label><select id="y-firma">${firma.map(f => `<option value="${f.firma_id}">${esc(f.unvan)}</option>`).join('')}</select></div></div>
      <div class="alan s3"><label>Rol</label><select id="rol">${secenekler('kullanici_rol').map(([v, l]) => `<option value="${v}">${esc(l)}</option>`).join('')}</select></div>
      <div class="alan s3"><label>&nbsp;</label><div class="muted kucuk" id="rol-not"></div></div></div>`,
    butonlar: [{ etiket: 'Vazgeç' }, { etiket: 'Onayla', sinif: 'birincil', tikla: async () => {
      let pid = $('#p-sec', m.el).value;
      if (pid === '__yeni') {
        const ad = $('#y-ad', m.el).value.trim(), soyad = $('#y-soyad', m.el).value.trim(); if (!ad || !soyad) { toast('Ad ve soyad girin.', 'uyari'); return false; }
        pid = (await ekle('personel', { firma_id: Number($('#y-firma', m.el).value), ad, soyad, eposta: k.eposta })).personel_id;
      }
      await rpc('sp_kullanici_onayla', { p_kullanici_id: k.kullanici_id, p_personel_id: Number(pid), p_rol: $('#rol', m.el).value });
      onbellekTemizle('personel'); toast('Kullanıcı onaylandı.', 'basari'); window.__rozetleriYenile?.(); yenile(); } }] });
  const notlar = { YONETICI: 'Her şeyi yapar, kullanıcıları ve tanımları yönetir.', MUAYENE_MUHENDISI: 'Kontrol açar, formu doldurur, rapor taslağı üretir.', ONAY_MUHENDISI: 'Raporları onaylar (personelde onay yetkisi de işaretli olmalı).', BURO: 'Müşteri, bina, baca ve aktarım kayıtlarını yönetir; kontrol içeriğine dokunmaz.' };
  const g = () => { $('#yeni-p', m.el).hidden = $('#p-sec', m.el).value !== '__yeni'; $('#rol-not', m.el).textContent = notlar[$('#rol', m.el).value]; };
  $('#p-sec', m.el).onchange = $('#rol', m.el).onchange = g; g();
}

export async function render({ kok, kullanici, yenile }) {
  const { satirlar } = await liste('v_kullanici_liste', { sira: 'olusturma_zamani', artan: false, limit: 500, say: false });
  const bekleyen = satirlar.filter(k => k.durum === 'BEKLIYOR'), digerleri = satirlar.filter(k => k.durum !== 'BEKLIYOR');
  kok.innerHTML = `<div class="sayfa-baslik"><div><h1>Kullanıcılar</h1><p>Google ile ilk kez giren kişi "onay bekliyor" ekranında kalır; siz onaylayana kadar hiçbir veriyi göremez.</p></div></div>
  ${bekleyen.length ? `<section class="kart" style="margin-bottom:16px"><h2>Onay bekleyenler <span class="etiket turuncu">${bekleyen.length}</span></h2>${bekleyen.map(k => `<div class="satir" style="padding:10px 0;border-top:1px solid var(--line-2)">
      <span class="etiket teal" style="width:34px;height:34px;border-radius:3px;justify-content:center">${esc(adSoyadBas(k.eposta))}</span><div><b>${esc(k.ad_soyad || k.eposta)}</b>${k.ad_soyad ? `<div class="kucuk">${esc(k.eposta)}</div>` : ''}<div class="muted kucuk">${fmtZaman(k.olusturma_zamani)}</div></div><span class="bosluk"></span>
      <button class="btn kucuk tehlike" data-red="${k.kullanici_id}">Reddet</button><button class="btn kucuk birincil" data-onay="${k.kullanici_id}">Onayla…</button></div>`).join('')}</section>` : '<div class="basari-kutu" style="margin-bottom:16px">Onay bekleyen kullanıcı yok.</div>'}
  <section class="kart"><h2>Tüm kullanıcılar</h2>${tabloHtml({ kolonlar: [
    { baslik: 'Kullanıcı', hucre: s => `<b>${esc(s.personel || s.eposta)}</b><div class="kucuk muted">${esc(s.eposta)}${s.firma ? ' · ' + esc(s.firma) : ''}</div>` },
    { baslik: 'Rol', hucre: s => s.durum === 'AKTIF' ? `<select data-rol="${s.kullanici_id}" ${s.kullanici_id === kullanici.kullanici_id ? 'disabled' : ''} style="min-height:32px;padding:3px 8px">${secenekler('kullanici_rol').map(([v, l]) => `<option value="${v}" ${s.rol === v ? 'selected' : ''}>${esc(l)}</option>`).join('')}</select>` : '<span class="faint">—</span>' },
    { baslik: 'Durum', hucre: s => chip('kullanici_durum', s.durum === 'AKTIF' && !s.aktif_mi ? 'PASIF' : s.durum) }, { baslik: 'Son giriş', hucre: s => s.son_giris_zamani ? fmtZaman(s.son_giris_zamani) : '<span class="faint">—</span>' },
    { baslik: '', sinif: 'sag', hucre: s => s.durum === 'AKTIF' && s.kullanici_id !== kullanici.kullanici_id ? `<button class="btn kucuk" data-aktif="${s.kullanici_id}" data-deger="${!s.aktif_mi}">${s.aktif_mi ? 'Pasife al' : 'Aktifleştir'}</button>` : s.durum === 'RED' ? `<button class="btn kucuk" data-onay="${s.kullanici_id}">Yeniden değerlendir</button>` : '' },
  ], satirlar: digerleri, bos: 'Henüz başka kullanıcı yok.' })}</section>`;
  $$('[data-onay]', kok).forEach(b => b.onclick = () => onayPenceresi(satirlar.find(x => x.kullanici_id == b.dataset.onay), yenile));
  $$('[data-red]', kok).forEach(b => b.onclick = async () => { if (await onayla('Başvuru reddedilecek; kişi sisteme giremez.', { tehlike: true, evet: 'Reddet' })) { await rpc('sp_kullanici_reddet', { p_kullanici_id: Number(b.dataset.red) }); window.__rozetleriYenile?.(); yenile(); } });
  $$('[data-rol]', kok).forEach(s => s.onchange = async () => { try { await rpc('sp_kullanici_rol_degistir', { p_kullanici_id: Number(s.dataset.rol), p_rol: s.value }); toast('Rol güncellendi.', 'basari'); } catch (e) { toast(e.message, 'hata'); yenile(); } });
  $$('[data-aktif]', kok).forEach(b => b.onclick = async () => { try { await rpc('sp_kullanici_durum_ayarla', { p_kullanici_id: Number(b.dataset.aktif), p_aktif: b.dataset.deger === 'true' }); yenile(); } catch (e) { toast(e.message, 'hata'); } });
}
