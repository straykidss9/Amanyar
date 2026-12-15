$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$dataDir = Join-Path $root "assets\tessdata"
New-Item -ItemType Directory -Force -Path $dataDir | Out-Null
$files = @("fas.traineddata", "eng.traineddata")
foreach ($file in $files) {
    $url = "https://raw.githubusercontent.com/tesseract-ocr/tessdata_fast/main/$file"
    $target = Join-Path $dataDir $file
    Write-Host "Downloading $file ..."
    Invoke-WebRequest -Uri $url -OutFile $target
    if ((Get-Item $target).Length -lt 100000) { throw "Downloaded model looks incomplete: $file" }
}
Write-Host "OCR language files are ready."
