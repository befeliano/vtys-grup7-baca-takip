-- =====================================================================
-- 0009_tanimlar.sql  |  Tanım (referans) verileri
-- Yönetici ekranından düzenlenebilir; buradaki değerler başlangıç kümesidir.
-- =====================================================================

insert into il (il_id, il_adi) values
 (1,'Adana'),(2,'Adıyaman'),(3,'Afyonkarahisar'),(4,'Ağrı'),(5,'Amasya'),(6,'Ankara'),(7,'Antalya'),(8,'Artvin'),(9,'Aydın'),
 (10,'Balıkesir'),(11,'Bilecik'),(12,'Bingöl'),(13,'Bitlis'),(14,'Bolu'),(15,'Burdur'),(16,'Bursa'),(17,'Çanakkale'),(18,'Çankırı'),
 (19,'Çorum'),(20,'Denizli'),(21,'Diyarbakır'),(22,'Edirne'),(23,'Elazığ'),(24,'Erzincan'),(25,'Erzurum'),(26,'Eskişehir'),
 (27,'Gaziantep'),(28,'Giresun'),(29,'Gümüşhane'),(30,'Hakkâri'),(31,'Hatay'),(32,'Isparta'),(33,'Mersin'),(34,'İstanbul'),
 (35,'İzmir'),(36,'Kars'),(37,'Kastamonu'),(38,'Kayseri'),(39,'Kırklareli'),(40,'Kırşehir'),(41,'Kocaeli'),(42,'Konya'),
 (43,'Kütahya'),(44,'Malatya'),(45,'Manisa'),(46,'Kahramanmaraş'),(47,'Mardin'),(48,'Muğla'),(49,'Muş'),(50,'Nevşehir'),
 (51,'Niğde'),(52,'Ordu'),(53,'Rize'),(54,'Sakarya'),(55,'Samsun'),(56,'Siirt'),(57,'Sinop'),(58,'Sivas'),(59,'Tekirdağ'),
 (60,'Tokat'),(61,'Trabzon'),(62,'Tunceli'),(63,'Şanlıurfa'),(64,'Uşak'),(65,'Van'),(66,'Yozgat'),(67,'Zonguldak'),
 (68,'Aksaray'),(69,'Bayburt'),(70,'Karaman'),(71,'Kırıkkale'),(72,'Batman'),(73,'Şırnak'),(74,'Bartın'),(75,'Ardahan'),
 (76,'Iğdır'),(77,'Yalova'),(78,'Karabük'),(79,'Kilis'),(80,'Osmaniye'),(81,'Düzce');

-- Eskişehir ilçeleri (diğer iller arşiv aktarımında ya da yönetici ekranından eklenir)
insert into ilce (il_id, ilce_adi) values
 (26,'Alpu'),(26,'Beylikova'),(26,'Çifteler'),(26,'Günyüzü'),(26,'Han'),(26,'İnönü'),(26,'Mahmudiye'),(26,'Mihalgazi'),
 (26,'Mihalıççık'),(26,'Odunpazarı'),(26,'Sarıcakaya'),(26,'Seyitgazi'),(26,'Sivrihisar'),(26,'Tepebaşı');

-- Adres kısaltmaları: sol sütun fn_tr_sade biçimindedir (küçük harf, aksansız). Boş karşılık = atılan sözcük.
insert into adres_kisaltma (kisaltma, acik_hali) values
 ('cd','cadde'),('cad','cadde'),('cadde','cadde'),('caddesi','cadde'),
 ('sk','sokak'),('sok','sokak'),('sokak','sokak'),('sokagi','sokak'),
 ('mah','') ,('mh',''),('mahalle',''),('mahallesi',''),
 ('bulv','bulvar'),('blv','bulvar'),('bul','bulvar'),('bulvar','bulvar'),('bulvari','bulvar'),
 ('apt','apartman'),('apartman','apartman'),('apartmani','apartman'),
 ('sit','site'),('site','site'),('sitesi','site'),
 ('no','no'),('numara','no'),
 ('d','daire'),('daire','daire'),
 ('bl','blok'),('blok','blok'),
 ('mevkii','mevki'),('mevki','mevki'),
 ('kapi','kapi'),('kp','kapi'),
 ('kat','kat'),('k','kat');

-- Varsayılan standartlar raporun Tablo 2.1'ine göredir (FR-27):
--   RPR001 proje: TS EN 13384-1+A1, TS EN 13384-2+A1 · RPR002 montaj: TS EN 15287-1+A1, TS EN 15287-2, TS 7363
--   RPR003 periyodik: beşi birden · RPR004 sızdırmazlık: TS EN 15287-1+A1, TS EN 15287-2
-- Diğerleri seçilebilir ama varsayılan değildir. Kimlik sırası (1–5) seed ve testlerde kullanılır.
insert into standart (standart_kodu, standart_adi, proje_varsayilan, montaj_varsayilan, periyodik_varsayilan, sizdirmazlik_varsayilan) values
 ('TS EN 13384-1+A1', 'Bacalar — Isıl ve akışkanlar dinamiği hesaplama metotları — Bölüm 1: Tek cihaz bağlı bacalar',          true,  false, true,  false),
 ('TS EN 13384-2+A1', 'Bacalar — Isıl ve akışkanlar dinamiği hesaplama metotları — Bölüm 2: Birden fazla cihaz bağlı bacalar',  true,  false, true,  false),
 ('TS EN 15287-1+A1', 'Bacalar — Tasarım, montaj ve devreye alma — Bölüm 1: Bacalı (oda havası kullanan) cihazlar için bacalar', false, true,  true,  true),
 ('TS EN 15287-2',    'Bacalar — Tasarım, montaj ve devreye alma — Bölüm 2: Oda havasından bağımsız (hermetik) cihazlar için bacalar', false, true, true, true),
 ('TS 7363',          'Doğal gaz yakıcı cihazlar için atık gaz tahliye bacaları',                                                false, true,  true,  false),
 ('ESGAZ ST.12.04',   'Eskişehir Doğal Gaz — Baca kontrollerinde esas alınan teknik doküman',                                   false, false, false, false),
 ('TS EN 1856-1',     'Bacalar — Metal bacalar için gerekler — Sistem bacaları',                                                false, false, false, false),
 ('TS EN 1856-2',     'Bacalar — Metal bacalar için gerekler — Metal astarlar ve bağlantı bacaları',                            false, false, false, false),
 ('TS EN 1443',       'Bacalar — Genel şartlar',                                                                                false, false, false, false);

-- 20 maddelik kontrol listesi (montaj ve periyodik): firmanın Word raporundaki (RPR002/RPR003 şablonu) sırayla
-- 19 "Baca montaj uygunluk kontrolü" maddesi + "Yapılan testler ve ölçümler" bölümündeki sızdırmazlık testi.
-- tools/word_xlsx dönüştürücüsünün M01–M20 sütunları bu sira_no'lara karşılık gelir.
-- Metinler yönetici ekranından güncellenir; sürümleme için gecerlilik_baslangic kullanılır.
insert into kontrol_maddesi (sira_no, madde_metni, madde_grubu) values
 ( 1, 'Baca montajının projesine göre uygunluk durumu',                                                        'MONTAJ_UYGUNLUK'),
 ( 2, 'CE işareti ve etiket bilgileri kontrolü',                                                                'MONTAJ_UYGUNLUK'),
 ( 3, 'Baca güzergâh, eğim, süreklilik, yön değiştirme, çap ve uzunluk kontrolü',                              'MONTAJ_UYGUNLUK'),
 ( 4, 'Baca plakasının uygunluk durumu',                                                                        'MONTAJ_UYGUNLUK'),
 ( 5, 'Yanıcı malzemelere olan uzaklık ve insan temasına karşı korunması',                                      'MONTAJ_UYGUNLUK'),
 ( 6, 'Baca bağlantı, birleşim kontrolleri ve test manşonu kontrolü',                                           'MONTAJ_UYGUNLUK'),
 ( 7, 'Baca taşıyıcı desteği ve ara taşıyıcıların kontrolü',                                                    'MONTAJ_UYGUNLUK'),
 ( 8, 'Baca çıkış konumu ve çatı üzeri yüksekliğinin kontrolü',                                                 'MONTAJ_UYGUNLUK'),
 ( 9, 'Bacanın çatı üstü desteği ve sabitlemesinin kontrolü',                                                   'MONTAJ_UYGUNLUK'),
 (10, 'Bacanın yan binalara, yapılara, menfez, havalandırma cihazlarına ve pencere gibi açıklıklara mesafe kontrolü', 'MONTAJ_UYGUNLUK'),
 (11, 'Bacanın geçtiği şaftın; kattan, tavandan veya duvarlardan geçiyorsa kontrolü',                           'MONTAJ_UYGUNLUK'),
 (12, 'İlave komponentler; yangın durdurucu, gömlek ve tavan desteği kontrolü',                                 'MONTAJ_UYGUNLUK'),
 (13, 'Modüllerin üzerindeki izolasyonun kontrolü',                                                             'MONTAJ_UYGUNLUK'),
 (14, 'Bacanın yapısını bozan deformasyon durumu',                                                              'MONTAJ_UYGUNLUK'),
 (15, 'Bacanın amacı dışında kullanılması durumu',                                                              'MONTAJ_UYGUNLUK'),
 (16, 'Şaft içerisine yağmur suyu girişinin engellenmesi',                                                      'MONTAJ_UYGUNLUK'),
 (17, 'Bakım, temizlik ve test için bırakılan muayene kapaklarının ulaşılabilirlik durumu',                     'MONTAJ_UYGUNLUK'),
 (18, 'Nötralizasyon kabı, topraklama ve drenaj kontrolü',                                                      'MONTAJ_UYGUNLUK'),
 (19, 'Hesap dökümünün uygunluk durumu',                                                                        'MONTAJ_UYGUNLUK'),
 (20, 'Sızdırmazlık testi',                                                                                     'TEST_OLCUM');

insert into not_sablonu (not_metni, varsayilan_mi) values
 ('Bu rapor, yalnızca muayene tarihindeki durumu yansıtır.', true),
 ('Uygunsuzlukların giderilmesinden sonra yeniden muayene yapılması gerekir.', false),
 ('Baca temizliği ve bakımı kullanıcının sorumluluğundadır.', false),
 ('Rapor, onaylı sürümü doğrulama koduyla sistemde sorgulanabilir.', true);

insert into sistem_parametresi (parametre_adi, deger, veri_tipi, aciklama) values
 ('benzerlik_ayni_esigi',        '0.85',  'ONDALIK', 'Bu değer ve üstü benzerlikte (rakamlar aynıysa) bina aynı sayılır ve otomatik eşleşir.'),
 ('benzerlik_uyari_esigi',       '0.60',  'ONDALIK', 'Bu değerle ayni eşik arası: kullanıcıya "benzer bina var" uyarısı, aktarımda elle eşleştirme.'),
 ('periyodik_ay',                '12',    'TAMSAYI', 'Periyodik kontrol aralığı (ay).'),
 ('hatirlatma_gun',              '30',    'TAMSAYI', 'Vadeden kaç gün önce hatırlatma e-postası kuyruğa alınır.'),
 ('kalibrasyon_gecerlilik_gun',  '365',   'TAMSAYI', 'Ölçüm cihazı kalibrasyonunun muayene tarihine göre en fazla yaşı (gün).'),
 ('max_dosya_mb',                '20',    'TAMSAYI', 'Ek dosya üst boyutu (MB).'),
 ('yedek_saklama_gun',           '30',    'TAMSAYI', 'Günlük yedeklerin saklanma süresi (gün).'),
 ('rapor_dogrulama_url',         '',      'METIN',   'Raporlardaki QR kodunun işaret edeceği uygulama adresi (örn. https://baca.example.com).');
