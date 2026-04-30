param(
  [string]$BinPath = "..\\..\\software\\cm3_voice_recorder\\cm3_voice_recorder.bin",
  [string]$OutPath = ".\\image.hex"
)

$binFull = (Resolve-Path $BinPath).Path
$outFull = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $OutPath))
$bytes = [System.IO.File]::ReadAllBytes($binFull)
$lines = foreach ($b in $bytes) {
  "{0:X2}" -f $b
}
[System.IO.File]::WriteAllLines($outFull, $lines)
Write-Host ("Wrote {0} bytes to {1}" -f $bytes.Length, $outFull)
