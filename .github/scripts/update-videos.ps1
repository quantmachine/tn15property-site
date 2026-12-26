# Adds new videos from the TN15 Property YouTube channel to index.html.
# Runs daily from .github/workflows/update-videos.yml.
# IDs in videos-seen.txt are never added again, so a sold plot stays removed
# after its <li> is deleted from index.html.
param([string]$Root = (Get-Location).Path, [string]$FeedFile)
$ErrorActionPreference = 'Stop'
$channel = 'UC9ecXU0j47TcPJ7zpvii8Kg'
$startDate = [DateTimeOffset]'2026-12-26T00:00:00Z'   # older videos were chosen by hand
$utf8 = New-Object System.Text.UTF8Encoding $false
$page = Join-Path $Root 'index.html'
$seenFile = Join-Path $Root '.github/videos-seen.txt'

function Get-Feed {
  if ($FeedFile) { return [IO.File]::ReadAllText($FeedFile, $utf8) }
  foreach ($try in 1..6) {
    try {
      $r = Invoke-WebRequest -UseBasicParsing -TimeoutSec 20 -Uri "https://www.youtube.com/feeds/videos.xml?channel_id=$channel"
      $text = $utf8.GetString($r.RawContentStream.ToArray())
      if ($text -match '<feed') { return $text }
    } catch { Write-Host "Feed try ${try}: $($_.Exception.Message)" }
    if ($try -lt 6) { Start-Sleep -Seconds 10 }
  }
  throw 'The YouTube feed was not available. The page was not changed.'
}
function Test-Image($url) {
  try { Invoke-WebRequest -UseBasicParsing -TimeoutSec 15 -Method Head -Uri $url | Out-Null; $true } catch { $false }
}

$html = [IO.File]::ReadAllText($page, $utf8)
$nl = if ($html.Contains("`r`n")) { "`r`n" } else { "`n" }
$seen = @([IO.File]::ReadAllLines($seenFile, $utf8) | Where-Object { $_ })
$known = @($seen + @([regex]::Matches($html, 'data-id="([\w-]{11})"') | ForEach-Object { $_.Groups[1].Value }) | Select-Object -Unique)
$entries = @(([xml](Get-Feed)).feed.entry | Where-Object { $_ } | Sort-Object { [DateTimeOffset]$_.published })
Write-Host "Videos in feed: $($entries.Count)"

$added = @()
foreach ($e in $entries) {   # oldest first, so the newest ends up on top
  $id = [string]$e.videoId
  if ($id -notmatch '^[\w-]{11}$' -or $known -ccontains $id -or [DateTimeOffset]$e.published -lt $startDate) { continue }
  $isShort = @($e.link)[0].href -match '/shorts/'
  $title = ([string]$e.title) -replace '\s*#\w+', '' -replace '\s*\|\s*TN15.*$', ''
  $title = [Net.WebUtility]::HtmlEncode($title.Trim())
  if ($isShort) { $name = 'oar2'; $size = 'width="1080" height="1920"'; $list = '<ul class="grid shorts">' }
  else { $name = 'maxresdefault'; $size = 'width="1280" height="720"'; $list = '<ul class="grid wide">' }
  if (-not (Test-Image "https://i.ytimg.com/vi/$id/$name.jpg")) { $name = 'hqdefault'; $size = 'width="480" height="360"' }
  $at = $html.IndexOf($list)
  if ($at -lt 0) { throw "List not found in index.html: $list" }
  $card = "$nl      <li><a class=""video"" href=""https://www.youtube.com/watch?v=$id"" data-id=""$id""><span class=""thumb""><img src=""https://i.ytimg.com/vi/$id/$name.jpg"" alt="""" $size loading=""lazy""></span><span class=""title"">$title</span></a></li>"
  $html = $html.Insert($at + $list.Length, $card)
  $known += $id; $added += $id
  Write-Host "Added $id"
}
if ($added.Count) { [IO.File]::WriteAllText($page, $html, $utf8) }
if (@($known).Count -ne $seen.Count) { [IO.File]::WriteAllText($seenFile, (($known -join "`n") + "`n"), $utf8) }
Write-Host "New videos: $($added.Count)"
