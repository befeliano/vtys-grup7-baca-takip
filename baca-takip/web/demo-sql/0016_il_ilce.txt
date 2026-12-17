-- =====================================================================
-- 0016_il_ilce.sql  |  Çevre illerin ilçeleri (VG-06)
-- Firma Eskişehir dışında komşu illerden de kontrol talebi alabildiği için
-- Ankara, Afyonkarahisar, Bilecik ve Kütahya'nın bütün ilçeleri eklenir.
-- Eskişehir ilçeleri 0009'da vardır; tekrar çalıştırılabilir (on conflict).
-- =====================================================================

insert into ilce (il_id, ilce_adi) values
 -- Ankara (06) — 25 ilçe
 (6,'Akyurt'),(6,'Altındağ'),(6,'Ayaş'),(6,'Bala'),(6,'Beypazarı'),(6,'Çamlıdere'),(6,'Çankaya'),(6,'Çubuk'),
 (6,'Elmadağ'),(6,'Etimesgut'),(6,'Evren'),(6,'Gölbaşı'),(6,'Güdül'),(6,'Haymana'),(6,'Kahramankazan'),(6,'Kalecik'),
 (6,'Keçiören'),(6,'Kızılcahamam'),(6,'Mamak'),(6,'Nallıhan'),(6,'Polatlı'),(6,'Pursaklar'),(6,'Sincan'),
 (6,'Şereflikoçhisar'),(6,'Yenimahalle'),
 -- Afyonkarahisar (03) — 18 ilçe
 (3,'Başmakçı'),(3,'Bayat'),(3,'Bolvadin'),(3,'Çay'),(3,'Çobanlar'),(3,'Dazkırı'),(3,'Dinar'),(3,'Emirdağ'),
 (3,'Evciler'),(3,'Hocalar'),(3,'İhsaniye'),(3,'İscehisar'),(3,'Kızılören'),(3,'Merkez'),(3,'Sandıklı'),
 (3,'Sinanpaşa'),(3,'Sultandağı'),(3,'Şuhut'),
 -- Bilecik (11) — 8 ilçe
 (11,'Bozüyük'),(11,'Gölpazarı'),(11,'İnhisar'),(11,'Merkez'),(11,'Osmaneli'),(11,'Pazaryeri'),(11,'Söğüt'),(11,'Yenipazar'),
 -- Kütahya (43) — 13 ilçe
 (43,'Altıntaş'),(43,'Aslanapa'),(43,'Çavdarhisar'),(43,'Domaniç'),(43,'Dumlupınar'),(43,'Emet'),(43,'Gediz'),
 (43,'Hisarcık'),(43,'Merkez'),(43,'Pazarlar'),(43,'Simav'),(43,'Şaphane'),(43,'Tavşanlı')
on conflict (il_id, ilce_adi) do nothing;
