# LAY XUONG: dong bo tat ca repo GitHub cua ban ve D:\Project.
# - Repo chua co tren may -> tu clone ve.
# - Repo da co -> pull ban moi nhat tu GitHub cua ban (chi fast-forward, khong bao gio tu merge/ghi de code).
# - Repo co thay doi chua commit -> bo qua (them -IncludeDirty de van pull).
# - Tu sua loi cache commit-graph neu git bao loi.
# Cach chay:  .\pull-all.ps1            (hoac chuot phai -> Run with PowerShell)
param(
    [string]$Dest = 'D:\Project',
    [string]$Owner = 'vongochoangphong1997-source',
    [switch]$IncludeDirty
)
$ErrorActionPreference = 'Continue'
$gh = "$env:USERPROFILE\tools\gh\bin\gh.exe"
if (-not (Test-Path $gh)) { $gh = 'gh' }

function Invoke-Git {
    param([string]$Repo, [string[]]$GitArgs)
    $out = & git -C $Repo @GitArgs 2>&1 | ForEach-Object { "$_" }
    [pscustomobject]@{ Code = $LASTEXITCODE; Text = ($out -join "`n").Trim() }
}

# Ten remote tro toi GitHub cua ban (thuong la origin; voi repo fork co the la "fork")
function Get-MyRemote {
    param([string]$Repo)
    $pattern = "github\.com[:/]$([regex]::Escape($Owner))/"
    foreach ($r in (Invoke-Git $Repo @('remote')).Text -split "`n") {
        $r = $r.Trim()
        if ($r -and (Invoke-Git $Repo @('remote', 'get-url', $r)).Text -match $pattern) { return $r }
    }
    return $null
}

function Repair-CommitGraph {
    param([string]$Repo)
    $info = Join-Path $Repo '.git\objects\info'
    Remove-Item (Join-Path $info 'commit-graphs') -Recurse -Force -Confirm:$false -ErrorAction SilentlyContinue
    Remove-Item (Join-Path $info 'commit-graph') -Force -Confirm:$false -ErrorAction SilentlyContinue
    $null = Invoke-Git $Repo @('commit-graph', 'write', '--reachable')
}

$results = @()

# --- 1. Clone repo chua co tren may ---
$json = (& $gh repo list $Owner --limit 1000 --json name,url) -join "`n"
if ($LASTEXITCODE -ne 0) {
    Write-Host 'Khong lay duoc danh sach repo. Kiem tra dang nhap: gh auth login' -ForegroundColor Red
    exit 1
}
$ghRepos = @((ConvertFrom-Json $json) | ForEach-Object { $_ })   # PS 5.1: tach mang JSON thanh tung phan tu

# Repo da co tren may (theo URL remote, vi ten thu muc co the khac ten repo)
$localUrls = @{}
$localRepos = Get-ChildItem $Dest -Directory | Where-Object { Test-Path (Join-Path $_.FullName '.git') }
foreach ($dir in $localRepos) {
    foreach ($line in (Invoke-Git $dir.FullName @('remote', '-v')).Text -split "`n") {
        if ($line -match "github\.com[:/]$([regex]::Escape($Owner))/([^\s]+?)(\.git)?\s") { $localUrls[$Matches[1].ToLower()] = $true }
    }
}

foreach ($r in $ghRepos) {
    if ($localUrls.ContainsKey($r.name.ToLower())) { continue }
    $folder = Join-Path $Dest $r.name
    if (Test-Path $folder) {
        Write-Host "=== $($r.name): thu muc da ton tai nhung khong phai repo nay -> bo qua" -ForegroundColor Yellow
        $results += [pscustomobject]@{ Repo = $r.name; KetQua = 'Bo qua (trung ten thu muc)' }
        continue
    }
    Write-Host "=== $($r.name): chua co -> clone" -ForegroundColor Cyan
    & git clone "$($r.url).git" $folder 2>&1 | ForEach-Object { "  $_" }
    $results += [pscustomobject]@{ Repo = $r.name; KetQua = $(if ($LASTEXITCODE -eq 0) { 'Clone moi' } else { 'LOI clone' }) }
}

# --- 2. Pull repo da co ---
foreach ($dir in $localRepos) {
    $name = $dir.Name
    $path = $dir.FullName
    $remote = Get-MyRemote $path
    if (-not $remote) { continue }   # repo cua nguoi khac (vd n8n) -> khong dong vao

    Write-Host "=== $name" -ForegroundColor Cyan

    $branch = (Invoke-Git $path @('branch', '--show-current')).Text
    if (-not $branch) {
        Write-Host '  Dang o detached HEAD -> bo qua' -ForegroundColor Yellow
        $results += [pscustomobject]@{ Repo = $name; KetQua = 'Bo qua (detached HEAD)' }
        continue
    }

    $dirty = (Invoke-Git $path @('status', '--porcelain')).Text
    if ($dirty -and -not $IncludeDirty) {
        Write-Host '  Co thay doi chua commit -> bo qua' -ForegroundColor Yellow
        $results += [pscustomobject]@{ Repo = $name; KetQua = 'Bo qua (co thay doi chua commit)' }
        continue
    }

    $before = (Invoke-Git $path @('rev-parse', 'HEAD')).Text
    $pull = Invoke-Git $path @('pull', '--ff-only', $remote, $branch)

    if ($pull.Text -match 'commit-graph') {
        Write-Host '  Loi cache commit-graph -> dang sua' -ForegroundColor Yellow
        Repair-CommitGraph $path
        $pull = Invoke-Git $path @('pull', '--ff-only', $remote, $branch)
    }

    if ($pull.Code -ne 0) {
        Write-Host "  LOI:`n$($pull.Text)" -ForegroundColor Red
        $results += [pscustomobject]@{ Repo = $name; KetQua = 'LOI (xem log o tren)' }
        continue
    }

    $after = (Invoke-Git $path @('rev-parse', 'HEAD')).Text
    if ($before -eq $after) {
        Write-Host '  Da moi nhat' -ForegroundColor DarkGray
        $results += [pscustomobject]@{ Repo = $name; KetQua = 'Da moi nhat' }
    } else {
        $count = (Invoke-Git $path @('rev-list', '--count', "$before..$after")).Text
        Write-Host "  Cap nhat $count commit moi" -ForegroundColor Green
        $results += [pscustomobject]@{ Repo = $name; KetQua = "Cap nhat $count commit" }
    }
}

Write-Host "`nTong ket LAY XUONG:" -ForegroundColor Green
$results | Format-Table -AutoSize
