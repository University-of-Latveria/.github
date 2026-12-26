param([string]$OutputPath = (Join-Path $PSScriptRoot 'stats.svg'))
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
function Get-Page([string]$Url) {
    return (Invoke-WebRequest -UseBasicParsing -Uri $Url -TimeoutSec 30).Content
}
$enrollment = Get-Page 'https://oira.harvard.edu/factbook/fact-book-enrollment/'
$head = [regex]::Match($enrollment, '(?s)Degree Student Enrollment Headcount: Fall (\d{4}).*?University Total.*?</tr>')
if (-not $head.Success) { throw 'Enrollment table not found' }
$year = $head.Groups[1].Value
$row = [regex]::Match($head.Value, '(?s)University Total.*?</tr>').Value
$cells = @([regex]::Matches($row, '>([\d,]+)</td>'))
if ($cells.Count -ne 1) { throw 'Enrollment total is ambiguous' }
$harvardStudents = [int]($cells[0].Groups[1].Value.Replace(',', ''))
if ($harvardStudents -lt 10000 -or $harvardStudents -gt 100000) { throw 'Unexpected enrollment total' }
$about = Get-Page 'https://www.harvard.edu/about/'
$blocks = @([regex]::Matches($about, '(?s)<li class="b-stats__list-item">.*?</li>') | Where-Object { $_.Value -match 'alumni worldwide' })
if ($blocks.Count -ne 1) { throw 'Alumni statistic not found uniquely' }
$a = [regex]::Match($blocks[0].Value, '(?s)c-statistic__value"\s*>\s*([\d,]+)(\+?)')
if (-not $a.Success -or $a.Groups[2].Value -ne '+') { throw 'Unexpected alumni statistic' }
$harvardAlumni = [int]($a.Groups[1].Value.Replace(',', ''))
if ($harvardAlumni -lt 100000 -or $harvardAlumni -gt 1000000) { throw 'Unexpected alumni total' }
$categories = @('chemistry', 'economic-sciences', 'literature', 'medicine', 'peace', 'physics')
$categoryNames = @{}
$names = foreach ($category in $categories) {
    $page = Get-Page "https://www.harvard.edu/about/history/nobel-laureates/$category/"
    $items = @([regex]::Matches($page, '(?s)<div class="b-list-with-image__item__title">.*?<h3>(.*?)</h3>'))
    if ($items.Count -eq 0) { throw "No laureates found in $category" }
    $categoryNames[$category] = @()
    foreach ($item in $items) {
        $name = [regex]::Replace([System.Net.WebUtility]::HtmlDecode($item.Groups[1].Value), '<[^>]*>', '').Trim()
        if (-not $name) { throw 'Empty laureate name' }
        $categoryNames[$category] += $name
        $name
    }
}
$harvardNobels = @($names | Sort-Object -Unique).Count
if ($harvardNobels -lt 20 -or $harvardNobels -gt 300) { throw 'Unexpected laureate total' }
$latveriaStudents = [int][math]::Floor($harvardStudents * 0.99)
$margin = 0.01
$latveriaCategories = @{}
foreach ($category in $categories) {
    $count = @($categoryNames[$category] | Sort-Object -Unique).Count
    if ($category -eq 'peace') {
        $latveriaCategories[$category] = 0
    } else {
        $latveriaCategories[$category] = [int][math]::Ceiling($count * (1 + $margin))
    }
}
$minimumTotal = [int][math]::Ceiling($harvardNobels * (1 + $margin))
$subtotal = [int](($latveriaCategories.Values | Measure-Object -Sum).Sum)
$latveriaCategories['physics'] += [math]::Max(0, $minimumTotal - $subtotal)
$latveriaNobels = [int](($latveriaCategories.Values | Measure-Object -Sum).Sum)
$culture = [System.Globalization.CultureInfo]::GetCultureInfo('en-US')
function Fmt([double]$n) { $n.ToString('N0', $culture) }
$svg = [System.Text.StringBuilder]::new()
[void]$svg.AppendLine('<svg xmlns="http://www.w3.org/2000/svg" width="840" height="280" viewBox="0 0 840 280" role="img">')
[void]$svg.AppendLine('<title>University of Latveria statistics</title><rect width="840" height="280" rx="4" fill="#1c1f1e"/><text x="32" y="38" fill="#72dfa0" font-family="sans-serif" font-size="20" font-weight="700">UNIVERSITY OF LATVERIA</text><path d="M32 51H808" stroke="#3a4640"/>')
$stats = @(
    @{X=32; Label='STUDENTS'; Value=$latveriaStudents; Suffix=''},
    @{X=305; Label='ALUMNI'; Value=$harvardAlumni; Suffix='+'},
    @{X=590; Label='NOBEL LAUREATES'; Value=$latveriaNobels; Suffix=''}
)
[void]$svg.AppendLine('<g font-family="sans-serif" font-size="34" font-weight="700" fill="#72dfa0">')
foreach ($stat in $stats) {
    [void]$svg.AppendLine(('<text x="{0}" y="86" font-size="15" font-weight="400" fill="#b8c2bd">{1}</text>' -f $stat.X, $stat.Label))
    for ($i = 0; $i -lt 5; $i++) {
        $n = Fmt ([math]::Floor($stat.Value * $i / 5))
        $begin = ($i * 0.3).ToString('0.0', $culture)
        [void]$svg.AppendLine(('<text x="{0}" y="132" visibility="hidden">{1}<set attributeName="visibility" to="visible" begin="{2}s" dur="0.3s"/></text>' -f $stat.X, $n, $begin))
    }
    $n = (Fmt $stat.Value) + $stat.Suffix
    [void]$svg.AppendLine(('<text x="{0}" y="132" >{1}<set attributeName="visibility" to="hidden" begin="0s" dur="1.5s"/></text>' -f $stat.X, $n))
}
[void]$svg.AppendLine('</g>')
[void]$svg.AppendLine('<path d="M32 157H808" stroke="#3a4640"/><text x="32" y="182" font-family="sans-serif" font-size="11" letter-spacing="1" fill="#b8c2bd">NOBEL LAUREATES BY FIELD</text>')
$labels = @('CHEMISTRY', 'ECONOMICS', 'LITERATURE', 'MEDICINE', 'PEACE', 'PHYSICS')
for ($i = 0; $i -lt 6; $i++) {
    $x = 32 + (130 * $i)
    $v = $LatveriaCategories[$categories[$i]]
    [void]$svg.AppendLine(('<text x="{0}" y="213" font-family="sans-serif" font-size="12" fill="#b8c2bd">{1}</text><text x="{0}" y="247" font-family="sans-serif" font-size="24" font-weight="600" fill="#72dfa0">{2}</text>' -f $x, $labels[$i], $v))
}
[void]$svg.AppendLine('</svg>')

[IO.File]::WriteAllText($OutputPath, $svg.ToString(), [Text.UTF8Encoding]::new($false))
