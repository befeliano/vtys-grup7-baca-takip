# Final raporu: md -> docx (node tools/final/final_rapor.mjs) -> Word ile alan guncelleme -> grp_A_7_ReportFinal.docx/.pdf
# Kullanim (baca-takip icinde): powershell -ExecutionPolicy Bypass -File tools\final\final_rapor.ps1
# PDF 10 MB'i asarsa once ekran icin en iyilestirilmis PDF denenir; yine asarsa gorseller kucultulup belge yeniden uretilir.
param([switch]$NodeAtla)
$ErrorActionPreference = "Stop"
$kok   = "C:\Users\befes\Desktop\VTYS-Proje"
$bt    = "$kok\baca-takip"
$docx  = "$kok\grp_A_7_ReportFinal.docx"
$pdf   = "$kok\grp_A_7_ReportFinal.pdf"
$sinir = 10MB
$sw = [Diagnostics.Stopwatch]::StartNew()
function Log($m) { Write-Host ("[{0:N0}s] {1}" -f $sw.Elapsed.TotalSeconds, $m) }

function Uret([string]$kucuk) {
  Push-Location $bt
  try {
    if ($kucuk) { & node tools/final/final_rapor.mjs --kucuk $kucuk } else { & node tools/final/final_rapor.mjs }
    if ($LASTEXITCODE -ne 0) { throw "node final_rapor.mjs hata verdi" }
  } finally { Pop-Location }
}

function WordIsle([int]$optimize) {
  $word = New-Object -ComObject Word.Application
  $word.Visible = $false; $word.DisplayAlerts = 0
  $doc = $null
  try {
    $doc = $word.Documents.Open($docx, $false, $false)
    $doc.Bookmarks.ShowHidden = $true
    Log "acildi"
    $doc.Repaginate()
    if ($doc.TablesOfContents.Count -gt 0) { $doc.TablesOfContents.Item(1).Update() }
    $doc.Fields.Update() | Out-Null
    $doc.Repaginate()
    if ($doc.TablesOfContents.Count -gt 0) { $doc.TablesOfContents.Item(1).UpdatePageNumbers() }
    $doc.Fields.Update() | Out-Null
    foreach ($s in $doc.Sections) { foreach ($f in $s.Footers) { if ($f.Exists) { $f.Range.Fields.Update() | Out-Null } } }
    Log "alanlar guncellendi"
    # alan hatasi denetimi (Ingilizce ve Turkce Word iletileri)
    $metin = $doc.Content.Text
    $hata = @()
    foreach ($desen in @("Error!", "Hata!")) { if ($metin.Contains($desen)) { $hata += $desen } }
    $tocMetin = if ($doc.TablesOfContents.Count -gt 0) { $doc.TablesOfContents.Item(1).Range.Text } else { "" }
    if ($tocMetin.Trim().Length -lt 20) { $hata += "icindekiler bos" }
    $sayfa = $doc.ComputeStatistics(2)
    $doc.Save()
    Log "docx kaydedildi: $docx"
    # 17 = wdExportFormatPDF; OptimizeFor 0 = baski, 1 = ekran (gorseller daha dusuk cozunurluk)
    $doc.ExportAsFixedFormat($pdf, 17, $false, $optimize, 0, 1, 1, 0, $true, $true, 1)
    Log "pdf yazildi (optimize=$optimize)"
    return @{ sayfa = $sayfa; hata = $hata }
  } finally { if ($doc -ne $null) { try { $doc.Close(0) } catch {} }; try { $word.Quit() } catch {}; [void][Runtime.InteropServices.Marshal]::ReleaseComObject($word) }
}

function GorselleriKucult([string]$hedef, [int]$enGenis) {
  Add-Type -AssemblyName System.Drawing
  if (Test-Path $hedef) { Remove-Item -Recurse -Force $hedef }
  New-Item -ItemType Directory -Force $hedef | Out-Null
  $kaynaklar = @("$bt\docs\final_rapor\img", "$bt\docs\rapor", "$bt\docs\er")
  $n = 0
  foreach ($k in $kaynaklar) {
    if (-not (Test-Path $k)) { continue }
    foreach ($f in Get-ChildItem $k -File | Where-Object { $_.Extension -match '^\.(png|jpe?g)$' }) {
      $out = Join-Path $hedef $f.Name
      if (Test-Path $out) { continue }          # ayni ad: ilk bulunan (node ile ayni arama sirasi)
      $img = [Drawing.Image]::FromFile($f.FullName)
      try {
        if ($img.Width -le $enGenis) { Copy-Item $f.FullName $out; continue }
        $h = [int]([double]$img.Height * $enGenis / $img.Width)
        $bmp = New-Object Drawing.Bitmap $enGenis, $h
        $g = [Drawing.Graphics]::FromImage($bmp)
        $g.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.DrawImage($img, 0, 0, $enGenis, $h); $g.Dispose()
        $fmt = if ($f.Extension -eq '.png') { [Drawing.Imaging.ImageFormat]::Png } else { [Drawing.Imaging.ImageFormat]::Jpeg }
        $bmp.Save($out, $fmt); $bmp.Dispose(); $n++
      } finally { $img.Dispose() }
    }
  }
  Log "kucultulen gorsel: $n (en genis $enGenis px) -> $hedef"
}

if (-not $NodeAtla) { Uret $null }
$sonuc = WordIsle 0
$boy = (Get-Item $pdf).Length
Log ("pdf boyutu: {0:N2} MB" -f ($boy / 1MB))
if ($boy -gt $sinir) {
  Log "10 MB asildi: ekran icin en iyilestirilmis PDF deneniyor"
  $sonuc = WordIsle 1; $boy = (Get-Item $pdf).Length
  Log ("pdf boyutu: {0:N2} MB" -f ($boy / 1MB))
}
foreach ($gen in @(1400, 1000)) {
  if ($boy -le $sinir) { break }
  $kucuk = Join-Path $env:TEMP "final_rapor_kucuk"
  GorselleriKucult $kucuk $gen
  Uret $kucuk
  $sonuc = WordIsle 1; $boy = (Get-Item $pdf).Length
  Log ("pdf boyutu: {0:N2} MB" -f ($boy / 1MB))
}
$ozet = Get-Content "$bt\tools\final\son_uretim.json" -Raw -Encoding UTF8 | ConvertFrom-Json
Write-Host "----"
Write-Host ("Sayfa: {0}; PDF: {1:N2} MB; tablo: {2}; sekil: {3}" -f $sonuc.sayfa, ($boy / 1MB), $ozet.tablo, $ozet.sekil)
if ($sonuc.hata.Count -gt 0) { Write-Host ("ALAN SORUNU: " + ($sonuc.hata -join ", ")) } else { Write-Host "Alan hatasi yok (Error!/Hata! bulunmadi)" }
if ($ozet.eksikGorseller.Count -gt 0) { Write-Host "Eksik gorseller:"; $ozet.eksikGorseller | ForEach-Object { Write-Host "  $_" } }
if ($ozet.yerTutucuBolumler.Count -gt 0) { Write-Host "Yer tutucu bolumler:"; $ozet.yerTutucuBolumler | ForEach-Object { Write-Host "  $_" } }
if ($boy -gt $sinir) { Write-Host "UYARI: PDF hala 10 MB ustunde" }
Log "BITTI"
