<#
Builds each user's Gmail signature from signature-template.html + signature-config.json + the roster,
and (with -Apply) pushes it to Gmail with GAM. Works in Windows PowerShell 5.1 and PowerShell 7 (Linux).

  The roster (Email, Name, Title, Volunteer, Phone, Skip) comes from:
    - the first tab of a Google Sheet when ROSTER_SHEET_ID and ROSTER_ACCESS_TOKEN are set
      (this is how the GitHub Actions workflow runs), otherwise
    - users.csv next to this script (for running by hand on a PC with GAM set up).

  Preview only (writes out\preview.html, changes nothing in Gmail):
    powershell -ExecutionPolicy Bypass -File .\Deploy-Signatures.ps1

  Push to one or a few users first:
    powershell -ExecutionPolicy Bypass -File .\Deploy-Signatures.ps1 -Apply -Only executivevp@burlingtondevilrays.ca

  Push to everyone in users.csv (rows with Skip=yes are left alone):
    powershell -ExecutionPolicy Bypass -File .\Deploy-Signatures.ps1 -Apply

  -NoSocial leaves out the social icon row.

  The logo and icons in .\assets must be reachable at a public https address (Gmail fetches them
  from there); set that address as AssetBaseUrl in signature-config.json before using -Apply.
#>
param(
    [switch]$Apply,
    [string[]]$Only,
    [switch]$NoSocial,
    [string]$UsersCsv = (Join-Path $PSScriptRoot 'users.csv'),
    [string]$ConfigPath = (Join-Path $PSScriptRoot 'signature-config.json'),
    [string]$TemplatePath = (Join-Path $PSScriptRoot 'signature-template.html'),
    [string]$OutDir = (Join-Path $PSScriptRoot 'out'),
    [string]$GamPath = $env:GAM_PATH
)
$ErrorActionPreference = 'Stop'
if (-not $GamPath) {
    $localGam = [IO.Path]::Combine($PSScriptRoot, '..', 'GAM7', 'gam.exe')
    $GamPath = if (Test-Path $localGam) { $localGam } else { 'gam' }
}

$utf8 = New-Object System.Text.UTF8Encoding $false
$config = Get-Content $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
$template = [IO.File]::ReadAllText($TemplatePath, $utf8)

# Turns the Sheets API "values" grid (first row = headers) into objects like Import-Csv gives.
# The API leaves off empty cells at the end of a row, so missing cells become ''.
function Convert-SheetValues($values) {
    if (-not $values -or @($values).Count -lt 1) { return @() }
    $headers = @($values[0] | ForEach-Object { "$_".Trim() })
    foreach ($row in @($values | Select-Object -Skip 1)) {
        $cells = @($row)
        $obj = [ordered]@{}
        for ($i = 0; $i -lt $headers.Count; $i++) {
            if (-not $headers[$i]) { continue }
            $obj[$headers[$i]] = if ($i -lt $cells.Count) { "$($cells[$i])".Trim() } else { '' }
        }
        [pscustomobject]$obj
    }
}

function Get-Roster {
    if ($env:GITHUB_ACTIONS -eq 'true' -and -not $env:ROSTER_SHEET_ID) {
        throw 'ROSTER_SHEET_ID is empty. Add it under Settings > Secrets and variables > Actions > Secrets.'
    }
    if ($env:ROSTER_SHEET_ID) {
        if (-not $env:ROSTER_ACCESS_TOKEN) { throw 'ROSTER_SHEET_ID is set but ROSTER_ACCESS_TOKEN is not.' }
        # A range with no tab name means the first tab, so renaming the tab can't break the deploy.
        $range = if ($env:ROSTER_RANGE) { $env:ROSTER_RANGE } else { 'A:Z' }
        $uri = "https://sheets.googleapis.com/v4/spreadsheets/$($env:ROSTER_SHEET_ID)/values/$([uri]::EscapeDataString($range))"
        $resp = Invoke-RestMethod -Uri $uri -Headers @{ Authorization = "Bearer $($env:ROSTER_ACCESS_TOKEN)" }
        Write-Host "Roster: Google Sheet ($(if ($env:ROSTER_RANGE) { "range $range" } else { 'first tab' }))"
        return @(Convert-SheetValues $resp.values)
    }
    Write-Host "Roster: $UsersCsv"
    return @(Import-Csv $UsersCsv)
}

$roster = @(Get-Roster)
# Remember each person's row in the roster (row 1 is the headers), so GitHub logs can name rows instead of addresses.
for ($i = 0; $i -lt $roster.Count; $i++) { $roster[$i] | Add-Member -NotePropertyName RosterRow -NotePropertyValue ($i + 2) -Force }
# Logs of a public repo's workflow runs are public: in GitHub Actions, print totals and row numbers, never addresses.
$publicLog = $env:GITHUB_ACTIONS -eq 'true'
function Hide-Addresses([string]$text) { $text -replace '[\w.+-]+@[\w-]+(\.[\w-]+)+', '<address>' }
foreach ($col in 'Email', 'Name') {
    if ($roster -and -not $roster[0].PSObject.Properties[$col]) { throw "The roster has no '$col' column." }
}
$users = @($roster | Where-Object { $_.Email -and $_.Skip -notmatch '^(y|yes|true|1)$' })
# -Only accepts several addresses, or one string of addresses separated by commas/spaces (as the workflow passes them).
$onlyList = @($Only | ForEach-Object { $_ -split '[,;\s]+' } | Where-Object { $_ })
if ($onlyList) {
    $users = @($users | Where-Object { $onlyList -contains $_.Email })
    Write-Host "Limited to $($onlyList.Count) requested address(es); $($users.Count) found in the roster."
} else {
    Write-Host 'No address filter: every roster row not marked Skip.'
}
if (-not $users) { throw 'No users selected (check the roster, the Skip column, and -Only).' }

$socials = @()
if (-not $NoSocial) { $socials = @($config.Social | Where-Object { $_.Url }) }
if ($Apply -and $config.AssetBaseUrl -notmatch '^https://') {
    throw 'AssetBaseUrl in signature-config.json must be the public https address of the assets folder (logo + icons) before using -Apply.'
}

$networkNames = @{ website = 'Website'; facebook = 'Facebook'; instagram = 'Instagram'; linkedin = 'LinkedIn'; x = 'X'; tiktok = 'TikTok' }
function Enc([string]$s) { [System.Net.WebUtility]::HtmlEncode($s) }

function Render-Signature($user, [string]$assetBase) {
    $linkStyle = 'color:#333333;text-decoration:none;'
    $contact = @(
        "<a href=`"$(Enc $config.WebsiteUrl)`" style=`"$linkStyle`">$(Enc $config.WebsiteLabel)</a>"
        "<a href=`"mailto:$(Enc $user.Email)`" style=`"$linkStyle`">$(Enc $user.Email)</a>"
    )
    if ($user.Phone) {
        $tel = ($user.Phone -replace '[^\d+]', '')
        $contact += "<a href=`"tel:$tel`" style=`"$linkStyle`">$(Enc $user.Phone)</a>"
    }

    $socialRow = ''
    if ($socials) {
        $cells = foreach ($s in $socials) {
            $label = $networkNames[$s.Network]; if (-not $label) { $label = $s.Network }
            "<td style=`"padding:0 8px 0 0;`"><a href=`"$(Enc $s.Url)`" style=`"text-decoration:none;`"><img src=`"$assetBase/$($s.Network).png`" width=`"24`" height=`"24`" alt=`"$(Enc $label)`" style=`"display:block;border:0;width:24px;height:24px;`"></a></td>"
        }
        $socialRow = '<table cellpadding="0" cellspacing="0" border="0" style="border-collapse:collapse;margin-top:12px;"><tr>' + ($cells -join '') + '</tr></table>'
    }

    # "Title (Volunteer)" unless the Volunteer column says no; a blank title on a volunteer shows just "Volunteer".
    $isVolunteer = $user.Volunteer -notmatch '^(n|no|false|0)$'
    $titleLine = if ($user.Title -and $isVolunteer) { "$($user.Title) (Volunteer)" }
                 elseif ($user.Title) { $user.Title }
                 elseif ($isVolunteer) { 'Volunteer' }
                 else { '' }

    $tokens = [ordered]@{
        WebsiteUrl  = Enc $config.WebsiteUrl
        LogoUrl     = Enc "$assetBase/$($config.LogoFile)"
        LogoWidth   = [string]$config.LogoWidth
        LogoHeight  = [string]$config.LogoHeight
        OrgName     = Enc $config.OrgName
        AccentColor = Enc $config.AccentColor
        Name        = Enc $user.Name
        TitleLine   = Enc $titleLine
        ContactLine = ($contact -join '&nbsp;&nbsp;|&nbsp;&nbsp;')
        SocialRow   = $socialRow
    }
    $html = $template
    foreach ($k in $tokens.Keys) { $html = $html.Replace("{{$k}}", $tokens[$k]) }
    if ($html -match '\{\{\w+\}\}') { throw "Unfilled placeholder $($Matches[0]) in template" }
    return $html.Trim()
}

New-Item -ItemType Directory -Force (Join-Path $OutDir 'deploy') | Out-Null

# Preview page: uses the hosted assets if AssetBaseUrl is set, otherwise the local assets folder.
$previewAssetBase = if ($config.AssetBaseUrl) { $config.AssetBaseUrl.TrimEnd('/') } else { '../assets' }
$blocks = foreach ($u in $users) {
    "<h3 style=`"font:600 12px Segoe UI,Arial;color:#888;margin:28px 0 8px;`">$(Enc $u.Email)</h3>" + (Render-Signature $u $previewAssetBase)
}
$preview = "<!DOCTYPE html><html><head><meta charset=`"utf-8`"><title>Signature preview</title></head><body style=`"margin:24px;background:#fff;`">" + ($blocks -join "`n") + '</body></html>'
$previewPath = Join-Path $OutDir 'preview.html'
[IO.File]::WriteAllText($previewPath, $preview, $utf8)
Write-Host "Preview: $previewPath ($($users.Count) signatures)"

if (-not $Apply) {
    Write-Host 'Preview only. Nothing was changed in Gmail. Add -Apply to push.'
    return
}

$assetBase = "$($config.AssetBaseUrl)".TrimEnd('/')
$ok = 0; $failed = @()
foreach ($u in $users) {
    $html = Render-Signature $u $assetBase
    $who = if ($publicLog) { "roster row $($u.RosterRow)" } else { $u.Email }
    if ($html.Length -gt 10000) { $failed += "$who (signature is $($html.Length) chars; Gmail's limit is 10,000)"; continue }
    $file = Join-Path (Join-Path $OutDir 'deploy') "$($u.Email).html"
    [IO.File]::WriteAllText($file, $html, $utf8)

    $ErrorActionPreference = 'Continue'
    $output = & $GamPath user $u.Email signature htmlfile $file 2>&1 | ForEach-Object { "$_" }
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'

    $detail = $output -join ' '
    if ($publicLog) { $detail = Hide-Addresses $detail }
    if ($code -eq 0) { $ok++; if (-not $publicLog) { Write-Host "OK      $who" } }
    else { $failed += "${who}: $detail"; Write-Host "FAILED  $who" -ForegroundColor Red }
}

Write-Host "`nUpdated $ok of $($users.Count) signatures."
if ($failed) { Write-Host 'Failures:' -ForegroundColor Red; $failed | ForEach-Object { Write-Host "  $_" } ; exit 1 }
