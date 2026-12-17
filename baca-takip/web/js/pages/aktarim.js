// Geçmiş rapor aktarımı: CSV/XLSX ya da Word (.docx) yükle → sütun eşle → önizle → aktar → elle eşleştirme.
// Word raporları tarayıcıda okunur (lib/word-oku.js, tools/word_xlsx Python aracının aynısı) ve Excel satırı gibi aynı akışa girer.
import { esc, $, $$, chip, fmtTarih, fmtZaman, toast, tabloHtml, etiket, onayla, yetkili } from '../lib/ui.js';
import { rpc, ekle, liste, tek } from '../data/api.js';
import { dosyaOku, sutunEsle, satiriHazirla, satirDenetle, sablonIndir, dosyayaYaz, dosyayaYazCoklu, ALAN_ADLARI } from '../lib/xlsx-io.js';
import { wordDosyalariniOku, wordSatirlari } from '../lib/word-oku.js';

export const BASLIK = 'Geçmiş rapor aktarımı';

export async function render({ kok, kullanici, durum, yenile }) {
  const aktaran = yetkili('aktarim', kullanici.rol);     // VG-99: aktarımı büro yapar; yönetici yalnız izler
  const [bekleyen, gecmis] = await Promise.all([
    liste('aktarim_satiri', { filtre: q => q.eq('durum', 'ELLE_ESLESTIRME_BEKLIYOR'), sira: 'satir_id', artan: true, limit: 50, say: false }),
    liste('aktarim_kaydi', { sira: 'aktarim_id', artan: false, limit: 10, say: false }),
  ]);
  const adayIds = [...new Set(bekleyen.satirlar.map(s => s.bina_id).filter(Boolean))];
  const adaylar = adayIds.length ? (await liste('v_bina_ozet', { filtre: q => q.in('bina_id', adayIds), say: false, limit: 100 })).satirlar : [];

  kok.innerHTML = `<div class="sayfa-baslik"><div><h1>Geçmiş rapor aktarımı</h1><p>Eski Excel/CSV rapor kayıtlarını ya da Word (.docx) raporlarını sisteme alın. Aynı bina adresleri otomatik eşleşir; şüpheli olanlar sizin kararınızı bekler.</p></div><span class="bosluk"></span>
    <button class="btn" id="sablon">Şablonu indir</button></div>
  ${aktaran ? '' : '<div class="bilgi-kutu" style="margin-bottom:16px">Geçmiş rapor aktarımını büro rolü yapar; bu ekranda aktarımları ve eşleştirme bekleyen satırları izleyebilirsiniz.</div>'}
  <section class="kart" id="yukle-kart" ${aktaran ? '' : 'hidden'}><h2>1. Dosya seçin</h2>
    <div class="satir"><input type="file" id="dosya" accept=".xlsx,.xls,.csv,.docx" multiple style="max-width:420px"><span class="muted kucuk">Excel (.xlsx) veya CSV: tek dosya, ilk sayfa okunur, başlıklar ilk satırdadır. Word (.docx): bir ya da birden çok rapor seçilebilir; her rapor bir satır olur.</span></div>
    <div id="onizleme" style="margin-top:16px"></div></section>
  ${bekleyen.satirlar.length ? `<section class="kart" style="margin-top:16px"><h2>Elle eşleştirme bekleyenler <span class="etiket turuncu">${bekleyen.satirlar.length}</span></h2>
    <p class="muted" style="margin-top:0">Sistem bu satırlar için benzer bir bina buldu ama aynı olduğundan emin değil. Karar verin:</p>
    ${bekleyen.satirlar.map(s => { const a = adaylar.find(x => x.bina_id === s.bina_id), h = s.ham_veri; return `<div style="padding:12px 0;border-top:1px solid var(--line-2)" class="izgara g2">
      <div><b>Dosyadaki adres</b><div>${esc([h.mahalle, h.cadde_sokak, h.dis_kapi_no && 'No:' + h.dis_kapi_no, h.ic_kapi_no && 'D:' + h.ic_kapi_no].filter(Boolean).join(' '))} — ${esc(h.ilce)}</div><div class="muted kucuk">${esc(h.musteri_adi)} · ${esc(h.rapor_tipi)} · ${fmtTarih(h.rapor_tarihi)}</div></div>
      <div><b>Sistemdeki benzer bina</b> <span class="etiket turuncu">%${Math.round(s.benzerlik_skoru * 100)}</span><div>${a ? `<a href="#/bina/${a.bina_id}" target="_blank">${esc(a.adres_ham)}</a> — ${esc(a.ilce_adi)}` : '—'}</div>
        <div class="satir" style="margin-top:8px" ${aktaran ? '' : 'hidden'}><button class="btn kucuk birincil" data-esle="${s.satir_id}" data-bina="${s.bina_id}">Bu binayla eşleştir</button><button class="btn kucuk" data-esle="${s.satir_id}" data-bina="">Yeni bina aç</button></div></div></div>`; }).join('')}</section>` : ''}
  <section class="kart" style="margin-top:16px"><h2>Önceki aktarımlar</h2>${tabloHtml({ kolonlar: [
    { baslik: 'Dosya', hucre: s => `<b>${esc(s.kaynak_dosya_adi)}</b>` }, { baslik: 'Zaman', hucre: s => fmtZaman(s.aktarim_zamani) },
    { baslik: '', sinif: 'sag', hucre: s => `<button class="btn kucuk" data-detay="${s.aktarim_id}">Satırlar</button>` }], satirlar: gecmis.satirlar, bos: 'Henüz aktarım yapılmadı.' })}<div id="detay"></div></section>`;

  $('#sablon').onclick = sablonIndir;
  $$('[data-esle]', kok).forEach(b => b.onclick = async () => { b.disabled = true; try { const d = await rpc('sp_arsiv_elle_esle', { p_satir_id: Number(b.dataset.esle), p_bina_id: b.dataset.bina ? Number(b.dataset.bina) : null }); toast(d === 'BASARILI' ? 'Satır aktarıldı.' : 'Satır aktarılamadı: ' + etiket('aktarim_durumu', d), d === 'BASARILI' ? 'basari' : 'uyari'); window.__rozetleriYenile?.(); yenile(); } catch (e) { toast(e.message, 'hata'); b.disabled = false; } });
  $$('[data-detay]', kok).forEach(b => b.onclick = async () => {
    const r = await liste('aktarim_satiri', { filtre: q => q.eq('aktarim_id', Number(b.dataset.detay)), sira: 'satir_no', artan: true, limit: 500, say: false });
    const say = d => r.satirlar.filter(x => x.durum === d).length;
    $('#detay').innerHTML = `<hr class="ayrac"><div class="satir"><span class="etiket yesil">Başarılı ${say('BASARILI')}</span><span class="etiket turuncu">Elle bekleyen ${say('ELLE_ESLESTIRME_BEKLIYOR')}</span><span class="etiket kirmizi">Hatalı ${say('HATALI')}</span><span class="bosluk"></span>
      <button class="btn kucuk" id="hata-indir" ${say('HATALI') ? '' : 'disabled'}>Hatalı satırları Excel'e indir</button></div>
      ${tabloHtml({ kolonlar: [{ baslik: 'Satır', alan: 'satir_no', sinif: 'num' }, { baslik: 'Durum', hucre: s => chip('aktarim_durumu', s.durum) }, { baslik: 'Veri', hucre: s => esc([s.ham_veri.mahalle, s.ham_veri.cadde_sokak, s.ham_veri.musteri_adi].filter(Boolean).join(' · ')) }, { baslik: 'Not', hucre: s => esc(s.hata_mesaji || (s.benzerlik_skoru != null ? 'benzerlik %' + Math.round(s.benzerlik_skoru * 100) : '')) }], satirlar: r.satirlar.filter(x => x.durum !== 'BASARILI' || x.hata_mesaji), bos: 'Tüm satırlar başarıyla aktarılmış.' })}
      <div class="muted kucuk" style="margin-top:6px">Başarılı satırlarda "Not:", isteğe bağlı cihaz/hat/rakım/firma bilgisinden atlananları gösterir (bacada kayıtlı bilgi ezilmez).</div>`;
    $('#hata-indir')?.addEventListener('click', () => dosyayaYaz(r.satirlar.filter(x => x.durum === 'HATALI').map(x => ({ ...Object.fromEntries(Object.entries(x.ham_veri).map(([k, v]) => [ALAN_ADLARI[k] || k, v])), 'Hata': x.hata_mesaji })), 'aktarim-hatali-satirlar', 'xlsx'));
  });

  // ---- dosya yükleme / önizleme ----
  $('#dosya').onchange = async e => {
    const dosyalar = [...e.target.files]; if (!dosyalar.length) return;
    const kutu = $('#onizleme'); kutu.innerHTML = '<div class="iskelet"></div>';
    try {
      let ham, kaynakAd, word = null;
      const docx = dosyalar.filter(f => /\.docx$/i.test(f.name));
      if (dosyalar.some(f => /\.doc$/i.test(f.name))) throw new Error('Eski Word biçimi (.doc) okunamaz; raporu Word\'de "Farklı kaydet → Word Belgesi (.docx)" ile kaydedip yükleyin.');
      if (docx.length) {
        if (docx.length !== dosyalar.length) throw new Error('Word (.docx) raporlarını Excel/CSV dosyasıyla birlikte değil, ayrı bir aktarım olarak yükleyin.');
        word = wordSatirlari(await wordDosyalariniOku(docx));
        ham = word.satirlar;
        kaynakAd = (docx.length === 1 ? docx[0].name : `${docx.length} Word raporu: ${docx.map(f => f.name).join(', ')}`).slice(0, 255);
      } else {
        if (dosyalar.length > 1) throw new Error('Excel/CSV aktarımında tek dosya seçin.');
        ham = await dosyaOku(dosyalar[0]); kaynakAd = dosyalar[0].name;
      }
      const wordOzet = word ? `<div class="bilgi-kutu" style="margin-bottom:12px"><b>${ham.length} Word raporu okundu</b>${word.uyarilar.length ? `, ${word.uyarilar.length} okuma uyarısı (satırlarda gösterilir)` : ''}${word.hatalar.length ? `, <span style="color:var(--kirmizi)">${word.hatalar.length} dosya açılamadı: ${esc(word.hatalar.map(h => `${h.dosya} (${h.hata})`).join('; '))}</span>` : ''}.
        <button class="btn kucuk" id="word-indir" style="margin-left:8px">Okunanları Excel'e indir</button></div>` : '';
      if (!ham.length) { kutu.innerHTML = wordOzet + '<div class="hata-kutu">Dosyada veri satırı bulunamadı.</div>'; $('#word-indir')?.addEventListener('click', () => wordIndir(word)); return; }
      const { harita, tanimsiz, eksik } = sutunEsle(Object.keys(ham[0]));
      const satirlar = ham.map((r, i) => {
        const o = satiriHazirla(r, harita);
        if (word) {           // Word satırı: kaynak dosya ve okuma uyarıları satırla birlikte saklanır
          o.kaynak_dosya = r.kaynak_dosya;
          const wu = word.uyarilar.filter(u => u.dosya === r.kaynak_dosya).map(u => 'Word: ' + u.uyari);
          if (wu.length) o.aktarim_uyarilari = [...wu, ...(o.aktarim_uyarilari || [])];
        }
        const d = satirDenetle(o); return { no: word ? i + 1 : i + 2, o, hata: d.hatalar, uyari: d.uyarilar };
      });
      const eslesen = Object.entries(harita).filter(([, a]) => !a.startsWith('madde:')), maddeSay = Object.values(harita).filter(a => a.startsWith('madde:')).length;
      const gecerli = satirlar.filter(s => !s.hata.length);
      kutu.innerHTML = `${wordOzet}<h2>2. Sütun eşleme ve önizleme</h2>
        <div class="satir" style="margin-bottom:10px">${eslesen.map(([k, a]) => `<span class="etiket teal" title="${esc(k)}">${esc(k)} → ${esc(ALAN_ADLARI[a])}</span>`).join('')}${maddeSay ? `<span class="etiket teal" title="Rapor arşiv görüntüsünde saklanır">${maddeSay} kontrol maddesi sütunu → ${ALAN_ADLARI.kontrol_listesi}</span>` : ''}${tanimsiz.length > 8 ? `<span class="etiket" title="${esc(tanimsiz.join(', '))}">${tanimsiz.length} sütun tanınmadı, atlanacak ✕</span>` : tanimsiz.map(k => `<span class="etiket" title="Tanınmadı, atlanacak">${esc(k)} ✕</span>`).join('')}</div>
        ${eksik.length ? `<div class="hata-kutu">Zorunlu sütun bulunamadı: <b>${eksik.map(a => ALAN_ADLARI[a]).join(', ')}</b>. Başlıkları düzeltin ya da şablonu kullanın.</div>` : `
        <div class="satir" style="margin-bottom:10px"><span class="etiket yesil">${gecerli.length} satır hazır</span>${satirlar.length - gecerli.length ? `<span class="etiket kirmizi">${satirlar.length - gecerli.length} satırda sorun</span>` : ''}${satirlar.filter(s => !s.hata.length && s.uyari.length).length ? `<span class="etiket turuncu">${satirlar.filter(s => !s.hata.length && s.uyari.length).length} satırda uyarı</span>` : ''}</div>
        ${tabloHtml({ kolonlar: [{ baslik: word ? 'Rapor' : 'Satır', hucre: s => word ? `${s.no}<div class="kucuk muted">${esc(s.o.kaynak_dosya || '')}</div>` : s.no, sinif: word ? '' : 'num' }, { baslik: 'Adres', hucre: s => esc([s.o.mahalle, s.o.cadde_sokak, s.o.dis_kapi_no].filter(Boolean).join(' ')) + `<div class="kucuk muted">${esc(s.o.ilce || '')}</div>` },
          { baslik: 'Müşteri', hucre: s => esc(s.o.musteri_adi || '') }, { baslik: 'Rapor', hucre: s => `${esc(s.o.rapor_tipi || '')} · ${esc(s.o.rapor_tarihi || '')}` },
          { baslik: 'Kontrol', hucre: s => s.hata.length ? `<span style="color:var(--kirmizi)">${esc(s.hata.join('; '))}</span>` : s.uyari.length ? `<span class="etiket turuncu">uyarı</span> <span class="kucuk">${esc(s.uyari.join('; '))}</span>` : '<span class="etiket yesil">tamam</span>' }], satirlar: satirlar.slice(0, 12) })}
        <div class="muted kucuk" style="margin:6px 0 12px">İlk 12 satır gösteriliyor. Sorunlu satırlar da gönderilir; sunucu hatalı satırı atlar ve nedenini kaydeder.</div>
        <div class="satir"><button class="btn birincil" id="aktar" ${gecerli.length ? '' : 'disabled'}>${satirlar.length} satırı aktar</button><div id="ilerleme" style="flex:1;min-width:200px"></div></div>`}`;
      $('#word-indir')?.addEventListener('click', () => wordIndir(word));
      $('#aktar')?.addEventListener('click', async () => {
        if (!await onayla(`${satirlar.length} satır sisteme aktarılacak. Aktarılan raporlar "arşiv" kaynaklı, onaylı olarak kaydedilir.`, { evet: 'Aktar', baslik: 'Aktarımı başlat' })) return;
        $('#aktar').disabled = true;
        const kayit = await ekle('aktarim_kaydi', { kullanici_id: kullanici.kullanici_id, kaynak_dosya_adi: kaynakAd });
        const sonuc = { BASARILI: 0, HATALI: 0, ELLE_ESLESTIRME_BEKLIYOR: 0 };
        for (let i = 0; i < satirlar.length; i++) {
          let d; try { d = await rpc('sp_arsiv_satiri_aktar', { p_aktarim_id: kayit.aktarim_id, p_satir_no: satirlar[i].no, p_ham: satirlar[i].o, p_bina_id: null, p_yeni_bina: false }); } catch (e) { d = 'HATALI'; }
          sonuc[d] = (sonuc[d] || 0) + 1;
          if (i % 5 === 0 || i === satirlar.length - 1) $('#ilerleme').innerHTML = `<div class="yukleme-cubuk"><span style="width:${Math.round((i + 1) / satirlar.length * 100)}%"></span></div><div class="kucuk muted">${i + 1}/${satirlar.length}</div>`;
        }
        toast(`Aktarım bitti: ${sonuc.BASARILI} başarılı, ${sonuc.ELLE_ESLESTIRME_BEKLIYOR} elle eşleştirme, ${sonuc.HATALI} hatalı.`, sonuc.HATALI ? 'uyari' : 'basari', 8000);
        window.__rozetleriYenile?.(); yenile();
      });
    } catch (err) { kutu.innerHTML = `<div class="hata-kutu">${esc(err.message)}</div>`; }
  };
}

// Word'den okunanların gözden geçirme kopyası (Python aracının aktarim.xlsx çıktısıyla aynı sayfa düzeni)
function wordIndir(word) {
  dosyayaYazCoklu({
    'Veri': word.satirlar,
    'Uyarılar': word.uyarilar.map(u => ({ 'Dosya': u.dosya, 'Rapor No': u.rapor_no, 'Uyarı': u.uyari })),
    'Hatalar': word.hatalar.map(h => ({ 'Dosya': h.dosya, 'Hata': h.hata })),
  }, 'word-raporlari-okunan');
}
