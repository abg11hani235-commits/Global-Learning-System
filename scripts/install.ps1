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

function Add-TrackedCreatedFile {
    param([string]$Path)
    if (-not $script:CreatedFiles.Contains($Path)) {
        $script:CreatedFiles.Add($Path)
    }
}

function Get-PathObjectState {
    param([Parameter(Mandatory = $true)][string]$LiteralPath)
    $state = @{
        Exists      = $false
        IsReparse   = $false
        IsDirectory = $false
        Item        = $null
    }
    try {
        if (Test-Path -LiteralPath $LiteralPath) {
            $state.Exists = $true
        }
    } catch {
        throw "Path inspection failed for '$LiteralPath': $($_.Exception.Message)"
    }
    try {
        $attrs = [System.IO.File]::GetAttributes($LiteralPath)
        $state.Exists = $true
        if ($attrs -band [System.IO.FileAttributes]::ReparsePoint) { $state.IsReparse = $true }
        if ($attrs -band [System.IO.FileAttributes]::Directory) { $state.IsDirectory = $true }
    } catch {
        $ex = $_.Exception
        $inner = if ($ex -is [System.Management.Automation.MethodInvocationException] -and $null -ne $ex.InnerException) { $ex.InnerException } else { $ex }
        if (($inner -isnot [System.IO.FileNotFoundException]) -and ($inner -isnot [System.IO.DirectoryNotFoundException])) {
            throw "Failed to inspect path attributes for '$LiteralPath': $($inner.Message)"
        }
    }
    if ($state.IsReparse) {
        return $state
    }
    try {
        $gi = Get-Item -LiteralPath $LiteralPath -Force -ErrorAction Stop
        if ($null -ne $gi) {
            $state.Exists = $true
            $state.Item = $gi
            if ($gi.Attributes -band [System.IO.FileAttributes]::ReparsePoint) { $state.IsReparse = $true }
            if ($gi.PSIsContainer) { $state.IsDirectory = $true }
        }
    } catch [System.Management.Automation.ItemNotFoundException] {
        # Not found via PS provider; if GetAttributes saw a dangling entry, Exists remains $true.
    } catch {
        throw "Path inspection inconclusive for '$LiteralPath': $($_.Exception.Message)"
    }
    return $state
}

function Invoke-SafeStagingCleanup {
    param(
        [Parameter(Mandatory = $true)]
        [string]$StagingPath,
        [Parameter(Mandatory = $true)]
        [bool]$OwnedByRun
    )
    if (-not $OwnedByRun) { return }

    $st = Get-PathObjectState -LiteralPath $StagingPath
    if (-not $st.Exists) { return }
    if ($st.IsReparse -or $st.IsDirectory) {
        Record-Op "FAILED CLEANUP_STAGING_BACKUP (unsafe object preserved): $StagingPath"
        return
    }
    try {
        Remove-Item -LiteralPath $StagingPath -ErrorAction Stop
    } catch {
        Add-TrackedCreatedFile -Path $StagingPath
        Record-Op "FAILED CLEANUP_STAGING_BACKUP: $StagingPath"
        return
    }
    if ((Get-PathObjectState -LiteralPath $StagingPath).Exists) {
        Add-TrackedCreatedFile -Path $StagingPath
        Record-Op "FAILED CLEANUP_STAGING_BACKUP: $StagingPath"
        return
    }
    Record-Op "CLEANED_STAGING_BACKUP: $StagingPath"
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
        $compState = Get-PathObjectState -LiteralPath $comp
        if ($compState.Exists) {
            if ($compState.IsReparse) {
                throw "Unsafe path component rejected (symbolic link, junction, or reparse point at '$comp')"
            }
            if ($ExpectDirectoryIfPresent -and (-not $compState.IsDirectory)) {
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
        $rootSt = Get-PathObjectState -LiteralPath $rootTrim
        if ($rootSt.IsReparse) {
            throw "Unsafe path component rejected (symbolic link, junction, or reparse point at '$rootTrim')"
        }
        if (-not $rootSt.Exists) {
            New-Item -ItemType Directory -Path $rootTrim -Force | Out-Null
            Assert-NoReparseChain -FullPath $rootTrim -ExpectDirectoryIfPresent
        }
        return
    }

    $rel = $canonDir.Substring($rootTrim.Length).TrimStart('\')
    $curr = $rootTrim
    $currSt = Get-PathObjectState -LiteralPath $curr
    if ($currSt.IsReparse) {
        throw "Unsafe path component rejected (symbolic link, junction, or reparse point at '$curr')"
    }
    if (-not $currSt.Exists) {
        New-Item -ItemType Directory -Path $curr -Force | Out-Null
        Assert-NoReparseChain -FullPath $curr -ExpectDirectoryIfPresent
    }
    foreach ($seg in ($rel -split '\\')) {
        if ([string]::IsNullOrWhiteSpace($seg)) { continue }
        $curr = Join-Path $curr $seg
        $segSt = Get-PathObjectState -LiteralPath $curr
        if ($segSt.Exists) {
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
    $ManifestPath = Join-Path $RepoRoot "MANIFEST.md"
    if (-not (Test-Path -LiteralPath $ManifestPath)) {
        throw "Missing MANIFEST.md at '$ManifestPath'."
    }
    $ManifestExpected = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::Ordinal)
    $inFence = $false
    foreach ($mline in (Get-Content -LiteralPath $ManifestPath -Encoding UTF8)) {
        if ($mline -match '^\s{0,3}(`{3,}|~{3,})') {
            $inFence = -not $inFence
            continue
        }
        if ($inFence) { continue }
        if ($mline -match '^\s*-\s+`([^`]+)`\s*$') {
            $rawEntry = $matches[1].Trim()
            if ([string]::IsNullOrWhiteSpace($rawEntry) -or $rawEntry.Contains('\') -or $rawEntry.StartsWith('/') -or ($rawEntry -match '^[A-Za-z]:') -or $rawEntry.Contains('//')) {
                throw "Unsafe or non-canonical MANIFEST.md entry rejected: $rawEntry"
            }
            $segs = $rawEntry -split '/'
            if ($segs -contains '' -or $segs -contains '.' -or $segs -contains '..') {
                throw "Unsafe or non-canonical MANIFEST.md entry rejected: $rawEntry"
            }
            [void]$ManifestExpected.Add($rawEntry)
        }
    }

    function Add-TreeMapping {
        param([string]$SrcBase, [string]$DestBase)
        $srcNorm = $SrcBase.Replace('\', '/').Trim('/')
        $prefix = "$srcNorm/"
        $expectedRelSet = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::Ordinal)
        foreach ($me in $ManifestExpected) {
            if ($me.StartsWith($prefix, [System.StringComparison]::Ordinal)) {
                [void]$expectedRelSet.Add($me.Substring($prefix.Length))
            }
        }
        if ($expectedRelSet.Count -eq 0) {
            throw "No MANIFEST.md entries found under '$srcNorm'."
        }

        $srcFull = Join-Path $RepoRoot $SrcBase
        Assert-NoReparseChain -FullPath $srcFull -ExpectDirectoryIfPresent
        if (-not (Test-Path -LiteralPath $srcFull)) {
            throw "Source directory missing after preflight validation: $srcFull"
        }

        $actualRelSet = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::Ordinal)
        $collected = New-Object System.Collections.Generic.List[hashtable]
        $dirStack = New-Object System.Collections.Generic.Stack[string]
        $dirStack.Push($srcFull)
        while ($dirStack.Count -gt 0) {
            $currDir = $dirStack.Pop()
            $dirItem = Get-Item -LiteralPath $currDir -Force
            if ($dirItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
                throw "Unsafe reparse point/symlink detected in source tree: $currDir"
            }
            $children = @(Get-ChildItem -LiteralPath $currDir -Force | Sort-Object Name)
            foreach ($child in $children) {
                if ($child.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
                    throw "Unsafe reparse point/symlink detected in source tree: $($child.FullName)"
                }
                if ($child.PSIsContainer) {
                    $dirStack.Push($child.FullName)
                } else {
                    $relWin = $child.FullName.Substring($srcFull.Length).TrimStart('\', '/')
                    $relPosix = $relWin.Replace('\', '/')
                    [void]$actualRelSet.Add($relPosix)
                    $collected.Add(@{
                        Source  = $child.FullName
                        Dest    = (Join-Path $DestBase $relWin)
                        Name    = $child.Name
                        RelKey  = $relPosix
                    })
                }
            }
        }

        $missingRels = @($expectedRelSet | Where-Object { -not $actualRelSet.Contains($_) } | Sort-Object)
        $extraRels   = @($actualRelSet   | Where-Object { -not $expectedRelSet.Contains($_) } | Sort-Object)
        if ($missingRels.Count -gt 0 -or $extraRels.Count -gt 0) {
            throw "Source tree '$srcNorm' changed after preflight validation (missing=$($missingRels -join ','); extra=$($extraRels -join ','))."
        }

        foreach ($entry in ($collected | Sort-Object { $_.RelKey })) {
            $Mappings.Add($entry)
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

        # Re-inspect source & destination parent immediately before every check/write
        $srcState = Get-PathObjectState -LiteralPath $src
        if (-not $srcState.Exists) {
            throw "Source file disappeared during installation: $src"
        }
        if ($srcState.IsReparse -or $srcState.IsDirectory) {
            throw "Unsafe source object detected during installation: $src"
        }
        Assert-NoReparseChain -FullPath $destParent -ExpectDirectoryIfPresent

        $srcHash = (Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash

        $destState = Get-PathObjectState -LiteralPath $dest
        if (-not $destState.Exists) {
            if ($DryRun) {
                Write-Host "[DRY-RUN][NEW] $dest"
                Record-Op "DRY-RUN CREATE: $dest"
            } else {
                Ensure-SafeDirectory -TargetRoot $ResolvedTarget -DirPath $destParent
                Assert-NoReparseChain -FullPath $destParent -ExpectDirectoryIfPresent
                $stageId = [guid]::NewGuid().ToString("N").Substring(0, 12)
                $stagePath = Assert-CanonicalContainment -TargetRoot $ResolvedTarget -CandidatePath "$dest.tmp.$stageId"
                if ((Get-PathObjectState -LiteralPath $stagePath).Exists) {
                    throw "Staging path collision detected: $stagePath"
                }
                try {
                    Copy-Item -LiteralPath $src -Destination $stagePath
                } catch {
                    $stCatch = Get-PathObjectState -LiteralPath $stagePath
                    if ($stCatch.Exists) {
                        if ((-not $stCatch.IsReparse) -and (-not $stCatch.IsDirectory)) {
                            Add-TrackedCreatedFile -Path $stagePath
                            Record-Op "FAILED STAGE_COPY (partial artifact tracked): $stagePath"
                        }
                    } else {
                        Record-Op "FAILED COPY_CREATE: $dest"
                    }
                    throw
                }
                $stPost = Get-PathObjectState -LiteralPath $stagePath
                if (-not $stPost.Exists -or $stPost.IsReparse -or $stPost.IsDirectory) {
                    Record-Op "FAILED COPY_CREATE: $dest"
                    throw "Staging file was not created safely for '$dest'."
                }
                Add-TrackedCreatedFile -Path $stagePath
                $stageHash = (Get-FileHash -LiteralPath $stagePath -Algorithm SHA256).Hash
                if ($stageHash -ne $srcHash) {
                    Record-Op "FAILED POST_COPY_HASH: $stagePath"
                    throw "Verification hash mismatch on newly created file: $stagePath"
                }
                Assert-NoReparseChain -FullPath $destParent -ExpectDirectoryIfPresent
                $destPrePromote = Get-PathObjectState -LiteralPath $dest
                if ($destPrePromote.Exists) {
                    if ($destPrePromote.IsReparse) {
                        throw "Unsafe destination file rejected (symlink/reparse point): $dest"
                    }
                    Record-Op "FAILED STAGE_PROMOTE_COLLISION: $dest"
                    throw "Destination appeared unexpectedly before staging promotion: $dest"
                }
                try {
                    Move-Item -LiteralPath $stagePath -Destination $dest -ErrorAction Stop
                } catch {
                    Record-Op "FAILED STAGE_PROMOTE: $dest"
                    throw "Failed to promote staged file '$stagePath' -> '$dest': $($_.Exception.Message)"
                }
                $idxCreated = $script:CreatedFiles.IndexOf($stagePath)
                if ($idxCreated -ge 0) {
                    $script:CreatedFiles[$idxCreated] = $dest
                }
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

        if ($destState.IsReparse) {
            throw "Unsafe destination file rejected (symlink/reparse point): $dest"
        }
        if ($destState.IsDirectory) {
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
        if ((Get-PathObjectState -LiteralPath $backupPath).Exists) {
            Record-Op "FAILED BACKUP_COLLISION: $backupPath"
            throw "Backup destination already exists or is unsafe: '$backupPath'. Aborting without modifying destination."
        }
        $bakStageId = [guid]::NewGuid().ToString("N").Substring(0, 12)
        $bakStagePath = Assert-CanonicalContainment -TargetRoot $ResolvedTarget -CandidatePath "$backupPath.tmp.$bakStageId"
        if ((Get-PathObjectState -LiteralPath $bakStagePath).Exists) {
            Record-Op "FAILED BACKUP_COLLISION: $bakStagePath"
            throw "Backup staging path collision detected: '$bakStagePath'. Aborting without modifying destination."
        }

        $bakStageOwned = $false
        try {
            Copy-Item -LiteralPath $dest -Destination $bakStagePath
        } catch {
            $bsCatch = Get-PathObjectState -LiteralPath $bakStagePath
            if ($bsCatch.Exists) {
                if ((-not $bsCatch.IsReparse) -and (-not $bsCatch.IsDirectory)) {
                    $bakStageOwned = $true
                }
            }
            Invoke-SafeStagingCleanup -StagingPath $bakStagePath -OwnedByRun $bakStageOwned
            Record-Op "FAILED BACKUP_CREATE: $dest"
            throw "Backup creation failed for '$dest': $($_.Exception.Message). Aborting without modifying destination."
        }
        $bsCreated = Get-PathObjectState -LiteralPath $bakStagePath
        if (-not $bsCreated.Exists) {
            Record-Op "FAILED BACKUP_CREATE: $dest"
            throw "Backup creation failed for '$dest'. Aborting without modifying destination."
        }
        if ($bsCreated.IsReparse -or $bsCreated.IsDirectory) {
            Record-Op "FAILED BACKUP_CREATE: $dest"
            throw "Unsafe staging backup object created at '$bakStagePath'. Aborting without modifying destination."
        }
        $bakStageOwned = $true
        Record-Op "BACKUP_CREATED_UNVERIFIED: $bakStagePath"
        $bakHash = (Get-FileHash -LiteralPath $bakStagePath -Algorithm SHA256).Hash
        if ($bakHash -ne $existingHash) {
            Invoke-SafeStagingCleanup -StagingPath $bakStagePath -OwnedByRun $bakStageOwned
            Record-Op "FAILED BACKUP_HASH: $backupPath"
            throw "Backup hash verification failed for '$backupPath'. Aborting without modifying destination."
        }
        if ((Get-PathObjectState -LiteralPath $backupPath).Exists) {
            Invoke-SafeStagingCleanup -StagingPath $bakStagePath -OwnedByRun $bakStageOwned
            Record-Op "FAILED BACKUP_COLLISION: $backupPath"
            throw "Backup destination appeared unexpectedly during staging: '$backupPath'."
        }
        try {
            Move-Item -LiteralPath $bakStagePath -Destination $backupPath -ErrorAction Stop
        } catch {
            Invoke-SafeStagingCleanup -StagingPath $bakStagePath -OwnedByRun $bakStageOwned
            Record-Op "FAILED BACKUP_CREATE: $backupPath"
            throw "Failed to promote verified backup '$bakStagePath' -> '$backupPath': $($_.Exception.Message). Aborting without modifying destination."
        }
        $promotedBakHash = (Get-FileHash -LiteralPath $backupPath -Algorithm SHA256).Hash
        if ($promotedBakHash -ne $existingHash) {
            Record-Op "FAILED BACKUP_HASH: $backupPath"
            throw "Promoted backup hash verification failed for '$backupPath'. Aborting without modifying destination."
        }
        $script:BackupPairs.Add(@{ Dest = $dest; Backup = $backupPath })
        Record-Op "BACKUP_VERIFIED: $backupPath"

        Record-Op "REPLACEMENT_STARTED: $dest"
        try {
            Copy-Item -LiteralPath $src -Destination $dest -Force
        } catch {
            Record-Op "FAILED REPLACE_COPY: $dest (backup: $backupPath)"
            throw "Replacement copy failed for '$dest': $($_.Exception.Message). Backup preserved at '$backupPath'."
        }
        Record-Op "REPLACEMENT_COMPLETED: $dest"
        $newHash = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
        if ($newHash -ne $srcHash) {
            Record-Op "FAILED POST_COPY_HASH: $dest (backup: $backupPath)"
            throw "Post-copy hash verification failed for '$dest'. Backup preserved at '$backupPath'."
        }
        Write-Host "[UPDATED] $dest (backup: $backupPath)"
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
