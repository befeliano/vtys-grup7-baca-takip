// Giriş (Google / demo kullanıcı seçimi) ve "onay bekleniyor" ekranları.
import { esc, $, $$, toast, adSoyadBas, etiket, chip } from '../lib/ui.js';

const GOOGLE = `<svg viewBox="0 0 48 48" aria-hidden="true"><path fill="#EA4335" d="M24 9.5c3.5 0 6.6 1.2 9.1 3.6l6.8-6.8C35.8 2.4 30.3 0 24 0 14.6 0 6.5 5.4 2.6 13.2l7.9 6.2C12.4 13.6 17.7 9.5 24 9.5z"/><path fill="#4285F4" d="M46.5 24.5c0-1.6-.1-3.1-.4-4.5H24v9h12.7c-.6 3-2.3 5.5-4.8 7.2l7.5 5.8c4.4-4.1 7.1-10.1 7.1-17.5z"/><path fill="#FBBC05" d="M10.5 28.6A14.5 14.5 0 0 1 9.5 24c0-1.6.3-3.2.8-4.6l-7.9-6.2A24 24 0 0 0 0 24c0 3.9.9 7.5 2.6 10.8l7.9-6.2z"/><path fill="#34A853" d="M24 48c6.5 0 11.9-2.1 15.9-5.8l-7.5-5.8c-2.1 1.4-4.8 2.3-8.4 2.3-6.3 0-11.6-4.1-13.5-9.9l-7.9 6.2C6.5 42.6 14.6 48 24 48z"/></svg>`;

const solPanel = `<section class="giris-sol">
  <div><div class="satir" style="gap:12px;margin-bottom:46px"><svg viewBox="0 0 48 48" width="40" height="40"><use href="assets/icon.svg#logo"/></svg><b style="font-size:1.1rem;letter-spacing:-.01em">Baca Takip</b></div>
  <h1>Her bacanın kaydı, kontrolü, raporu tek yerde.</h1>
  <p>Proje, montaj, periyodik ve sızdırmazlık kontrollerini kaydedin; raporları onaylayın; vadesi gelen bacaları kaçırmayın.</p>
  <ul><li>EN 13384 çekiş hesabı sonuçlarının girişi ve denetimi</li><li>U / U.D. / N.U. kontrol listesi ve otomatik sonuç</li><li>Onay sonrası değişmez rapor, revizyon zinciri, QR ile doğrulama</li><li>İnternet yokken sahada çalışma, bağlantı gelince eşitleme</li></ul></div>
  <div class="kucuk" style="color:#a9c6c1">Adil Muayene Kontrol ve Eğitim Hizmetleri · ESOGÜ VTYS A Şubesi, Grup 7</div>
  <svg class="baca-cizim" viewBox="0 0 48 48" aria-hidden="true"><path d="M19 38V16h10v22" fill="none" stroke="#fff" stroke-width="3"/><path d="M17 16h14" stroke="#fff" stroke-width="3"/></svg>
</section>`;

export async function girisSayfasi(kok, durum) {
  const demo = durum.mod === 'demo';
  kok.innerHTML = `<div class="giris-sayfa">${solPanel}<section class="giris-sag"><div class="giris-kutu yigin">
    <img class="firma-logo giris-logo" src="assets/adil-logo.png" alt="Adil Muayene Kontrol ve Eğitim">
    <div><h1>Giriş yapın</h1><p class="muted" style="margin:6px 0 0">${demo ? 'Demo modundasınız: rolleri denemek için bir kullanıcı seçin.' : 'Kurumsal Google hesabınızla giriş yapın. İlk girişte yönetici onayı gerekir.'}</p></div>
    <button class="google-btn" id="google">${GOOGLE}<span>Google ile giriş yap</span></button>
    ${demo ? `<div class="satir muted kucuk" style="gap:12px"><hr class="ayrac" style="flex:1;margin:0"><span>veya demo kullanıcısı</span><hr class="ayrac" style="flex:1;margin:0"></div><div id="demo-liste" class="yigin" style="--b:10px"><div class="iskelet"></div><div class="iskelet"></div></div>` : ''}
    <p class="faint kucuk" style="margin:0">Giriş yaparak kayıtların işlem günlüğüne alındığını kabul etmiş olursunuz.</p></div></section></div>`;
  $('#google').onclick = async () => {
    const { error } = await durum.istemci.auth.signInWithOAuth({ provider: 'google', options: { redirectTo: location.origin + location.pathname } });
    if (error) toast(error.message, 'hata');
  };
  if (demo) {
    const liste = await durum.istemci.demoKullanicilari();
    $('#demo-liste').innerHTML = liste.map(k => {
      const ad = k.ad ? `${k.ad} ${k.soyad}` : k.email;
      return `<button class="demo-kisi" data-id="${k.id}"><span class="avatar">${esc(adSoyadBas(ad))}</span>
        <span style="flex:1"><b>${esc(ad)}</b><br><span class="muted kucuk">${k.rol ? esc(etiket('kullanici_rol', k.rol)) : 'Onay bekleyen yeni kullanıcı'}</span></span>${k.durum === 'BEKLIYOR' ? chip('kullanici_durum', 'BEKLIYOR') : ''}</button>`;
    }).join('');
    $$('.demo-kisi').forEach(b => b.onclick = () => durum.istemci.demoGiris(b.dataset.id));
  }
}

export function bekliyorSayfasi(kok, durum, profil) {
  const d = profil.durum;
  const metin = {
    BEKLIYOR: ['Onay bekleniyor', 'Hesabınız oluşturuldu. Bir yönetici hesabınızı onaylayıp rol atayana kadar uygulamadaki verileri göremezsiniz. Onaylandığında bu sayfayı yenilemeniz yeterlidir.'],
    RED: ['Başvurunuz reddedildi', 'Hesabınız bir yönetici tarafından onaylanmadı. Bunun hatalı olduğunu düşünüyorsanız kurumunuzdaki yöneticiyle görüşün.'],
    PASIF: ['Hesabınız pasif', 'Hesabınız bir yönetici tarafından pasife alındı. Erişim için yöneticiyle görüşün.'],
    YOK: ['Hesap bulunamadı', 'Oturumunuz için bir kullanıcı kaydı oluşturulamadı. Çıkış yapıp yeniden deneyin.'],
    HATA: ['Bağlantı sorunu', profil.mesaj || 'Sunucuya ulaşılamadı.'],
  }[d] || ['Erişim yok', 'Bu hesapla uygulamaya girilemiyor.'];
  kok.innerHTML = `<div class="bekliyor-sayfa"><div class="bekliyor-kutu yigin">
    <div class="ikon"><svg width="30" height="30" viewBox="0 0 24 24" fill="none" stroke="#D5652B" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/></svg></div>
    <h1>${esc(metin[0])}</h1><p class="muted">${esc(metin[1])}</p>
    ${profil.eposta ? `<p class="kucuk">Giriş yapılan hesap: <b>${esc(profil.eposta)}</b></p>` : ''}
    <div class="satir" style="justify-content:center"><button class="btn birincil" id="yenile">Durumu yeniden denetle</button><button class="btn" id="cikis">Çıkış yap</button></div></div></div>`;
  $('#yenile').onclick = () => durum.istemci.auth.getSession().then(({ data }) => { location.reload(); });
  $('#cikis').onclick = () => durum.istemci.auth.signOut();
}
