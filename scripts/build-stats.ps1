<#
  build-stats.ps1
  Queries the public GitHub REST API for Truder3105 and generates self-hosted,
  zero-downtime SVG cards in assets/:
    - stats-dark.svg / stats-light.svg (English)
    - stats-dark-es.svg / stats-light-es.svg (Spanish)
    - langs-dark.svg / langs-light.svg (English)
    - langs-dark-es.svg / langs-light-es.svg (Spanish)

  Why self-hosted SVGs + GitHub Action:
  Public Vercel instances of github-readme-stats frequently hit DEPLOYMENT_PAUSED
  or GitHub Camo 502 timeouts, showing broken image icons on profile READMEs.
#>
param(
  [string]$Username = 'Truder3105'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$assetsDir = Join-Path $root 'assets'
New-Item -ItemType Directory -Force $assetsDir | Out-Null

$headers = @{ 'User-Agent' = "$Username-Profile-Stats" }
if ($env:GITHUB_TOKEN) {
  $headers['Authorization'] = "Bearer $($env:GITHUB_TOKEN)"
}

$user    = Invoke-RestMethod -Uri "https://api.github.com/users/$Username" -Headers $headers
$repos   = Invoke-RestMethod -Uri "https://api.github.com/users/$Username/repos?per_page=100&type=owner" -Headers $headers
$prs     = Invoke-RestMethod -Uri "https://api.github.com/search/issues?q=author:$Username+type:pr" -Headers $headers
$issues  = Invoke-RestMethod -Uri "https://api.github.com/search/issues?q=author:$Username+type:issue" -Headers $headers

$commitHeaders = $headers.Clone()
$commitHeaders['Accept'] = 'application/vnd.github.cloak-preview+json'
$commits = Invoke-RestMethod -Uri "https://api.github.com/search/commits?q=author:$Username" -Headers $commitHeaders

$publicRepos  = [int]$user.public_repos
$totalCommits = [int]$commits.total_count
$totalPRs     = [int]$prs.total_count
$totalIssues  = [int]$issues.total_count

$exclude = @('Jupyter Notebook', 'HTML', 'CSS', 'SCSS', 'PowerShell', 'Batchfile')
$langBytes = @{}
foreach ($repo in ($repos | Where-Object { -not $_.fork })) {
  $langs = Invoke-RestMethod -Uri $repo.languages_url -Headers $headers
  foreach ($p in $langs.PSObject.Properties) {
    if ($p.Name -notin $exclude) {
      if (-not $langBytes.ContainsKey($p.Name)) { $langBytes[$p.Name] = 0L }
      $langBytes[$p.Name] += [long]$p.Value
    }
  }
}

$topLangs = $langBytes.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 6
$totalBytes = [double](($topLangs | Measure-Object -Property Value -Sum).Sum)
if ($totalBytes -le 0) { $totalBytes = 1 }

$langColors = @{
  'Python'     = '#3572A5'
  'JavaScript' = '#F1E05A'
  'Java'       = '#B07219'
  'TypeScript' = '#3178C6'
  'Dockerfile' = '#384D54'
  'Kotlin'     = '#A97BFF'
  'SQL'        = '#E38C00'
  'Shell'      = '#89E051'
}

$themes = @{
  dark  = @{ bg = '#0D1117'; border = '#30363D'; text = '#E6EDF3'; muted = '#8B949E'; accent = '#38BDF8'; track = '#21262D' }
  light = @{ bg = '#FFFFFF'; border = '#D0D7DE'; text = '#1F2328'; muted = '#59636E'; accent = '#0284C7'; track = '#EFF2F5' }
}

$locales = @{
  en = @{
    suffix     = ''
    statsTitle = "$Username's GitHub Stats"
    commits    = 'Public Commits'
    repos      = 'Public Repositories'
    prs        = 'Pull Requests'
    issues     = 'Issues Opened'
    langsTitle = 'Most Used Languages'
  }
  es = @{
    suffix     = '-es'
    statsTitle = "Estad&#237;sticas de $Username"
    commits    = 'Commits P&#250;blicos'
    repos      = 'Repositorios P&#250;blicos'
    prs        = 'Pull Requests'
    issues     = 'Issues Abiertos'
    langsTitle = 'Lenguajes M&#225;s Usados'
  }
}

$mono = "'JetBrains Mono', 'SFMono-Regular', Consolas, 'Liberation Mono', Menlo, monospace"
$sans = "-apple-system, BlinkMacSystemFont, 'Segoe UI', 'Noto Sans', Helvetica, Arial, sans-serif"

foreach ($langKey in $locales.Keys) {
  $L = $locales[$langKey]
  foreach ($themeKey in $themes.Keys) {
    $T = $themes[$themeKey]

    # 1. Stats Card (420 x 170)
    $statsSvg = @"
<svg xmlns="http://www.w3.org/2000/svg" width="420" height="170" viewBox="0 0 420 170" role="img" aria-labelledby="stats-title">
  <title id="stats-title">$($L.statsTitle): $totalCommits commits, $publicRepos repos, $totalPRs PRs, $totalIssues issues</title>
  <rect x="0.5" y="0.5" width="419" height="169" rx="6" fill="$($T.bg)" stroke="$($T.border)"/>
  <text x="24" y="34" font-family="$sans" font-size="15" font-weight="600" fill="$($T.accent)">$($L.statsTitle)</text>
  <line x1="24" y1="48" x2="396" y2="48" stroke="$($T.border)" stroke-width="1"/>

  <!-- Row 1: Commits -->
  <circle cx="31" cy="70" r="4" fill="$($T.accent)"/>
  <text x="45" y="75" font-family="$sans" font-size="13.5" fill="$($T.muted)">$($L.commits)</text>
  <text x="396" y="75" text-anchor="end" font-family="$mono" font-size="13.5" font-weight="700" fill="$($T.text)">$totalCommits</text>

  <!-- Row 2: Public Repos -->
  <circle cx="31" cy="96" r="4" fill="$($T.accent)"/>
  <text x="45" y="101" font-family="$sans" font-size="13.5" fill="$($T.muted)">$($L.repos)</text>
  <text x="396" y="101" text-anchor="end" font-family="$mono" font-size="13.5" font-weight="700" fill="$($T.text)">$publicRepos</text>

  <!-- Row 3: PRs -->
  <circle cx="31" cy="122" r="4" fill="$($T.accent)"/>
  <text x="45" y="127" font-family="$sans" font-size="13.5" fill="$($T.muted)">$($L.prs)</text>
  <text x="396" y="127" text-anchor="end" font-family="$mono" font-size="13.5" font-weight="700" fill="$($T.text)">$totalPRs</text>

  <!-- Row 4: Issues -->
  <circle cx="31" cy="148" r="4" fill="$($T.accent)"/>
  <text x="45" y="153" font-family="$sans" font-size="13.5" fill="$($T.muted)">$($L.issues)</text>
  <text x="396" y="153" text-anchor="end" font-family="$mono" font-size="13.5" font-weight="700" fill="$($T.text)">$totalIssues</text>
</svg>
"@
    $statsFile = Join-Path $assetsDir "stats-$themeKey$($L.suffix).svg"
    [System.IO.File]::WriteAllText($statsFile, $statsSvg, (New-Object System.Text.UTF8Encoding $false))

    # 2. Top Languages Card (340 x 170)
    $barTotalW = 292.0
    $curX = 24.0
    $barRects = ""
    $legendItems = ""
    $idx = 0
    foreach ($item in $topLangs) {
      $pct = ($item.Value / $totalBytes) * 100.0
      $w = [Math]::Max(2.5, ($pct / 100.0) * $barTotalW)
      if ($curX + $w -gt 24.0 + $barTotalW) { $w = (24.0 + $barTotalW) - $curX }
      $c = if ($langColors.ContainsKey($item.Key)) { $langColors[$item.Key] } else { $T.accent }
      $wStr = $w.ToString('0.##', [System.Globalization.CultureInfo]::InvariantCulture)
      $xStr = $curX.ToString('0.##', [System.Globalization.CultureInfo]::InvariantCulture)
      if ($w -gt 0) {
        $barRects += "    <rect x=`"$xStr`" y=`"58`" width=`"$wStr`" height=`"8`" fill=`"$c`"/>`n"
      }
      $curX += $w

      $col = $idx % 2
      $row = [Math]::Floor($idx / 2)
      $lx = if ($col -eq 0) { 28 } else { 182 }
      $ly = 92 + ($row * 26)
      $pctStr = if ($pct -lt 0.1) { '&lt;0.1%' } else { $pct.ToString('F1', [System.Globalization.CultureInfo]::InvariantCulture) + '%' }
      $legendItems += "  <circle cx=`"$lx`" cy=`"$($ly - 4)`" r=`"4.5`" fill=`"$c`"/>`n"
      $legendItems += "  <text x=`"$($lx + 11)`" y=`"$ly`" font-family=`"$sans`" font-size=`"12.5`" fill=`"$($T.text)`">$($item.Key) <tspan fill=`"$($T.muted)`" font-family=`"$mono`" font-size=`"11.5`">$pctStr</tspan></text>`n"
      $idx++
    }

    $langsSvg = @"
<svg xmlns="http://www.w3.org/2000/svg" width="340" height="170" viewBox="0 0 340 170" role="img" aria-labelledby="langs-title">
  <title id="langs-title">$($L.langsTitle)</title>
  <defs>
    <clipPath id="bar-clip"><rect x="24" y="58" width="292" height="8" rx="4"/></clipPath>
  </defs>
  <rect x="0.5" y="0.5" width="339" height="169" rx="6" fill="$($T.bg)" stroke="$($T.border)"/>
  <text x="24" y="34" font-family="$sans" font-size="15" font-weight="600" fill="$($T.accent)">$($L.langsTitle)</text>
  <line x1="24" y1="46" x2="316" y2="46" stroke="$($T.border)" stroke-width="1"/>
  <rect x="24" y="58" width="292" height="8" rx="4" fill="$($T.track)"/>
  <g clip-path="url(#bar-clip)">
$barRects  </g>
$legendItems</svg>
"@
    $langsFile = Join-Path $assetsDir "langs-$themeKey$($L.suffix).svg"
    [System.IO.File]::WriteAllText($langsFile, $langsSvg, (New-Object System.Text.UTF8Encoding $false))
  }
}
Write-Host "Generated 8 SVG stats/language cards in $assetsDir"
