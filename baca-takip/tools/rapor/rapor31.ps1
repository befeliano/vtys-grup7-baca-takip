# grp_A_7_GereksimimRapor3.0.docx → 3.1: Bölüm 1 güncellemeleri, eski 6–9. bölümlerin yerine yeni 6–10. bölümler,
# yatay şekil sayfaları, Tablolar/Şekiller listesi, içindekiler, PDF. Kullanım: powershell -File tools\rapor\rapor31.ps1
$ErrorActionPreference = "Stop"
$kok  = "C:\Users\befes\Desktop\VTYS-Proje"
$src  = "$kok\grp_A_7_GereksimimRapor3.0.docx"
$out  = "$kok\grp_A_7_GereksimimRapor3.1.docx"
$pdf  = "$kok\grp_A_7_GereksimimRapor3.1.pdf"
$frag = "$kok\baca-takip\docs\rapor\yeni_bolumler.docx"
$cfg  = Get-Content "$kok\baca-takip\docs\rapor\rapor31.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$yatay = Get-Content "$kok\baca-takip\docs\rapor\yatay_sekiller.json" -Raw | ConvertFrom-Json
Copy-Item $src $out -Force
$word = New-Object -ComObject Word.Application
$word.Visible = $false; $word.DisplayAlerts = 0
$sw = [Diagnostics.Stopwatch]::StartNew()
function Log($m) { "[{0:N0}s] {1}" -f $sw.Elapsed.TotalSeconds, $m }
function FindR([string]$text, [int]$bas = 0) {
  $r = $doc.Range($bas, $doc.Content.End); $f = $r.Find; $f.ClearFormatting(); $f.Text = $text; $f.Forward = $true; $f.Wrap = 0; $f.MatchCase = $true; $f.MatchWildcards = $false
  if ($f.Execute()) { return $r } else { throw "bulunamadi: $text" }
}
function SetParaText($p, [string]$text) { $r = $p.Range; $r.MoveEnd(1, -1) | Out-Null; $r.Text = $text }
function H1([string]$metin) {
  $r = $doc.Content; $f = $r.Find; $f.ClearFormatting(); $f.Text = $metin; $f.Style = $doc.Styles.Item("Heading 1"); $f.Format = $true; $f.Forward = $true; $f.Wrap = 0; $f.MatchCase = $true
  if ($f.Execute()) { return $r.Paragraphs.Item(1) } else { throw "Heading 1 bulunamadi: $metin" }
}
function HucreMetni($c) { return ($c.Range.Text -replace "[\r\a]", "").Trim() }
function TabloBul([string]$baslik) { $r = FindR $baslik $govdeBas; return $doc.Range($r.End, $doc.Content.End).Tables.Item(1) }
function SatirBul($t, [string]$ilk) {
  for ($k = 1; $k -le $t.Rows.Count; $k++) { if ((HucreMetni $t.Cell($k, 1)) -eq $ilk) { return $k } }
  throw "satir bulunamadi: $ilk"
}
$trKultur = [Globalization.CultureInfo]::GetCultureInfo("tr-TR")
function SiraKey([string]$s, [bool]$onekli) { $s = $s.TrimEnd([char]13); if ($onekli) { return $s.Split(":")[0] } else { return $s } }
function SiraliEkle([string]$ilkMetin, $girdiler, [bool]$italikOnek, [scriptblock]$blokta) {
  foreach ($e in $girdiler) {
    $p = (FindR $ilkMetin $govdeBas).Paragraphs.Item(1)
    $blok = @(); $q = $p; while ($q -ne $null -and (& $blokta $q)) { $blok += $q; $q = $q.Next(1) }
    $ek = SiraKey $e $italikOnek; $hedef = $null
    foreach ($x in $blok) { if ([string]::Compare((SiraKey $x.Range.Text $italikOnek), $ek, $trKultur, [Globalization.CompareOptions]::IgnoreCase) -gt 0) { $hedef = $x; break } }
    if ($hedef -ne $null) { $hedef.Range.InsertParagraphBefore(); $np = $hedef.Previous(1) } else { $son = $blok[$blok.Count - 1]; $son.Range.InsertParagraphAfter(); $np = $son.Next(1) }
    SetParaText $np $e
    $np.Range.Font.Italic = 0
    if ($italikOnek) { $s0 = $np.Range.Start; $doc.Range($s0, $s0 + $e.IndexOf(":") + 1).Font.Italic = 1 }
  }
  Log "$ilkMetin blogu: $($girdiler.Count) girdi eklendi"
}
function NumKey([string]$name) { $p = $name.Split("_"); return ([int]$p[1]) * 1000 + [int]$p[2] }
function ListeYenile([string]$baslik, [string]$onek, [string]$desen) {
  $hd = (FindR $baslik).Paragraphs.Item(1)
  $p = $hd.Next(1); $g = 0
  while (-not $p.Range.Text.StartsWith($onek, [StringComparison]::Ordinal)) { $p = $p.Next(1); $g++; if ($g -gt 6) { throw "liste girdisi yok: $baslik" } }
  $ilk = $p; $fmt = $ilk.Format.Duplicate; $q = $ilk
  while ($q -ne $null -and $q.Range.Text.StartsWith($onek, [StringComparison]::Ordinal)) { $q = $q.Next(1) }
  $adlar = @(); foreach ($b in $doc.Bookmarks) { if ($b.Name -match $desen) { $adlar += $b.Name } }
  $adlar = $adlar | Sort-Object { NumKey $_ }
  $satir = @(); foreach ($ad in $adlar) { $r = $doc.Bookmarks.Item($ad).Range; $satir += ($r.Text.Trim() + "`t" + $r.Paragraphs.Item(1).Next(1).Range.Text.Trim() + "`t") }
  $bas = $ilk.Range.Start; $sonEski = $q.Range.Start
  $doc.Range($bas, $bas).InsertBefore(($satir -join "`r") + "`r")
  $np = $doc.Range($bas, $bas).Paragraphs.Item(1)
  for ($k = 0; $k -lt $adlar.Count; $k++) {
    $np.Format = $fmt; $np.Format.PageBreakBefore = 0
    $pr = $np.Range; $pr.MoveEnd(1, -1) | Out-Null; $pr.Collapse(0)
    $doc.Fields.Add($pr, -1, ("PAGEREF " + $adlar[$k] + " \h"), $false) | Out-Null
    $np = $np.Next(1)
  }
  # eski girdiler yeni girdilerin hemen ardından gelir; önekle başladıkları sürece paragraf paragraf silinir
  # son eski girdinin paragraf işareti bölüm sonunu taşıyabilir: onun yalnız metni silinir, işareti kalır
  for ($k = 0; $k -lt 500 -and $np -ne $null -and $np.Range.Text.StartsWith($onek, [StringComparison]::Ordinal); $k++) {
    $sil = $np; $np = $np.Next(1)
    if ($np -eq $null -or -not $np.Range.Text.StartsWith($onek, [StringComparison]::Ordinal)) { $r = $sil.Range; $r.MoveEnd(1, -1) | Out-Null; $r.Delete() | Out-Null; break }
    $sil.Range.Delete() | Out-Null
  }
  Log "$baslik yenilendi: $($adlar.Count) girdi"
}
try {
  $doc = $word.Documents.Open($out, $false, $false)
  $doc.Bookmarks.ShowHidden = $true
  Log "acildi"
  # --- kapak ve Bölüm 1 ---
  (FindR "(v3.0)").Text = "(v3.1)"
  (FindR "Bu rapor (v3.0)").Text = "Bu rapor (v3.1)"      # Tablo 1.4 sütun başlığı (gereksinim sayıları v3.1'de değişmedi)
  SetParaText ((FindR "Belge dokuz bölümden").Paragraphs.Item(1)) $cfg.bolum17
  (FindR "Sekizinci Bölüm'de ayrıntılı").Text = "Dokuzuncu Bölüm'de ayrıntılı"
  (FindR $cfg.v31cumle_bul).Text = $cfg.v31cumle
  $p = (FindR "Yedekleme:").Paragraphs.Item(1)
  foreach ($m in $cfg.maddeler) {
    $p.Range.InsertParagraphAfter(); $p = $p.Next(1)
    SetParaText $p ($m[0] + $m[1])
    $p.Range.Font.Bold = 0; $s0 = $p.Range.Start; $doc.Range($s0, $s0 + $m[0].Length).Font.Bold = 1
  }
  # tablo_1_4 yer imi "Yedekleme" maddesinin bittiği yerde başladığı için eklenen maddeleri de kapsadı: yeniden bağla
  $t14 = FindR "Tablo 1.4" $p.Range.End
  $doc.Bookmarks.Add("tablo_1_4", $t14) | Out-Null
  Log "Bolum 1 guncellendi"
  # --- v3.0 metninde Google ile giriş kararıyla çelişen ifadeler (FR-19, NFR-08) ve bölüm atfı ---
  foreach ($d in $cfg.duzeltmeler) { (FindR $d[0]).Text = $d[1] }
  Log "metin duzeltmeleri: $($cfg.duzeltmeler.Count)"
  # her geçişi değiştirilecek ifadeler (ör. "19 maddelik" → "20 maddelik", gizlilik için gerçek rapor numarası)
  foreach ($d in $cfg.tumunu_degistir) {
    $n = 0
    while ($n -lt 200) { try { $r = FindR $d[0] } catch { break }; $r.Text = $d[1]; $n++ }
    Log "tumunu degistir '$($d[0])': $n"
  }
  # --- v3.0 tablolarında hücre değişikliği ve satır ekleme (Tablo 1.3, 2.2, 5.18) ---
  $govdeBas = (H1 "BİRİNCİ BÖLÜM").Range.Start
  foreach ($h in $cfg.tablo_hucre) {
    $t = TabloBul $h[0]; $k = SatirBul $t $h[1]
    $t.Cell($k, [int]$h[2]).Range.Text = $h[3]
  }
  foreach ($h in $cfg.tablo_satir) {
    $t = TabloBul $h[0]
    if ($h[1] -eq "") { $t.Rows.Add() | Out-Null; $k = $t.Rows.Count } else { $k = SatirBul $t $h[1]; $t.Rows.Add($t.Rows.Item($k)) | Out-Null }
    for ($c = 0; $c -lt $h[2].Count; $c++) { $t.Cell($k, $c + 1).Range.Text = $h[2][$c] }
  }
  Log "tablo hucre/satir: $($cfg.tablo_hucre.Count)/$($cfg.tablo_satir.Count)"
  # --- 1.2.2'nin son maddesi başlık stilindeydi (içindekilerde başıboş girdi): önceki madde gibi liste paragrafı yapılır ---
  $sms = (FindR "SMS/GSM ile mesaj gönderimi (ücretli" $govdeBas).Paragraphs.Item(1)
  if ($sms.OutlineLevel -ne 10) {
    $txt = $sms.Range.Text.TrimEnd([char]13); $onceki = $sms.Previous(1)
    $sms.Range.Delete() | Out-Null
    $nx = $onceki.Next(1); if ($nx.Range.Text.Trim().Length -eq 0) { $nx.Range.Delete() | Out-Null }
    # önceki maddenin içine paragraf işaretiyle eklenir: yeni paragraf onun liste biçimini alır
    $rr = $onceki.Range; $rr.MoveEnd(1, -1) | Out-Null; $rr.InsertAfter("`r" + $txt)
    Log "SMS maddesi liste paragrafina cevrildi"
  }
  # --- Kısaltmalar ve Kaynakça: yeni girdiler alfabetik yerine eklenir ---
  $kisaBlok = { param($q) $q.Range.Text -match '^[^:\r]{1,40}: ' }
  SiraliEkle "CSV: Virgülle" $cfg.kisaltmalar $true $kisaBlok
  $kaynakBlok = { param($q) $q.Range.Text.Trim().Length -gt 0 -and $q.OutlineLevel -eq 10 }
  SiraliEkle "IEEE. (1998)." $cfg.kaynakca $false $kaynakBlok
  # --- "Öncelik" sütunu dar olduğu için başlık "Önceli/k" diye bölünüyordu: sütun genişletilir ---
  $say = 0
  foreach ($t in $doc.Tables) {
    try {
      $n = $t.Rows.Item(1).Cells.Count
      if ((HucreMetni $t.Cell(1, $n)) -ne "Öncelik") { continue }
      $hedef = 60; $w = $t.Cell(1, $n).Width; if ($w -ge $hedef) { continue }
      $fark = $hedef - $w
      for ($r = 1; $r -le $t.Rows.Count; $r++) {
        $row = $t.Rows.Item($r)
        if ($row.Cells.Count -eq $n) {
          $cs = $row.Cells.Item($n); $co = $row.Cells.Item($n - 1)   # COM özelliğine yöntem çağrısı üzerinden atama PowerShell'de hata verir
          $yeni = [single]($co.Width - $fark)
          $cs.SetWidth([single]$hedef, 0); $co.SetWidth($yeni, 0)        # 0 = wdAdjustNone
        }
      }
      $say++
    } catch { Log "Oncelik sutunu ayarlanamadi: $($_.Exception.Message)" }
  }
  Log "Oncelik sutunu genisletilen tablo: $say"
  # --- belge üst verisi ---
  try {
    $bp = $doc.BuiltInDocumentProperties
    $pr = [System.__ComObject].InvokeMember("Item", [Reflection.BindingFlags]::GetProperty, $null, $bp, @("Title"))
    [System.__ComObject].InvokeMember("Value", [Reflection.BindingFlags]::SetProperty, $null, $pr, @($cfg.baslik)) | Out-Null
    Log "baslik ust verisi yazildi"
  } catch { Log "baslik ust verisi yazilamadi: $($_.Exception.Message)" }
  # --- gövde sayfa numarası ayarını sakla ---
  $govdeSec = (H1 "BİRİNCİ BÖLÜM").Range.Sections.Item(1)
  $pn = $govdeSec.Footers.Item(1).PageNumbers; $numStil = $pn.NumberStyle
  Log "govde numara stili: $numStil, yeniden baslat: $($pn.RestartNumberingAtSection) $($pn.StartingNumber)"
  # --- eski 6-9. bölümleri sil, yenilerini ekle ---
  $a = (H1 "ALTINCI BÖLÜM").Range.Start
  $b = (H1 "KAYNAKÇA").Range.Start
  $doc.Range($a, $b).Delete() | Out-Null
  Log "eski bolumler silindi"
  $doc.Range($a, $a).InsertParagraphBefore()
  $np = $doc.Range($a, $a).Paragraphs.Item(1); $np.Style = $doc.Styles.Item("Normal"); $np.Format.PageBreakBefore = 0
  $ir = $np.Range; $ir.Collapse(1); $ir.InsertFile($frag)
  Log "yeni bolumler eklendi"
  # gövde numaralandırması: 1'den başlar, sonraki bölümler devam eder
  $govdeSec = (H1 "BİRİNCİ BÖLÜM").Range.Sections.Item(1)
  $gi = $govdeSec.Index
  $pn = $govdeSec.Footers.Item(1).PageNumbers; $pn.NumberStyle = $numStil; $pn.RestartNumberingAtSection = $true; $pn.StartingNumber = 1
  # --- yatay şekil sayfaları ---
  for ($k = $yatay.Count - 1; $k -ge 0; $k--) {
    $ad = $yatay[$k]
    $cap = $doc.Bookmarks.Item($ad).Range.Paragraphs.Item(1)
    $son = $cap.Next(2).Range.End; $bas = $cap.Range.Start
    $doc.Range($son, $son).InsertBreak(2)
    $doc.Range($bas, $bas).InsertBreak(2)
    # yer imi başına eklenen bölüm sonunu kapsar; bölüm, yer iminin SONUNDAN okunur (yoksa önceki bölüm yatay olur)
    $sonR = $doc.Bookmarks.Item($ad).Range; $sonR.Collapse(0)
    $sec = $sonR.Sections.Item(1)
    $sec.PageSetup.Orientation = 1
    $sec.PageSetup.TopMargin = 56.7; $sec.PageSetup.BottomMargin = 56.7; $sec.PageSetup.LeftMargin = 54; $sec.PageSetup.RightMargin = 54
  }
  for ($si = $gi + 1; $si -le $doc.Sections.Count; $si++) { $doc.Sections.Item($si).Footers.Item(1).PageNumbers.RestartNumberingAtSection = $false; $doc.Sections.Item($si).Footers.Item(1).PageNumbers.NumberStyle = $numStil }
  Log ("yatay sayfalar; bolum sayisi " + $doc.Sections.Count)
  # bölüm sonu, başına eklendiği Tablo/Şekil yer imini genişletir (liste başlığı ve PAGEREF yanlış paragrafı gösterir):
  # bu yer imleri son paragraflarının metnine yeniden bağlanır
  $yeniden = @(); foreach ($b in $doc.Bookmarks) { if ($b.Name -match '^(tablo|sekil)_\d+_\d+$' -and $b.Range.Text.Contains([string][char]12)) { $yeniden += $b.Name } }
  foreach ($ad in $yeniden) {
    $r = $doc.Bookmarks.Item($ad).Range; $sp = $r.Paragraphs.Item($r.Paragraphs.Count).Range; $sp.MoveEnd(1, -1) | Out-Null
    $doc.Bookmarks.Add($ad, $sp) | Out-Null
  }
  Log ("yer imi yeniden baglandi: " + ($yeniden -join ", "))
  # --- listeler, içindekiler ---
  ListeYenile "Tablolar Listesi" "Tablo " '^tablo_\d+_\d+$'
  ListeYenile "Şekiller Listesi" "Şekil " '^sekil_\d+_\d+$'
  $doc.Repaginate()
  if ($doc.TablesOfContents.Count -gt 0) { $doc.TablesOfContents.Item(1).Update() }
  $doc.Fields.Update() | Out-Null
  $doc.Repaginate()
  if ($doc.TablesOfContents.Count -gt 0) { $doc.TablesOfContents.Item(1).UpdatePageNumbers() }
  $doc.Fields.Update() | Out-Null
  Log ("sayfa " + $doc.ComputeStatistics(2))
  $doc.Save(); Log "kaydedildi"
  $doc.ExportAsFixedFormat($pdf, 17); Log "pdf"
  $doc.Close(0)
} finally { try { $doc.Close(0) } catch {}; try { $word.Quit() } catch {} }
Log "BITTI"
