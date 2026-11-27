<#
.SYNOPSIS
    Non-destructive Windows PowerShell 5.1+ installer for Global Learning System.
.DESCRIPTION
    Validates the source package, inspects every path component from filesystem
    root to destination for symbolic links, junctions, and reparse points,
    protects personal files even with -Yes, creates hash-verified timestamped
    backups before replacement, and always emits a transaction/recovery report.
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

$script:OperationLog = New-Object System.Collections.Generic.List[string]
$script:CreatedFiles = New-Object System.Collections.Generic.List[string]
$script:BackupPairs  = New-Object System.Collections.Generic.List[hashtable]
$script:Failed       = $false
$script:FailureInfo  = ""
$script:ExitCode     = 0

function Record-Op {
    param([string]$Entry)
    $script:OperationLog.Add($Entry)
}

function Assert-NoReparseChain {
    param(
        [Parameter(Mandatory = $true)]
        [string]$FullPath,
        [switch]$ExpectDirectoryIfPresent
    )

    $normalized = $FullPath.TrimEnd('\')
    if ($normalized -match '^[A-Za-z]:$') {
        $normalized = "$normalized\"
    }
    $root = [System.IO.Path]::GetPathRoot($normalized)
    if ([string]::IsNullOrWhiteSpace($root)) {
        throw "Path inspection failed (empty filesystem root): $FullPath"
    }

    $remainder = $normalized.Substring($root.Length).TrimStart('\')
    $parts = @()
    if (-not [string]::IsNullOrWhiteSpace($remainder)) {
        $parts = $remainder -split '\\'
    }

    $candidates = New-Object System.Collections.Generic.List[string]
    $candidates.Add($root)
    $curr = $root.TrimEnd('\')
    foreach ($part in $parts) {
        if ([string]::IsNullOrWhiteSpace($part)) { continue }
        $curr = "$curr\$part"
        $candidates.Add($curr)
    }

    foreach ($comp in $candidates) {
        $exists = $false
        try {
            $exists = Test-Path -LiteralPath $comp
        } catch {
            throw "Path inspection failed for '$comp': $($_.Exception.Message)"
        }
        if ($exists) {
            $item = $null
            try {
                $item = Get-Item -LiteralPath $comp -Force
            } catch {
                throw "Failed to inspect attributes of '$comp': $($_.Exception.Message)"
            }
            if ($null -eq $item) {
                throw "Failed to inspect attributes of '$comp' (null item)."
            }
            if ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
                throw "Unsafe path component rejected (symbolic link, junction, or reparse point at '$comp')"
            }
            if ($ExpectDirectoryIfPresent -and (-not $item.PSIsContainer)) {
                throw "Unsafe target rejected (exists as a file instead of directory): $comp"
            }
        }
    }
}

function Assert-CanonicalContainment {
    param(
        [string]$TargetRoot,
        [string]$CandidatePath
    )
    $canonRoot = [System.IO.Path]::GetFullPath($TargetRoot).TrimEnd('\')
    $canonCand = [System.IO.Path]::GetFullPath($CandidatePath)
    $prefix = "$canonRoot\"
    if (-not ($canonCand.Equals($canonRoot, [System.StringComparison]::OrdinalIgnoreCase) -or
              $canonCand.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase))) {
        throw "Path escapes canonical target directory '$canonRoot': $canonCand"
    }
    return $canonCand
}

function Resolve-SafeTargetDir {
    param([string]$Requested)
    if ([string]::IsNullOrWhiteSpace($Requested)) {
        if ([string]::IsNullOrWhiteSpace($env:USERPROFILE)) {
            throw "UNRESOLVED_PATH: USERPROFILE is empty."
        }
        $Requested = Join-Path $env:USERPROFILE ".gemini\config"
    }
    if ($Requested.StartsWith("\\") -or $Requested.StartsWith("//")) {
        throw "Unsafe TargetDir rejected (UNC/device path not permitted): $Requested"
    }
    if ($Requested -match '(^|[\\/])\.\.([\\/]|$)') {
        throw "Unsafe TargetDir rejected (path traversal '..'): $Requested"
    }
    if ($Requested -match '^[A-Za-z]:\\?$' -or $Requested -eq "\" -or $Requested -eq "/") {
        throw "Unsafe TargetDir rejected (filesystem root): $Requested"
    }

    $full = [System.IO.Path]::GetFullPath($Requested).TrimEnd('\')
    if ($full.StartsWith("\\")) {
        throw "Unsafe TargetDir rejected (UNC/device path not permitted): $full"
    }
    if ($full -match '^[A-Za-z]:$') {
        throw "Unsafe TargetDir rejected (filesystem root): $full"
    }
    if (-not ([System.IO.Path]::IsPathRooted($full))) {
        throw "Unsafe TargetDir rejected (not rooted): $full"
    }

    Assert-NoReparseChain -FullPath $full -ExpectDirectoryIfPresent
    return $full
}

function Ensure-SafeDirectory {
    param(
        [string]$TargetRoot,
        [string]$DirPath
    )
    $canonDir = Assert-CanonicalContainment -TargetRoot $TargetRoot -CandidatePath $DirPath
    Assert-NoReparseChain -FullPath $canonDir -ExpectDirectoryIfPresent

    $rootTrim = $TargetRoot.TrimEnd('\')
    if ($canonDir.Equals($rootTrim, [System.StringComparison]::OrdinalIgnoreCase)) {
        if (-not (Test-Path -LiteralPath $rootTrim)) {
            New-Item -ItemType Directory -Path $rootTrim -Force | Out-Null
            Assert-NoReparseChain -FullPath $rootTrim -ExpectDirectoryIfPresent
        }
        return
    }

    $rel = $canonDir.Substring($rootTrim.Length).TrimStart('\')
    $curr = $rootTrim
    if (-not (Test-Path -LiteralPath $curr)) {
        New-Item -ItemType Directory -Path $curr -Force | Out-Null
        Assert-NoReparseChain -FullPath $curr -ExpectDirectoryIfPresent
    }
    foreach ($seg in ($rel -split '\\')) {
        if ([string]::IsNullOrWhiteSpace($seg)) { continue }
        $curr = Join-Path $curr $seg
        if (Test-Path -LiteralPath $curr) {
            Assert-NoReparseChain -FullPath $curr -ExpectDirectoryIfPresent
        } else {
            New-Item -ItemType Directory -Path $curr -Force | Out-Null
            Assert-NoReparseChain -FullPath $curr -ExpectDirectoryIfPresent
        }
    }
}

function Find-PythonExe {
    $candidates = @()
    $cmd = Get-Command python -ErrorAction SilentlyContinue
    if ($cmd) { $candidates += $cmd.Source }
    $pyCmd = Get-Command py -ErrorAction SilentlyContinue
    if ($pyCmd) { $candidates += $pyCmd.Source }
    foreach ($c in $candidates) {
        try {
            $out = & $c -c "import sys; assert sys.version_info >= (3, 8); print(sys.executable)" 2>$null
            if ($LASTEXITCODE -eq 0 -and $out) { return $out.Trim() }
        } catch { }
    }
    throw "No working Python interpreter found to run validate_package.py."
}

function Write-TransactionAndRecoveryReport {
    Write-Host "`n=== Operation Summary ==="
    if ($script:OperationLog.Count -eq 0) {
        Write-Host " - (No file operations executed)"
    } else {
        $script:OperationLog | ForEach-Object { Write-Host " - $_" }
    }

    if ($script:Failed) {
        Write-Host "`n=== FAILURE RECOVERY REPORT ==="
        Write-Host "Failure reason: $($script:FailureInfo)"
    } elseif (-not $DryRun) {
        Write-Host "`n=== Rollback Instructions (Current Run Only) ==="
    }

    if (-not $DryRun) {
        if ($script:BackupPairs.Count -eq 0 -and $script:CreatedFiles.Count -eq 0) {
            Write-Host "No files were created or replaced before exit."
        } else {
            Write-Host "Run these exact commands to revert only files modified or created in this run:"
            for ($i = $script:BackupPairs.Count - 1; $i -ge 0; $i--) {
                $bp = $script:BackupPairs[$i]
                $escBak = $bp.Backup.Replace("'", "''")
                $escDest = $bp.Dest.Replace("'", "''")
                Write-Host "Copy-Item -LiteralPath '$escBak' -Destination '$escDest' -Force"
            }
            for ($i = $script:CreatedFiles.Count - 1; $i -ge 0; $i--) {
                $cf = $script:CreatedFiles[$i]
                $escCf = $cf.Replace("'", "''")
                Write-Host "Remove-Item -LiteralPath '$escCf'"
            }
        }
        if (-not $script:Failed) {
            Write-Host "`nStart a new Antigravity conversation so reloaded rules and skills take effect."
        }
    }
}

try {
    $PythonExe = Find-PythonExe
    $ValidatorPath = Join-Path $RepoRoot "scripts\validate_package.py"
    Write-Host "[PRE-FLIGHT] Validating source package via $ValidatorPath ..."
    & $PythonExe $ValidatorPath --root $RepoRoot
    if ($LASTEXITCODE -ne 0) {
        throw "Source package validation failed (exit $LASTEXITCODE). Installation aborted."
    }

    $ResolvedTarget = Resolve-SafeTargetDir -Requested $TargetDir
    Write-Host "[TARGET] Mode=$Mode | DryRun=$($DryRun.IsPresent) | TargetDir=$ResolvedTarget"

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

    foreach ($m in $Mappings) {
        $src  = $m.Source
        $dest = Assert-CanonicalContainment -TargetRoot $ResolvedTarget -CandidatePath $m.Dest
        $name = $m.Name
        $destParent = Split-Path -Path $dest -Parent

        # Re-inspect entire chain up to destination parent immediately before every check/write
        Assert-NoReparseChain -FullPath $destParent -ExpectDirectoryIfPresent

        $srcHash = (Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash

        if (-not (Test-Path -LiteralPath $dest)) {
            if ($DryRun) {
                Write-Host "[DRY-RUN][NEW] $dest"
                Record-Op "DRY-RUN CREATE: $dest"
            } else {
                Ensure-SafeDirectory -TargetRoot $ResolvedTarget -DirPath $destParent
                Assert-NoReparseChain -FullPath $destParent -ExpectDirectoryIfPresent
                Copy-Item -LiteralPath $src -Destination $dest
                $script:CreatedFiles.Add($dest)
                $destHash = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
                if ($destHash -ne $srcHash) {
                    Record-Op "FAILED POST_COPY_HASH: $dest"
                    throw "Verification hash mismatch on newly created file: $dest"
                }
                Write-Host "[CREATED] $dest"
                Record-Op "CREATED: $dest"
            }
            continue
        }

        $destItem = Get-Item -LiteralPath $dest -Force
        if ($null -eq $destItem) {
            throw "Failed to inspect destination file '$dest'."
        }
        if ($destItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
            throw "Unsafe destination file rejected (symlink/reparse point): $dest"
        }
        if ($destItem.PSIsContainer) {
            throw "Unsafe destination rejected (directory exists where file expected): $dest"
        }

        $existingHash = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
        if ($existingHash -eq $srcHash) {
            Write-Host "[IDENTICAL][SKIP] $dest"
            Record-Op "SKIP_IDENTICAL: $dest"
            continue
        }

        if ($ProtectedFiles -contains $name) {
            Write-Warning "[PROTECTED][PRESERVED] $dest exists and differs. Preserved byte-for-byte (never overwritten automatically). Merge changes manually from: $src"
            Record-Op "PROTECTED_SKIP: $dest"
            continue
        }

        $approved = $false
        if ($Yes) {
            $approved = $true
        } elseif ($DryRun) {
            Write-Host "[DRY-RUN][MODIFIED] Would prompt before backup (.bak.$Timestamp) and replacement: $dest"
            Record-Op "DRY-RUN PROMPT_REPLACE: $dest"
            continue
        } else {
            $reply = Read-Host "Modified file exists at '$dest'. Back up and replace? [y/N]"
            if ($reply -match '^[Yy]$') { $approved = $true }
        }

        if (-not $approved) {
            Write-Host "[SKIPPED] $dest"
            Record-Op "USER_SKIPPED: $dest"
            continue
        }

        $backupPath = Assert-CanonicalContainment -TargetRoot $ResolvedTarget -CandidatePath "$dest.bak.$Timestamp"
        if ($DryRun) {
            Write-Host "[DRY-RUN][BACKUP+REPLACE] $dest -> $backupPath"
            Record-Op "DRY-RUN BACKUP_AND_REPLACE: $dest"
            continue
        }

        Assert-NoReparseChain -FullPath $destParent -ExpectDirectoryIfPresent
        if (Test-Path -LiteralPath $backupPath) {
            Record-Op "FAILED BACKUP_COLLISION: $backupPath"
            throw "Backup destination already exists or is unsafe: '$backupPath'. Aborting without modifying destination."
        }
        Copy-Item -LiteralPath $dest -Destination $backupPath
        if (-not (Test-Path -LiteralPath $backupPath)) {
            Record-Op "FAILED BACKUP_CREATE: $dest"
            throw "Backup creation failed for '$dest'. Aborting without modifying destination."
        }
        $bakHash = (Get-FileHash -LiteralPath $backupPath -Algorithm SHA256).Hash
        if ($bakHash -ne $existingHash) {
            Record-Op "FAILED BACKUP_HASH: $backupPath"
            throw "Backup hash verification failed for '$backupPath'. Aborting without modifying destination."
        }
        Record-Op "BACKUP_VERIFIED: $backupPath"

        Copy-Item -LiteralPath $src -Destination $dest -Force
        $newHash = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
        if ($newHash -ne $srcHash) {
            $script:BackupPairs.Add(@{ Dest = $dest; Backup = $backupPath })
            Record-Op "FAILED POST_COPY_HASH: $dest (backup: $backupPath)"
            throw "Post-copy hash verification failed for '$dest'. Backup preserved at '$backupPath'."
        }
        Write-Host "[UPDATED] $dest (backup: $backupPath)"
        $script:BackupPairs.Add(@{ Dest = $dest; Backup = $backupPath })
        Record-Op "UPDATED: $dest (backup: $backupPath)"
    }
} catch {
    $script:Failed = $true
    $script:FailureInfo = $_.Exception.Message
    $script:ExitCode = 1
    Write-Error $script:FailureInfo
} finally {
    Write-TransactionAndRecoveryReport
}

if ($script:ExitCode -ne 0) {
    exit $script:ExitCode
}
