param(
    [string]$RepoPath = "c:\Users\ASUS\Documents\Code\Roblox Development\Test-map",
    [string]$Branch = "main"
)

$ErrorActionPreference = "Stop"
if (-not (Test-Path $RepoPath)) { exit 1 }
Set-Location -LiteralPath $RepoPath

$logFile = Join-Path $RepoPath ".git\auto-pull.log"
function Write-Log([string]$msg) {
    $ts = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    Add-Content -LiteralPath $logFile -Value "[$ts] $msg"
    if ((Test-Path $logFile) -and (Get-Item $logFile).Length -gt 262144) {
        $tail = Get-Content -LiteralPath $logFile -Tail 200
        Set-Content -LiteralPath $logFile -Value $tail
    }
}

# Skip if another git operation (merge/rebase/index.lock) is in progress
if (Test-Path (Join-Path $RepoPath ".git\index.lock")) {
    Write-Log "SKIP: .git/index.lock exists"
    exit 0
}

# Only auto-pull on the target branch
$currentBranch = (git rev-parse --abbrev-ref HEAD 2>$null).Trim()
if ($currentBranch -ne $Branch) {
    Write-Log "SKIP: current branch is '$currentBranch' (expected '$Branch')"
    exit 0
}

# Protect uncommitted local changes from being overwritten
$dirty = git status --porcelain 2>$null
if ($dirty) {
    Write-Log "SKIP: working tree has uncommitted changes"
    exit 0
}

git fetch origin $Branch --quiet 2>$null
if ($LASTEXITCODE -ne 0) {
    Write-Log "WARN: git fetch failed (offline or auth issue)"
    exit 0
}

$localHead = (git rev-parse HEAD 2>$null).Trim()
$remoteHead = (git rev-parse "origin/$Branch" 2>$null).Trim()

if ($localHead -and $remoteHead -and ($localHead -ne $remoteHead)) {
    $pullOut = git pull --ff-only origin $Branch 2>&1
    if ($LASTEXITCODE -eq 0) {
        $newHead = (git rev-parse --short HEAD 2>$null).Trim()
        Write-Log "PULLED: updated to $newHead ($($pullOut -join ' '))"
    } else {
        Write-Log "WARN: ff-only pull failed (diverged): $($pullOut -join ' ')"
    }
}
