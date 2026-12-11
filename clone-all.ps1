# Dong bo repo GitHub ve D:\Project.
# - Repo da co so (vd "04-NOC"): clone neu chua co thu muc.
# - Repo moi chua co so: gan so tiep theo, doi ten tren GitHub cho khop, roi clone.
$ErrorActionPreference = 'Stop'
$gh = "$env:USERPROFILE\tools\gh\bin\gh.exe"
$dest = 'D:\Project'

& $gh auth status
if ($LASTEXITCODE -ne 0) { Write-Host 'Chua dang nhap GitHub CLI. Chay: gh auth login' -ForegroundColor Red; exit 1 }

$json = (& $gh repo list --limit 1000 --json nameWithOwner,name,createdAt,owner) -join "`n"
$repos = @((ConvertFrom-Json $json) | ForEach-Object { $_ }) | Sort-Object { [datetime]$_.createdAt }

$max = 0
foreach ($r in $repos) { if ($r.name -match '^(\d+)-') { $max = [Math]::Max($max, [int]$Matches[1]) } }

foreach ($r in $repos) {
    $name = $r.name
    if ($name -notmatch '^\d+-') {
        $max++
        $newName = "{0:D2}-{1}" -f $max, $name
        Write-Host "Repo moi: doi ten $name -> $newName tren GitHub" -ForegroundColor Magenta
        & $gh repo rename $newName -R $r.nameWithOwner --yes
        if ($LASTEXITCODE -ne 0) { Write-Host "Loi doi ten $name, bo qua" -ForegroundColor Red; continue }
        $name = $newName
    }
    $folder = Join-Path $dest $name
    if (Test-Path $folder) { Write-Host "Da co: $name" -ForegroundColor DarkGray; continue }
    Write-Host "Clone $name -> $folder" -ForegroundColor Cyan
    & $gh repo clone "$($r.owner.login)/$name" $folder
}

Write-Host "`nHoan tat." -ForegroundColor Green
Get-ChildItem $dest -Directory | Select-Object Name
