<#
.SYNOPSIS
    Non-destructive Windows PowerShell 5.1+ installer for Global Learning System.
.DESCRIPTION
    Validates the source package, inspects destination conflicts file-by-file,
    preserves protected personal files and unknown user files, creates verified
    timestamped backups before any replacement, and prints rollback instructions.
#>
[CmdletBinding()]
param(
    [switch]$DryRun,
    [ValidateSet("plugin", "skills-only")]
    [string]$Mode = "plugin",
    [string]$TargetDir = "",
    [switch]$Yes
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$ProtectedFiles = @("learning_index.md", "learning_history.md", "project_profiles.md")
$Timestamp = Get-Date -Format "yyyyMMdd_HHmmss"

function Resolve-SafeTargetDir {
    param([string]$Requested)
    if ([string]::IsNullOrWhiteSpace($Requested)) {
        if ([string]::IsNullOrWhiteSpace($env:USERPROFILE)) {
            throw "UNRESOLVED_PATH: USERPROFILE is empty."
        }
        $Requested = Join-Path $env:USERPROFILE ".gemini\config"
    }
    if ($Requested -match '(^|[\\/])\.\.([\\/]|$)') {
        throw "Unsafe TargetDir rejected (path traversal '..'): $Requested"
    }
    if ($Requested -match '^[A-Za-z]:\\?$' -or $Requested -eq "\" -or $Requested -eq "/") {
        throw "Unsafe TargetDir rejected (filesystem root): $Requested"
    }
    $full = [System.IO.Path]::GetFullPath($Requested)
    # Inspect existing path components for symlinks / Windows reparse points
    $probe = $full
    while ($probe -and -not (Test-Path -LiteralPath $probe)) {
        $parent = Split-Path -Path $probe -Parent
        if ($parent -eq $probe) { break }
        $probe = $parent
    }
    if ($probe -and (Test-Path -LiteralPath $probe)) {
        $item = Get-Item -LiteralPath $probe -Force
        if ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
            throw "Unsafe TargetDir rejected (symlink/junction/reparse point at '$probe')"
        }
    }
    return $full
}

function Find-PythonExe {
    $candidates = @()
    $cmd = Get-Command python -ErrorAction SilentlyContinue
    if ($cmd) { $candidates += $cmd.Source }
    $pyCmd = Get-Command py -ErrorAction SilentlyContinue
    if ($pyCmd) { $candidates += $pyCmd.Source }
    foreach ($c in $candidates) {
        try {
            $out = & $c -c "import sys; print(sys.executable)" 2>$null
            if ($LASTEXITCODE -eq 0 -and $out) { return $out.Trim() }
        } catch { }
    }
    throw "No working Python interpreter found to run validate_package.py."
}

$PythonExe = Find-PythonExe
$ValidatorPath = Join-Path $RepoRoot "scripts\validate_package.py"
Write-Host "[PRE-FLIGHT] Validating source package via $ValidatorPath ..."
& $PythonExe $ValidatorPath --root $RepoRoot
if ($LASTEXITCODE -ne 0) {
    throw "Source package validation failed (exit $LASTEXITCODE). Installation aborted."
}

$ResolvedTarget = Resolve-SafeTargetDir -Requested $TargetDir
Write-Host "[TARGET] Mode=$Mode | DryRun=$($DryRun.IsPresent) | TargetDir=$ResolvedTarget"

# Build exact source -> destination file pairs
$Mappings = New-Object System.Collections.Generic.List[hashtable]

function Add-TreeMapping {
    param([string]$SrcBase, [string]$DestBase)
    $srcFull = Join-Path $RepoRoot $SrcBase
    Get-ChildItem -LiteralPath $srcFull -Recurse -File | Sort-Object FullName | ForEach-Object {
        $rel = $_.FullName.Substring($srcFull.Length).TrimStart('\', '/')
        $Mappings.Add(@{
            Source = $_.FullName
            Dest   = (Join-Path $DestBase $rel)
            Name   = $_.Name
        })
    }
}

if ($Mode -eq "plugin") {
    Add-TreeMapping -SrcBase "plugins\continuous-learning" -DestBase (Join-Path $ResolvedTarget "plugins\continuous-learning")
    Add-TreeMapping -SrcBase "plugins\engineering-guardrails" -DestBase (Join-Path $ResolvedTarget "plugins\engineering-guardrails")
    Add-TreeMapping -SrcBase "skills" -DestBase (Join-Path $ResolvedTarget "skills")
} else {
    Add-TreeMapping -SrcBase "skills" -DestBase (Join-Path $ResolvedTarget "skills")
    Add-TreeMapping -SrcBase "plugins\continuous-learning\skills\continuous-learning" -DestBase (Join-Path $ResolvedTarget "skills\continuous-learning")
}

$OperationLog = New-Object System.Collections.Generic.List[string]
$CreatedFiles = New-Object System.Collections.Generic.List[string]
$BackupPairs  = New-Object System.Collections.Generic.List[hashtable]

foreach ($m in $Mappings) {
    $src  = $m.Source
    $dest = $m.Dest
    $name = $m.Name
    $srcHash = (Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash

    if (-not (Test-Path -LiteralPath $dest)) {
        if ($DryRun) {
            Write-Host "[DRY-RUN][NEW] $dest"
            $OperationLog.Add("DRY-RUN CREATE: $dest")
        } else {
            $parentDir = Split-Path -Path $dest -Parent
            if (-not (Test-Path -LiteralPath $parentDir)) {
                New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
            }
            Copy-Item -LiteralPath $src -Destination $dest
            $destHash = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
            if ($destHash -ne $srcHash) {
                throw "Verification hash mismatch on newly created file: $dest"
            }
            Write-Host "[CREATED] $dest"
            $CreatedFiles.Add($dest)
            $OperationLog.Add("CREATED: $dest")
        }
        continue
    }

    $destItem = Get-Item -LiteralPath $dest -Force
    if ($destItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
        throw "Unsafe destination file (symlink/reparse point): $dest"
    }

    $existingHash = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
    if ($existingHash -eq $srcHash) {
        Write-Host "[IDENTICAL][SKIP] $dest"
        $OperationLog.Add("SKIP_IDENTICAL: $dest")
        continue
    }

    if ($ProtectedFiles -contains $name) {
        Write-Warning "[PROTECTED][PRESERVED] $dest exists and differs. Preserved byte-for-byte (never overwritten automatically). Merge changes manually from: $src"
        $OperationLog.Add("PROTECTED_SKIP: $dest")
        continue
    }

    $approved = $false
    if ($Yes) {
        $approved = $true
    } elseif ($DryRun) {
        Write-Host "[DRY-RUN][MODIFIED] Would prompt before backup (.bak.$Timestamp) and replacement: $dest"
        $OperationLog.Add("DRY-RUN PROMPT_REPLACE: $dest")
        continue
    } else {
        $reply = Read-Host "Modified file exists at '$dest'. Back up and replace? [y/N]"
        if ($reply -match '^[Yy]$') { $approved = $true }
    }

    if (-not $approved) {
        Write-Host "[SKIPPED] $dest"
        $OperationLog.Add("USER_SKIPPED: $dest")
        continue
    }

    $backupPath = "$dest.bak.$Timestamp"
    if ($DryRun) {
        Write-Host "[DRY-RUN][BACKUP+REPLACE] $dest -> $backupPath"
        $OperationLog.Add("DRY-RUN BACKUP_AND_REPLACE: $dest")
        continue
    }

    Copy-Item -LiteralPath $dest -Destination $backupPath
    if (-not (Test-Path -LiteralPath $backupPath)) {
        throw "Backup creation failed for '$dest'. Aborting without modifying destination."
    }
    $bakHash = (Get-FileHash -LiteralPath $backupPath -Algorithm SHA256).Hash
    if ($bakHash -ne $existingHash) {
        throw "Backup hash verification failed for '$backupPath'. Aborting without modifying destination."
    }

    Copy-Item -LiteralPath $src -Destination $dest -Force
    $newHash = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
    if ($newHash -ne $srcHash) {
        throw "Post-copy hash verification failed for '$dest'. Backup preserved at '$backupPath'."
    }
    Write-Host "[UPDATED] $dest (backup: $backupPath)"
    $BackupPairs.Add(@{ Dest = $dest; Backup = $backupPath })
    $OperationLog.Add("UPDATED: $dest (backup: $backupPath)")
}

Write-Host "`n=== Operation Summary ==="
$OperationLog | ForEach-Object { Write-Host " - $_" }

if (-not $DryRun) {
    Write-Host "`n=== Rollback Instructions (Current Run Only) ==="
    if ($BackupPairs.Count -eq 0 -and $CreatedFiles.Count -eq 0) {
        Write-Host "No files were created or modified."
    } else {
        foreach ($bp in $BackupPairs) {
            Write-Host "Copy-Item -LiteralPath '$($bp.Backup)' -Destination '$($bp.Dest)' -Force"
        }
        foreach ($cf in $CreatedFiles) {
            Write-Host "Remove-Item -LiteralPath '$cf'"
        }
    }
    Write-Host "`nStart a new Antigravity conversation so reloaded rules and skills take effect."
}
