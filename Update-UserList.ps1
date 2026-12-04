# Pulls every user from Google Workspace and merges them into users.csv.
# Existing rows keep your edits (Name, Title, Volunteer, Phone, Skip); new users are added with their directory name
# and Volunteer=yes (set it to no for paid staff, whose title then shows without "(Volunteer)");
# users who no longer exist are dropped. Suspended users are added with Skip=yes.
#
#   powershell -ExecutionPolicy Bypass -File .\Update-UserList.ps1

param(
    [string]$UsersCsv = (Join-Path $PSScriptRoot 'users.csv'),
    [string]$GamPath = (Join-Path $PSScriptRoot '..\GAM7\gam.exe')
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path $GamPath)) { $GamPath = 'gam' }

$tmp = [IO.Path]::GetTempFileName()
try {
    # GAM writes progress to stderr; Windows PowerShell treats that as an error under 'Stop'.
    $ErrorActionPreference = 'Continue'
    & $GamPath redirect csv $tmp print users fields primaryemail,name,suspended 2>$null
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($code -ne 0) { throw "gam print users failed (exit $code)" }
    $directory = Import-Csv $tmp
} finally { Remove-Item $tmp -ErrorAction SilentlyContinue }

$existing = @{}
if (Test-Path $UsersCsv) {
    foreach ($row in Import-Csv $UsersCsv) { $existing[$row.Email.ToLower()] = $row }
}

$added = 0
$rows = foreach ($u in $directory | Sort-Object primaryEmail) {
    $key = $u.primaryEmail.ToLower()
    $old = $existing[$key]
    if ($old) {
        $existing.Remove($key)
        $vol = if ($old.PSObject.Properties['Volunteer'] -and $old.Volunteer) { $old.Volunteer } else { 'yes' }
        [pscustomobject]@{ Email = $u.primaryEmail; Name = $old.Name; Title = $old.Title; Volunteer = $vol; Phone = $old.Phone; Skip = $old.Skip }
    } else {
        $added++
        [pscustomobject]@{
            Email = $u.primaryEmail
            Name  = $u.'name.fullName'
            Title = ''
            Volunteer = 'yes'
            Phone = ''
            Skip  = $(if ($u.suspended -eq 'True') { 'yes' } else { '' })
        }
    }
}

foreach ($gone in $existing.Keys) { Write-Warning "Dropped $gone (no longer in Google Workspace)" }
$rows | Export-Csv $UsersCsv -NoTypeInformation -Encoding UTF8
Write-Host "users.csv: $(@($rows).Count) users ($added new). Fill in Title (and Phone if wanted) for each, then run Deploy-Signatures.ps1."
