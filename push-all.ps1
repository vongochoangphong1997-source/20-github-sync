# DAY LEN: commit va push thay doi cua tat ca repo GitHub cua ban trong D:\Project.
# - Repo co thay doi -> git add -A (theo .gitignore), commit, push len GitHub cua ban.
# - Repo co commit chua push -> push.
# - An toan: KHONG force push. Neu GitHub co commit moi hon -> bao loi, chay pull-all.ps1 truoc.
# - Chan file nhay cam (.env, key, credentials...) va file > 100MB (GitHub tu choi).
# Cach chay:  .\push-all.ps1                      (commit message mac dinh: "Auto sync <ngay gio>")
#             .\push-all.ps1 -Message "noi dung"   (tu dat commit message)
#             .\push-all.ps1 -DryRun               (chi xem se lam gi, khong commit/push)
param(
    [string]$Dest = 'D:\Project',
    [string]$Owner = 'vongochoangphong1997-source',
    [string]$Message = "Auto sync $(Get-Date -Format 'yyyy-MM-dd HH:mm')",
    [switch]$DryRun
)
$ErrorActionPreference = 'Continue'

# File nhay cam khong bao gio tu commit
$secretPattern = '(^|/)(\.env(\..+)?|.*\.(pem|key|pfx|p12)|id_rsa.*|id_ed25519.*|credentials.*\.json|secrets?\..+|.*\.kdbx)$'
$safeEnvPattern = '\.env\.(example|sample|template)$'
$maxBytes = 100MB

function Invoke-Git {
    param([string]$Repo, [string[]]$GitArgs)
    $out = & git -C $Repo @GitArgs 2>&1 | ForEach-Object { "$_" }
    [pscustomobject]@{ Code = $LASTEXITCODE; Text = ($out -join "`n").Trim() }
}

function Get-MyRemote {
    param([string]$Repo)
    $pattern = "github\.com[:/]$([regex]::Escape($Owner))/"
    foreach ($r in (Invoke-Git $Repo @('remote')).Text -split "`n") {
        $r = $r.Trim()
        if ($r -and (Invoke-Git $Repo @('remote', 'get-url', $r)).Text -match $pattern) { return $r }
    }
    return $null
}

$results = @()
$repos = Get-ChildItem $Dest -Directory | Where-Object { Test-Path (Join-Path $_.FullName '.git') }

foreach ($dir in $repos) {
    $name = $dir.Name
    $path = $dir.FullName
    $remote = Get-MyRemote $path
    if (-not $remote) { continue }   # repo cua nguoi khac (vd n8n) -> khong dong vao

    $branch = (Invoke-Git $path @('branch', '--show-current')).Text
    if (-not $branch) {
        Write-Host "=== $name`n  Dang o detached HEAD -> bo qua" -ForegroundColor Yellow
        $results += [pscustomobject]@{ Repo = $name; KetQua = 'Bo qua (detached HEAD)' }
        continue
    }

    $dirty = (Invoke-Git $path @('status', '--porcelain')).Text
    $null = Invoke-Git $path @('fetch', '--quiet', $remote, $branch)
    $remoteRef = "$remote/$branch"
    $remoteExists = (Invoke-Git $path @('rev-parse', '--verify', '--quiet', $remoteRef)).Code -eq 0
    $ahead = if ($remoteExists) { [int](Invoke-Git $path @('rev-list', '--count', "$remoteRef..HEAD")).Text } else { 1 }

    if (-not $dirty -and $ahead -eq 0) {
        $results += [pscustomobject]@{ Repo = $name; KetQua = 'Khong co gi de day' }
        continue
    }

    Write-Host "=== $name" -ForegroundColor Cyan

    # --- Commit thay doi ---
    if ($dirty) {
        $files = @((Invoke-Git $path @('-c', 'core.quotepath=off', 'ls-files', '--modified', '--others', '--exclude-standard')).Text -split "`n" | Where-Object { $_ })

        $secrets = @($files | Where-Object { $_ -match $secretPattern -and $_ -notmatch $safeEnvPattern })
        if ($secrets) {
            Write-Host "  Co file nhay cam, KHONG commit:`n    $($secrets -join "`n    ")`n  -> Them vao .gitignore hoac xoa roi chay lai." -ForegroundColor Red
            $results += [pscustomobject]@{ Repo = $name; KetQua = 'Bo qua (co file nhay cam)' }
            continue
        }

        $big = @($files | Where-Object { $f = Join-Path $path $_; (Test-Path $f -PathType Leaf) -and (Get-Item $f).Length -gt $maxBytes })
        if ($big) {
            Write-Host "  Co file > 100MB (GitHub se tu choi):`n    $($big -join "`n    ")`n  -> Them vao .gitignore roi chay lai." -ForegroundColor Red
            $results += [pscustomobject]@{ Repo = $name; KetQua = 'Bo qua (file > 100MB)' }
            continue
        }

        Write-Host "  $($files.Count) file thay doi:" -ForegroundColor Gray
        $files | Select-Object -First 15 | ForEach-Object { Write-Host "    $_" -ForegroundColor DarkGray }
        if ($files.Count -gt 15) { Write-Host "    ... va $($files.Count - 15) file khac" -ForegroundColor DarkGray }

        if ($DryRun) {
            $results += [pscustomobject]@{ Repo = $name; KetQua = "[DryRun] se commit $($files.Count) file va push" }
            continue
        }

        $null = Invoke-Git $path @('add', '-A')
        $commit = Invoke-Git $path @('commit', '-m', $Message)
        if ($commit.Code -ne 0) {
            Write-Host "  LOI commit:`n$($commit.Text)" -ForegroundColor Red
            $results += [pscustomobject]@{ Repo = $name; KetQua = 'LOI commit' }
            continue
        }
        Write-Host "  Da commit: $Message" -ForegroundColor Green
    } elseif ($DryRun) {
        $results += [pscustomobject]@{ Repo = $name; KetQua = "[DryRun] se push $ahead commit" }
        continue
    }

    # --- Push ---
    $hasUpstream = (Invoke-Git $path @('rev-parse', '--abbrev-ref', '--symbolic-full-name', '@{u}')).Code -eq 0
    $pushArgs = @('push', $remote, "HEAD:refs/heads/$branch")
    if (-not $hasUpstream) { $pushArgs = @('push', '-u', $remote, $branch) }
    $push = Invoke-Git $path $pushArgs

    if ($push.Code -ne 0) {
        if ($push.Text -match 'rejected|fetch first|non-fast-forward') {
            Write-Host '  GitHub co commit moi hon may nay -> chay pull-all.ps1 truoc (neu bi xung dot thi xu ly bang tay).' -ForegroundColor Red
            $results += [pscustomobject]@{ Repo = $name; KetQua = 'LOI push (GitHub moi hon, can pull truoc)' }
        } else {
            Write-Host "  LOI push:`n$($push.Text)" -ForegroundColor Red
            $results += [pscustomobject]@{ Repo = $name; KetQua = 'LOI push (xem log o tren)' }
        }
        continue
    }
    Write-Host "  Da push len $remote/$branch" -ForegroundColor Green
    $results += [pscustomobject]@{ Repo = $name; KetQua = 'Da day len' }
}

Write-Host "`nTong ket DAY LEN:" -ForegroundColor Green
$results | Format-Table -AutoSize
