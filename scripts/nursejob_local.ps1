# Home-PC fetcher for nursejob.co.kr search pages (raw HTML) -> commits to GitHub (data/nursejob_raw).
# nursejob blocks cloud IPs (Vercel etc.), so pages are fetched from the home connection. Scheduled daily at 04:50 via Task Scheduler.
# NOTE: ASCII only in this file (PowerShell 5.1 reads scripts as ANSI). Korean keywords are URL-encoded below.
# Register once (PowerShell):
#   schtasks /Create /TN youngim-nursejob /SC DAILY /ST 04:50 /F /TR "powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File C:\Users\user\Documents\youngim\scripts\nursejob_local.ps1"
# Manual run: powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\nursejob_local.ps1
$ErrorActionPreference = 'Continue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$repo = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $repo
$out = Join-Path $repo 'data\nursejob_raw'
$log = Join-Path $env:TEMP 'youngim-nursejob.log'
function Log($m) { $line = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $m"; Write-Host $line; Add-Content -Path $log -Value $line }

Log "=== start ($repo)"
git pull --rebase --autostash origin main 2>&1 | ForEach-Object { Log "git pull: $_" }

New-Item -ItemType Directory -Force -Path $out | Out-Null
Remove-Item (Join-Path $out '*.html') -Force -ErrorAction SilentlyContinue

$keywords = @('%EC%88%98%EA%B0%84%ED%98%B8%EC%82%AC','%EC%9D%B8%EA%B3%B5%EC%8B%A0%EC%9E%A5%EC%8B%A4','%EC%8B%A0%EC%9E%A5%EC%8B%A4','%ED%88%AC%EC%84%9D','%ED%88%AC%EC%84%9D%EC%8B%A4','%ED%88%AC%EC%84%9D%EB%B3%91%EB%8F%99','%EA%B0%84%ED%98%B8%EB%B6%80%EC%9E%A5','%EA%B0%84%ED%98%B8%EA%B3%BC%EC%9E%A5','%EA%B0%84%ED%98%B8%EB%B6%80') | ForEach-Object { [uri]::UnescapeDataString($_) }
$areas = @('73','71')   # 73 Busan, 71 Gyeongnam
$ua = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0 Safari/537.36'
$files = 0; $rows = 0
foreach ($kw in $keywords) {
  foreach ($a in $areas) {
    for ($p = 1; $p -le 3; $p++) {
      $url = 'https://www.nursejob.co.kr/recruit/list.php?m=jikjong&smode=search&keyword_search=' + [uri]::EscapeDataString($kw) + "&w_area1=$a&num=1&page=$p"
      $path = Join-Path $out "${kw}_${a}_${p}.html"
      $ok = $false
      for ($try = 1; $try -le 3 -and -not $ok; $try++) {
        try {
          Invoke-WebRequest -Uri $url -UserAgent $ua -TimeoutSec 40 -UseBasicParsing -OutFile $path
          $ok = $true
        } catch { Log "fail($try) $a/$p : $($_.Exception.Message)"; Start-Sleep -Seconds 5 }
      }
      if (-not $ok) { break }
      $files++
      $n = ([regex]::Matches([IO.File]::ReadAllText($path), '<tr id="l_')).Count
      $rows += $n
      if ($n -lt 20) { break }
      Start-Sleep -Milliseconds 700
    }
  }
}
Log "files=$files rows=$rows"
if ($files -eq 0) { Log "no files fetched, not committing"; exit 1 }

Set-Content -Path (Join-Path $out '_fetched.txt') -Value (Get-Date -Format 'yyyy-MM-ddTHH:mm:ss') -Encoding ASCII
git add -A data/nursejob_raw 2>&1 | ForEach-Object { Log "git add: $_" }
git commit -m ("data: nursejob raw (PC) " + (Get-Date -Format 'yyyy-MM-dd HH:mm')) 2>&1 | ForEach-Object { Log "git commit: $_" }
git push origin main 2>&1 | ForEach-Object { Log "git push: $_" }
if ($LASTEXITCODE -ne 0) {
  git pull --rebase --autostash origin main 2>&1 | ForEach-Object { Log "git pull(retry): $_" }
  git push origin main 2>&1 | ForEach-Object { Log "git push(retry): $_" }
}
Log "=== end (push exit $LASTEXITCODE)"
