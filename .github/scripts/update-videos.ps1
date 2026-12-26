# Adds new videos from the TN15 Property YouTube channel to index.html.
# Runs daily from .github/workflows/update-videos.yml.
# IDs in videos-seen.txt are never added again, so a sold plot stays removed
# after its <li> is deleted from index.html.
param([string]$Root = (Get-Location).Path, [string]$FeedFile, [switch]$FeedOnly)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$handle = '@tn15property'
$channel = 'UC9ecXU0j47TcPJ7zpvii8Kg'
$startDate = [DateTimeOffset]'2026-12-26T00:00:00Z'   # older videos were chosen by hand
$utf8 = New-Object System.Text.UTF8Encoding $false
$page = Join-Path $Root 'index.html'
$seenFile = Join-Path $Root '.github/videos-seen.txt'

function Get-Text($url) {
  $r = Invoke-WebRequest -UseBasicParsing -TimeoutSec 20 -Uri $url -Headers @{ 'Accept-Language' = 'en' }
  $utf8.GetString($r.RawContentStream.ToArray())
}
function Test-Image($url) {
  try { Invoke-WebRequest -UseBasicParsing -TimeoutSec 15 -Method Head -Uri $url | Out-Null; $true } catch { $false }
}
# Both readers return unknown videos, oldest first: Id, Title, IsShort
function Get-FromChannelPages {
  foreach ($tab in 'videos', 'shorts') {
    $text = Get-Text "https://www.youtube.com/$handle/$tab"
    $ids = @([regex]::Matches($text, '"(?:videoId|contentId)":"([\w-]{11})"') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique | Select-Object -First 10)
    if (-not $ids.Count) { throw "No videos found on the channel's $tab page." }
    Write-Host "Channel $tab page: $($ids.Count) newest videos read"
    [array]::Reverse($ids)
    foreach ($id in $ids) {
      if ($known -ccontains $id) { continue }
      $info = Get-Text "https://www.youtube.com/oembed?format=json&url=https://www.youtube.com/watch?v=$id" | ConvertFrom-Json
      if ($info.author_url -notlike "*/$handle") { continue }
      [pscustomobject]@{ Id = $id; Title = [string]$info.title; IsShort = ($tab -eq 'shorts') }
    }
  }
}
function Get-FromFeed {
  $text = $null
  if ($FeedFile) { $text = [IO.File]::ReadAllText($FeedFile, $utf8) }
  for ($try = 1; -not $text -and $try -le 8; $try++) {
    try { $text = Get-Text "https://www.youtube.com/feeds/videos.xml?channel_id=$channel" }
    catch { Write-Host "Feed try ${try}: $($_.Exception.Message)"; Start-Sleep -Seconds 8 }
  }
  if ($text -notmatch '<feed') { throw 'The YouTube feed was not available. The page was not changed.' }
  $entries = @(([xml]$text).feed.entry | Where-Object { $_ } | Sort-Object { [DateTimeOffset]$_.published })
  Write-Host "Feed: $($entries.Count) videos read"
  foreach ($e in $entries) {
    $id = [string]$e.videoId
    if ($id -notmatch '^[\w-]{11}$' -or $known -ccontains $id -or [DateTimeOffset]$e.published -lt $startDate) { continue }
    [pscustomobject]@{ Id = $id; Title = [string]$e.title; IsShort = (@($e.link)[0].href -match '/shorts/') }
  }
}

$html = [IO.File]::ReadAllText($page, $utf8)
$nl = if ($html.Contains("`r`n")) { "`r`n" } else { "`n" }
$seen = @([IO.File]::ReadAllLines($seenFile, $utf8) | Where-Object { $_ })
$known = @($seen + @([regex]::Matches($html, 'data-id="([\w-]{11})"') | ForEach-Object { $_.Groups[1].Value }) | Select-Object -Unique)

if ($FeedFile -or $FeedOnly) { $new = @(Get-FromFeed) }
else {
  try { $new = @(Get-FromChannelPages) }
  catch { Write-Host "Channel pages: $($_.Exception.Message) Trying the feed."; $new = @(Get-FromFeed) }
}

foreach ($v in $new) {
  $id = $v.Id
  $title = $v.Title -replace '\s*#\w+', '' -replace '\s*\|\s*TN15.*$', ''
  $title = [Net.WebUtility]::HtmlEncode($title.Trim())
  if ($v.IsShort) { $name = 'oar2'; $size = 'width="1080" height="1920"'; $list = '<ul class="grid shorts">' }
  else { $name = 'maxresdefault'; $size = 'width="1280" height="720"'; $list = '<ul class="grid wide">' }
  if (-not (Test-Image "https://i.ytimg.com/vi/$id/$name.jpg")) { $name = 'hqdefault'; $size = 'width="480" height="360"' }
  $at = $html.IndexOf($list)
  if ($at -lt 0) { throw "List not found in index.html: $list" }
  $card = "$nl      <li><a class=""video"" href=""https://www.youtube.com/watch?v=$id"" data-id=""$id""><span class=""thumb""><img src=""https://i.ytimg.com/vi/$id/$name.jpg"" alt="""" $size loading=""lazy""></span><span class=""title"">$title</span></a></li>"
  $html = $html.Insert($at + $list.Length, $card)
  $known += $id
  Write-Host "Added $id"
}
if ($new.Count) { [IO.File]::WriteAllText($page, $html, $utf8) }
if ($known.Count -ne $seen.Count) { [IO.File]::WriteAllText($seenFile, (($known -join "`n") + "`n"), $utf8) }
Write-Host "New videos: $($new.Count)"
