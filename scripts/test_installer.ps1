<#
.SYNOPSIS
    Isolated Windows PowerShell 5.1 test suite for scripts/install.ps1.
.DESCRIPTION
    Exercises 39 isolated Windows PowerShell 5.1 security, path-hardening,
    dangling-link/junction, staging, manifest-parity, failure-injection, and
    rollback scenarios inside isolated temporary directories. Never modifies
    the real user configuration.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = "Continue"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$Installer = Join-Path $RepoRoot "scripts\install.ps1"
$Passed = 0
$Failed = 0
$Skipped = 0

function Assert-True {
    param([bool]$Cond, [string]$Name, [string]$Detail = "")
    if ($Cond) {
        $script:Passed++
        Write-Host "[PASS] $Name"
    } else {
        $script:Failed++
        Write-Host "[FAIL] $Name :: $Detail"
    }
}

function New-Junction {
    param([string]$LinkPath, [string]$TargetPath)
    $out = & cmd /c mklink /J "`"$LinkPath`"" "`"$TargetPath`"" 2>&1
    return ($LASTEXITCODE -eq 0)
}

$TmpRoot = Join-Path $env:TEMP ("gls_sec_suite_" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $TmpRoot | Out-Null

try {
    $DummyReal = Join-Path $TmpRoot "real_sink"
    New-Item -ItemType Directory -Path $DummyReal | Out-Null

    # --- 1. Target itself is a junction ---
    $j1 = Join-Path $TmpRoot "target_is_junction"
    if (New-Junction -LinkPath $j1 -TargetPath $DummyReal) {
        $out1 = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -Mode plugin -TargetDir $j1 2>&1) | Out-String
        Assert-True -Cond ($LASTEXITCODE -ne 0 -and ($out1 -match "Unsafe") -and ((Get-ChildItem $DummyReal | Measure-Object).Count -eq 0)) -Name "Path-01: Target itself is a junction rejected" -Detail "exit=$LASTEXITCODE"
    } else {
        $script:Skipped++; Write-Host "[SKIP] Path-01: Junction creation unavailable"
    }

    # --- 2. Parent directory is a junction ---
    $j2Parent = Join-Path $TmpRoot "parent_junction"
    if (New-Junction -LinkPath $j2Parent -TargetPath $DummyReal) {
        $t2 = Join-Path $j2Parent "nested_target"
        $out2 = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -Mode plugin -TargetDir $t2 2>&1) | Out-String
        Assert-True -Cond ($LASTEXITCODE -ne 0 -and ($out2 -match "Unsafe") -and -not (Test-Path $t2)) -Name "Path-02: Parent directory is a junction rejected" -Detail "exit=$LASTEXITCODE"
    } else {
        $script:Skipped++; Write-Host "[SKIP] Path-02: Junction creation unavailable"
    }

    # --- 3. Intermediate plugins directory is a junction ---
    $t3 = Join-Path $TmpRoot "interm_plugins_target"
    New-Item -ItemType Directory -Path $t3 | Out-Null
    $j3 = Join-Path $t3 "plugins"
    if (New-Junction -LinkPath $j3 -TargetPath $DummyReal) {
        $out3 = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -Mode plugin -TargetDir $t3 2>&1) | Out-String
        Assert-True -Cond ($LASTEXITCODE -ne 0 -and ($out3 -match "Unsafe") -and ((Get-ChildItem $DummyReal | Measure-Object).Count -eq 0)) -Name "Path-03: Intermediate plugins directory is a junction rejected" -Detail "exit=$LASTEXITCODE"
    } else {
        $script:Skipped++; Write-Host "[SKIP] Path-03: Junction creation unavailable"
    }

    # --- 4. Intermediate skills directory is a junction ---
    $t4 = Join-Path $TmpRoot "interm_skills_target"
    New-Item -ItemType Directory -Path $t4 | Out-Null
    $j4 = Join-Path $t4 "skills"
    if (New-Junction -LinkPath $j4 -TargetPath $DummyReal) {
        $out4 = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -Mode skills-only -TargetDir $t4 2>&1) | Out-String
        Assert-True -Cond ($LASTEXITCODE -ne 0 -and ($out4 -match "Unsafe") -and ((Get-ChildItem $DummyReal | Measure-Object).Count -eq 0)) -Name "Path-04: Intermediate skills directory is a junction rejected" -Detail "exit=$LASTEXITCODE"
    } else {
        $script:Skipped++; Write-Host "[SKIP] Path-04: Junction creation unavailable"
    }

    # --- 5. Existing destination file is a reparse point / symlink ---
    $t5 = Join-Path $TmpRoot "file_reparse_target"
    $destSkillDir = Join-Path $t5 "skills\windows-python-powershell-env"
    New-Item -ItemType Directory -Path $destSkillDir -Force | Out-Null
    $outsideFile = Join-Path $TmpRoot "outside_file.md"
    Set-Content -Path $outsideFile -Value "OUTSIDE" -Encoding UTF8
    $destFileLink = Join-Path $destSkillDir "SKILL.md"
    $symOut = & cmd /c mklink "`"$destFileLink`"" "`"$outsideFile`"" 2>&1
    if ($LASTEXITCODE -eq 0) {
        $out5 = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -Mode skills-only -TargetDir $t5 -Yes 2>&1) | Out-String
        Assert-True -Cond ($LASTEXITCODE -ne 0 -and ($out5 -match "Unsafe") -and (Get-Content $outsideFile -Raw).Trim() -eq "OUTSIDE") -Name "Path-05: Existing destination file symlink/reparse rejected" -Detail "exit=$LASTEXITCODE"
    } else {
        # Fallback: place a directory junction at the exact destination file path to test destination reparse rejection
        $j5 = $destFileLink
        if (New-Junction -LinkPath $j5 -TargetPath $DummyReal) {
            $out5 = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -Mode skills-only -TargetDir $t5 -Yes 2>&1) | Out-String
            Assert-True -Cond ($LASTEXITCODE -ne 0 -and ($out5 -match "Unsafe")) -Name "Path-05: Destination path reparse point rejected (junction fallback; file symlink requires Windows privilege)" -Detail "exit=$LASTEXITCODE"
        } else {
            $script:Skipped++; Write-Host "[SKIP] Path-05: File symlink requires developer mode/admin"
        }
    }

    # --- 6. Normal target with spaces ---
    $t6 = Join-Path $TmpRoot "folder with spaces\.gemini\config"
    $out6 = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -Mode plugin -TargetDir $t6 2>&1
    Assert-True -Cond ($LASTEXITCODE -eq 0 -and (Test-Path (Join-Path $t6 "plugins\continuous-learning\plugin.json"))) -Name "Path-06: Normal target with spaces succeeds" -Detail "exit=$LASTEXITCODE"

    # --- 7. Nonexistent target under valid parent ---
    $t7 = Join-Path $TmpRoot "brand_new_subdir\nested"
    $out7 = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -Mode skills-only -TargetDir $t7 2>&1
    Assert-True -Cond ($LASTEXITCODE -eq 0 -and (Test-Path (Join-Path $t7 "skills\continuous-learning\SKILL.md"))) -Name "Path-07: Nonexistent target under valid parent succeeds" -Detail "exit=$LASTEXITCODE"

    # --- 8. Traversal and filesystem-root targets ---
    $out8a = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -DryRun -TargetDir "$TmpRoot\..\escape" 2>&1) | Out-String
    $exit8a = $LASTEXITCODE
    $out8b = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -DryRun -TargetDir "E:\" 2>&1) | Out-String
    $exit8b = $LASTEXITCODE
    Assert-True -Cond ($exit8a -ne 0 -and $exit8b -ne 0 -and ($out8a -match "Unsafe") -and ($out8b -match "Unsafe")) -Name "Path-08: Traversal and filesystem-root targets rejected" -Detail "trav=$exit8a root=$exit8b"

    # --- Failure Injection Tests (Shadowing Copy-Item / Get-FileHash in child PS process) ---
    function Invoke-ShadowedInstall {
        param([string]$Prelude, [string]$Target, [switch]$UseYes)
        $yesFlag = if ($UseYes) { "-Yes" } else { "" }
        $cmd = @"
`$ErrorActionPreference = 'Stop'
$Prelude
& '$Installer' -Mode skills-only -TargetDir '$Target' $yesFlag
"@
        $encoded = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($cmd))
        $res = & powershell.exe -NoProfile -ExecutionPolicy Bypass -EncodedCommand $encoded 2>&1
        return @{ Exit = $LASTEXITCODE; Output = ($res | Out-String) }
    }

    # Prepare seeded target for modification failure tests
    function New-SeededSkillsTarget {
        param([string]$Name)
        $td = Join-Path $TmpRoot $Name
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -Mode skills-only -TargetDir $td | Out-Null
        $sk = Join-Path $td "skills\windows-python-powershell-env\SKILL.md"
        Set-Content -Path $sk -Value "ORIGINAL_MODIFIED_CONTENT" -Encoding UTF8
        return $td
    }

    # --- Fail-01: Backup creation failure ---
    $f1Target = New-SeededSkillsTarget -Name "fail_backup_create"
    $f1Skill = Join-Path $f1Target "skills\windows-python-powershell-env\SKILL.md"
    $f1Prelude = @'
function global:Copy-Item {
    param([string]$LiteralPath, [string]$Destination, [switch]$Force)
    if ($Destination -like '*.bak.*') { return }
    Microsoft.PowerShell.Management\Copy-Item -LiteralPath $LiteralPath -Destination $Destination -Force:$Force
}
'@
    $r1 = Invoke-ShadowedInstall -Prelude $f1Prelude -Target $f1Target -UseYes
    Assert-True -Cond ($r1.Exit -ne 0 -and (Get-Content $f1Skill -Raw).Trim() -eq "ORIGINAL_MODIFIED_CONTENT" -and ($r1.Output -match "FAILURE RECOVERY REPORT")) -Name "Fail-01: Backup creation failure aborts safely without modifying destination" -Detail "exit=$($r1.Exit)"

    # --- Fail-02: Backup hash mismatch ---
    $f2Target = New-SeededSkillsTarget -Name "fail_backup_hash"
    $f2Skill = Join-Path $f2Target "skills\windows-python-powershell-env\SKILL.md"
    $f2Prelude = @'
Import-Module Microsoft.PowerShell.Utility
function global:Get-FileHash {
    param([string]$LiteralPath, [string]$Algorithm = 'SHA256')
    if ($LiteralPath -like '*.bak.*') { return [pscustomobject]@{ Hash = ('0' * 64) } }
    Microsoft.PowerShell.Utility\Get-FileHash -LiteralPath $LiteralPath -Algorithm $Algorithm
}
'@
    $r2 = Invoke-ShadowedInstall -Prelude $f2Prelude -Target $f2Target -UseYes
    Assert-True -Cond ($r2.Exit -ne 0 -and (Get-Content $f2Skill -Raw).Trim() -eq "ORIGINAL_MODIFIED_CONTENT" -and ($r2.Output -match "FAILURE RECOVERY REPORT")) -Name "Fail-02: Backup hash mismatch aborts safely without modifying destination" -Detail "exit=$($r2.Exit)"

    # --- Fail-03: Copy failure ---
    $f3Target = Join-Path $TmpRoot "fail_copy_throw"
    $f3Prelude = @'
function global:Copy-Item {
    param([string]$LiteralPath, [string]$Destination, [switch]$Force)
    throw "Simulated I/O copy failure"
}
'@
    $r3 = Invoke-ShadowedInstall -Prelude $f3Prelude -Target $f3Target
    Assert-True -Cond ($r3.Exit -ne 0 -and ($r3.Output -match "FAILURE RECOVERY REPORT")) -Name "Fail-03: Copy failure triggers recovery report" -Detail "exit=$($r3.Exit)"

    # --- Fail-04: Post-copy hash mismatch ---
    $f4Target = New-SeededSkillsTarget -Name "fail_post_copy_hash"
    $f4Prelude = @'
Import-Module Microsoft.PowerShell.Utility
$global:SeenBak = $false
function global:Get-FileHash {
    param([string]$LiteralPath, [string]$Algorithm = 'SHA256')
    if ($LiteralPath -like '*.bak.*') { $global:SeenBak = $true }
    elseif ($global:SeenBak -and $LiteralPath -like '*windows-python-powershell-env\SKILL.md') {
        return [pscustomobject]@{ Hash = ('F' * 64) }
    }
    Microsoft.PowerShell.Utility\Get-FileHash -LiteralPath $LiteralPath -Algorithm $Algorithm
}
'@
    $r4 = Invoke-ShadowedInstall -Prelude $f4Prelude -Target $f4Target -UseYes
    $f4Baks = (Get-ChildItem (Join-Path $f4Target "skills\windows-python-powershell-env") -Filter "SKILL.md.bak.*" | Measure-Object).Count
    Assert-True -Cond ($r4.Exit -ne 0 -and $f4Baks -eq 1 -and ($r4.Output -match "Copy-Item -LiteralPath")) -Name "Fail-04: Post-copy hash mismatch preserves backup and emits restore command" -Detail "exit=$($r4.Exit) baks=$f4Baks"

    # --- Fail-05: Failure after multiple successful copies + execute rollback commands ---
    $f5Target = Join-Path $TmpRoot "fail_multi_rollback"
    $preUnknown = Join-Path $f5Target "skills\pre-existing-unknown\SKILL.md"
    New-Item -ItemType Directory -Path (Split-Path $preUnknown -Parent) -Force | Out-Null
    Set-Content -Path $preUnknown -Value "KEEP_UNKNOWN" -Encoding UTF8
    $f5Prelude = @'
$global:CopyCount = 0
function global:Copy-Item {
    param([string]$LiteralPath, [string]$Destination, [switch]$Force)
    $global:CopyCount++
    if ($global:CopyCount -eq 4) { throw "Simulated mid-batch failure on file 4" }
    Microsoft.PowerShell.Management\Copy-Item -LiteralPath $LiteralPath -Destination $Destination -Force:$Force
}
'@
    $r5 = Invoke-ShadowedInstall -Prelude $f5Prelude -Target $f5Target
    $rollbackLines = ($r5.Output -split "`r?`n") | Where-Object { $_ -match '^(Copy-Item|Remove-Item) -LiteralPath ' }
    foreach ($rl in $rollbackLines) { Invoke-Expression $rl }
    $canonPreUnknown = [System.IO.Path]::GetFullPath($preUnknown)
    $leftoverFiles = @(Get-ChildItem -Path $f5Target -Recurse -File | Where-Object { [System.IO.Path]::GetFullPath($_.FullName) -ne $canonPreUnknown })
    Assert-True -Cond ($r5.Exit -ne 0 -and $rollbackLines.Count -eq 3 -and $leftoverFiles.Count -eq 0 -and (Test-Path $preUnknown)) -Name "Fail-05: Multi-copy rollback removes only 3 created files and preserves pre-existing files" -Detail "lines=$($rollbackLines.Count) leftover=$($leftoverFiles.Count) paths=$($leftoverFiles.FullName -join ';')"

    # --- Fail-06: Interruption during installation ---
    $f6Target = Join-Path $TmpRoot "fail_interrupt"
    $f6Prelude = @'
$global:CopyCount = 0
function global:Copy-Item {
    param([string]$LiteralPath, [string]$Destination, [switch]$Force)
    $global:CopyCount++
    if ($global:CopyCount -eq 2) { throw [System.OperationCanceledException]::new("Simulated Ctrl+C interruption") }
    Microsoft.PowerShell.Management\Copy-Item -LiteralPath $LiteralPath -Destination $Destination -Force:$Force
}
'@
    $r6 = Invoke-ShadowedInstall -Prelude $f6Prelude -Target $f6Target
    Assert-True -Cond ($r6.Exit -ne 0 -and ($r6.Output -match "FAILURE RECOVERY REPORT") -and ($r6.Output -match "Remove-Item -LiteralPath")) -Name "Fail-06: Interruption prints full recovery instructions via finally" -Detail "exit=$($r6.Exit)"

    # --- Fail-07: Post-copy hash mismatch on NEWLY created file (SEC-01) ---
    $f7Target = Join-Path $TmpRoot "fail_new_file_hash"
    $f7Prelude = @'
Import-Module Microsoft.PowerShell.Utility
function global:Get-FileHash {
    param([string]$LiteralPath, [string]$Algorithm = 'SHA256')
    if ($LiteralPath -like '*fail_new_file_hash*') { return [pscustomobject]@{ Hash = ('F' * 64) } }
    Microsoft.PowerShell.Utility\Get-FileHash -LiteralPath $LiteralPath -Algorithm $Algorithm
}
'@
    $r7 = Invoke-ShadowedInstall -Prelude $f7Prelude -Target $f7Target
    $f7RollbackLines = ($r7.Output -split "`r?`n") | Where-Object { $_ -match '^Remove-Item -LiteralPath ' }
    Assert-True -Cond ($r7.Exit -ne 0 -and $f7RollbackLines.Count -eq 1 -and ($r7.Output -match "FAILURE RECOVERY REPORT")) -Name "Fail-07: Post-copy hash mismatch on new file records partial file in rollback output" -Detail "exit=$($r7.Exit) lines=$($f7RollbackLines.Count)"

    # --- Path-09: Apostrophe in target path emits valid escaped rollback commands (SEC-02) ---
    $t9 = Join-Path $TmpRoot "O'Brien_target\.gemini\config"
    $out9 = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -Mode skills-only -TargetDir $t9 2>&1) | Out-String
    $exit9 = $LASTEXITCODE
    $rb9 = ($out9 -split "`r?`n") | Where-Object { $_ -match '^Remove-Item -LiteralPath ' }
    foreach ($rl in $rb9) { Invoke-Expression $rl }
    $leftover9 = @(Get-ChildItem -Path $t9 -Recurse -File -ErrorAction SilentlyContinue)
    Assert-True -Cond ($exit9 -eq 0 -and $rb9.Count -eq 8 -and $leftover9.Count -eq 0) -Name "Path-09: Apostrophe path emits executable escaped rollback commands" -Detail "exit=$exit9 lines=$($rb9.Count) leftover=$($leftover9.Count)"

    # --- Path-10: Forward-slash UNC path rejected (FIN-02) ---
    $out10 = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -DryRun -TargetDir "//localhost/share/target" 2>&1) | Out-String
    Assert-True -Cond ($LASTEXITCODE -ne 0 -and ($out10 -match "UNC/device")) -Name "Path-10: Forward-slash UNC path rejected" -Detail "exit=$LASTEXITCODE"

    # --- Path-11: Directory existing at destination file path rejected ---
    $t11 = Join-Path $TmpRoot "dir_at_dest"
    $d11 = Join-Path $t11 "skills\windows-python-powershell-env\SKILL.md"
    New-Item -ItemType Directory -Path $d11 -Force | Out-Null
    Set-Content -Path (Join-Path $d11 "keep.txt") -Value "KEEP_SENTINEL" -Encoding UTF8
    $out11 = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -Mode skills-only -TargetDir $t11 -Yes 2>&1) | Out-String
    Assert-True -Cond ($LASTEXITCODE -ne 0 -and ($out11 -match "directory exists where file expected") -and (Get-Content (Join-Path $d11 "keep.txt") -Raw).Trim() -eq "KEEP_SENTINEL") -Name "Path-11: Directory at destination file path rejected without mutation" -Detail "exit=$LASTEXITCODE"

    # --- Guard-01: DryRun makes zero writes ---
    $g1 = Join-Path $TmpRoot "guard_dryrun"
    $outG1 = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -DryRun -Mode plugin -TargetDir $g1 2>&1) | Out-String
    Assert-True -Cond ($LASTEXITCODE -eq 0 -and -not (Test-Path -LiteralPath $g1) -and ($outG1 -match "\[DRY-RUN\]\[NEW\]")) -Name "Guard-01: DryRun creates zero files or directories" -Detail "exit=$LASTEXITCODE"

    # --- Guard-02: Protected personal files preserved even with -Yes ---
    $g2 = Join-Path $TmpRoot "guard_protected"
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -Mode plugin -TargetDir $g2 | Out-Null
    $idxG2 = Join-Path $g2 "plugins\continuous-learning\skills\continuous-learning\references\learning_index.md"
    $histG2 = Join-Path $g2 "plugins\continuous-learning\skills\continuous-learning\references\learning_history.md"
    $profG2 = Join-Path $g2 "plugins\continuous-learning\skills\continuous-learning\references\project_profiles.md"
    Set-Content -Path $idxG2 -Value "KEEP_IDX" -Encoding UTF8
    Set-Content -Path $histG2 -Value "KEEP_HIST" -Encoding UTF8
    Set-Content -Path $profG2 -Value "KEEP_PROF" -Encoding UTF8
    $outG2 = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -Mode plugin -TargetDir $g2 -Yes 2>&1) | Out-String
    Assert-True -Cond ($LASTEXITCODE -eq 0 -and (Get-Content $idxG2 -Raw).Trim() -eq "KEEP_IDX" -and (Get-Content $histG2 -Raw).Trim() -eq "KEEP_HIST" -and (Get-Content $profG2 -Raw).Trim() -eq "KEEP_PROF" -and ($outG2 -match "\[PROTECTED\]\[PRESERVED\]")) -Name "Guard-02: Protected personal files preserved byte-for-byte with -Yes" -Detail "exit=$LASTEXITCODE"

    # --- Guard-03: Repeated install skips identical files & preserves unknown files ---
    $g3 = Join-Path $TmpRoot "guard_repeat_unknown"
    $unkG3 = Join-Path $g3 "skills\custom-unknown\SKILL.md"
    New-Item -ItemType Directory -Path (Split-Path $unkG3 -Parent) -Force | Out-Null
    Set-Content -Path $unkG3 -Value "UNKNOWN_KEEP" -Encoding UTF8
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -Mode skills-only -TargetDir $g3 | Out-Null
    $outG3 = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -Mode skills-only -TargetDir $g3 -Yes 2>&1) | Out-String
    $bakG3 = @(Get-ChildItem -Path $g3 -Recurse -Filter "*.bak.*").Count
    Assert-True -Cond ($LASTEXITCODE -eq 0 -and ($outG3 -match "\[IDENTICAL\]\[SKIP\]") -and $bakG3 -eq 0 -and (Get-Content $unkG3 -Raw).Trim() -eq "UNKNOWN_KEEP") -Name "Guard-03: Repeated install skips identical files and preserves unknown files" -Detail "exit=$LASTEXITCODE baks=$bakG3"

    # --- Guard-04: Empty USERPROFILE fails closed with UNRESOLVED_PATH ---
    $g4Cmd = "`$env:USERPROFILE = ''; & '$Installer' -DryRun -Mode skills-only"
    $g4Enc = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($g4Cmd))
    $outG4 = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -EncodedCommand $g4Enc 2>&1) | Out-String
    Assert-True -Cond ($LASTEXITCODE -ne 0 -and ($outG4 -match "UNRESOLVED_PATH: USERPROFILE is empty")) -Name "Guard-04: Empty USERPROFILE fails closed with UNRESOLVED_PATH" -Detail "exit=$LASTEXITCODE"

    # --- Fail-08: Pre-existing backup collision / junction rejected (FIN-02) ---
    $f8Target = New-SeededSkillsTarget -Name "fail_bak_collision"
    $f8Skill = Join-Path $f8Target "skills\windows-python-powershell-env\SKILL.md"
    $f8Prelude = @'
function global:Get-Date {
    param([string]$Format)
    if ($Format -eq 'yyyyMMdd_HHmmss') { return '20261127_120000' }
    Microsoft.PowerShell.Utility\Get-Date -Format $Format
}
'@
    $f8BakPath = "$f8Skill.bak.20261127_120000"
    if (New-Junction -LinkPath $f8BakPath -TargetPath $DummyReal) {
        $r8 = Invoke-ShadowedInstall -Prelude $f8Prelude -Target $f8Target -UseYes
        Assert-True -Cond ($r8.Exit -ne 0 -and ($r8.Output -match "Backup destination already exists or is unsafe") -and ((Get-ChildItem $DummyReal | Measure-Object).Count -eq 0)) -Name "Fail-08: Pre-existing backup junction collision rejected safely" -Detail "exit=$($r8.Exit)"
    } else {
        Set-Content -Path $f8BakPath -Value "EXISTING_BAK" -Encoding UTF8
        $r8 = Invoke-ShadowedInstall -Prelude $f8Prelude -Target $f8Target -UseYes
        Assert-True -Cond ($r8.Exit -ne 0 -and ($r8.Output -match "Backup destination already exists or is unsafe") -and (Get-Content $f8BakPath -Raw).Trim() -eq "EXISTING_BAK") -Name "Fail-08: Pre-existing backup file collision rejected safely" -Detail "exit=$($r8.Exit)"
    }

    # --- PS-PARTIAL-NEW: Partial write during new-file copy tracked and cleaned by emitted recovery ---
    $pnTarget = Join-Path $TmpRoot "ps_partial_new"
    $pnKeep = Join-Path $pnTarget "skills\pre-existing\SKILL.md"
    New-Item -ItemType Directory -Path (Split-Path $pnKeep -Parent) -Force | Out-Null
    Set-Content -Path $pnKeep -Value "PRE_EXISTING_EXACT" -Encoding UTF8
    $pnKeepHash = (Get-FileHash -LiteralPath $pnKeep -Algorithm SHA256).Hash
    $pnPrelude = @'
function global:Copy-Item {
    param([string]$LiteralPath, [string]$Destination, [switch]$Force)
    [System.IO.File]::WriteAllText($Destination, "PARTIAL_NEW_BYTES")
    throw "Simulated partial new-file write error"
}
'@
    $rPn = Invoke-ShadowedInstall -Prelude $pnPrelude -Target $pnTarget
    $pnRb = @($rPn.Output -split "`r?`n" | Where-Object { $_ -match '^Remove-Item -LiteralPath ' })
    foreach ($rl in $pnRb) { Invoke-Expression $rl }
    $pnCanonKeep = [System.IO.Path]::GetFullPath($pnKeep)
    $pnLeft = @(Get-ChildItem -Path $pnTarget -Recurse -File | Where-Object { [System.IO.Path]::GetFullPath($_.FullName) -ne $pnCanonKeep })
    $pnKeepAfterHash = (Get-FileHash -LiteralPath $pnKeep -Algorithm SHA256).Hash
    Assert-True -Cond ($rPn.Exit -ne 0 -and ($rPn.Output -match "FAILED STAGE_COPY") -and $pnRb.Count -eq 1 -and $pnLeft.Count -eq 0 -and $pnKeepAfterHash -eq $pnKeepHash) -Name "PS-PARTIAL-NEW: Partial new-file write tracked and removed while preserving pre-existing files" -Detail "exit=$($rPn.Exit) rb=$($pnRb.Count) left=$($pnLeft.Count)"

    # --- PS-PARTIAL-REPLACE: Verified backup emitted when replacement Copy-Item partially overwrites & throws ---
    $prTarget = New-SeededSkillsTarget -Name "ps_partial_replace"
    $prSkill = Join-Path $prTarget "skills\windows-python-powershell-env\SKILL.md"
    $prOrigHash = (Get-FileHash -LiteralPath $prSkill -Algorithm SHA256).Hash
    $prPrelude = @'
function global:Copy-Item {
    param([string]$LiteralPath, [string]$Destination, [switch]$Force)
    if ($Force -and $Destination -like '*windows-python-powershell-env\SKILL.md') {
        [System.IO.File]::WriteAllText($Destination, "CORRUPTED_PARTIAL_REPLACE")
        throw "Simulated partial replacement write failure"
    }
    Microsoft.PowerShell.Management\Copy-Item -LiteralPath $LiteralPath -Destination $Destination -Force:$Force
}
'@
    $rPr = Invoke-ShadowedInstall -Prelude $prPrelude -Target $prTarget -UseYes
    $prRb = @($rPr.Output -split "`r?`n" | Where-Object { $_ -match '^Copy-Item -LiteralPath ' })
    foreach ($rl in $prRb) { Invoke-Expression $rl }
    $prRestoredHash = (Get-FileHash -LiteralPath $prSkill -Algorithm SHA256).Hash
    Assert-True -Cond ($rPr.Exit -ne 0 -and ($rPr.Output -match "BACKUP_VERIFIED") -and ($rPr.Output -match "REPLACEMENT_STARTED") -and ($rPr.Output -match "FAILED REPLACE_COPY") -and $prRb.Count -eq 1 -and $prRestoredHash -eq $prOrigHash) -Name "PS-PARTIAL-REPLACE: Partial replacement failure emits verified backup restore and recovers exact bytes" -Detail "exit=$($rPr.Exit) rb=$($prRb.Count)"

    # --- PS-PARTIAL-BACKUP: Partial backup write cleaned up & reported without modifying destination ---
    $pbTarget = New-SeededSkillsTarget -Name "ps_partial_backup"
    $pbSkill = Join-Path $pbTarget "skills\windows-python-powershell-env\SKILL.md"
    $pbOrigHash = (Get-FileHash -LiteralPath $pbSkill -Algorithm SHA256).Hash
    $pbPrelude = @'
function global:Copy-Item {
    param([string]$LiteralPath, [string]$Destination, [switch]$Force)
    if ($Destination -like '*.bak.*.tmp.*') {
        [System.IO.File]::WriteAllText($Destination, "PARTIAL_BACKUP_BYTES")
        throw "Simulated partial backup I/O failure"
    }
    Microsoft.PowerShell.Management\Copy-Item -LiteralPath $LiteralPath -Destination $Destination -Force:$Force
}
'@
    $rPb = Invoke-ShadowedInstall -Prelude $pbPrelude -Target $pbTarget -UseYes
    $pbBaks = @(Get-ChildItem -Path (Split-Path $pbSkill -Parent) -Filter "SKILL.md.bak*").Count
    Assert-True -Cond ($rPb.Exit -ne 0 -and ($rPb.Output -match "FAILED BACKUP_CREATE") -and ($rPb.Output -match "CLEANED_STAGING_BACKUP") -and $pbBaks -eq 0 -and ((Get-FileHash -LiteralPath $pbSkill -Algorithm SHA256).Hash -eq $pbOrigHash)) -Name "PS-PARTIAL-BACKUP: Partial backup write cleaned and reported with destination untouched" -Detail "exit=$($rPb.Exit) baks=$pbBaks"

    # --- PS-BACKUP-HASH: Backup hash mismatch cleans staging backup & leaves destination untouched ---
    $bhTarget = New-SeededSkillsTarget -Name "ps_backup_hash_clean"
    $bhSkill = Join-Path $bhTarget "skills\windows-python-powershell-env\SKILL.md"
    $bhOrigHash = (Get-FileHash -LiteralPath $bhSkill -Algorithm SHA256).Hash
    $bhPrelude = @'
Import-Module Microsoft.PowerShell.Utility
function global:Get-FileHash {
    param([string]$LiteralPath, [string]$Algorithm = 'SHA256')
    if ($LiteralPath -like '*.bak.*') { return [pscustomobject]@{ Hash = ('0' * 64) } }
    Microsoft.PowerShell.Utility\Get-FileHash -LiteralPath $LiteralPath -Algorithm $Algorithm
}
'@
    $rBh = Invoke-ShadowedInstall -Prelude $bhPrelude -Target $bhTarget -UseYes
    $bhBaks = @(Get-ChildItem -Path (Split-Path $bhSkill -Parent) -Filter "SKILL.md.bak*").Count
    Assert-True -Cond ($rBh.Exit -ne 0 -and ($rBh.Output -match "FAILED BACKUP_HASH") -and ($rBh.Output -match "CLEANED_STAGING_BACKUP") -and $bhBaks -eq 0 -and ((Get-FileHash -LiteralPath $bhSkill -Algorithm SHA256).Hash -eq $bhOrigHash)) -Name "PS-BACKUP-HASH: Backup hash mismatch cleans staging backup and leaves destination untouched" -Detail "exit=$($rBh.Exit) baks=$bhBaks"

    # --- PS-SOURCE-PARITY: Source tree mutation after preflight fails closed in install.ps1 ---
    $spRepo = Join-Path $TmpRoot "sp_repo"
    $spTarget = Join-Path $TmpRoot "ps_source_parity"
    New-Item -ItemType Directory -Path $spRepo -Force | Out-Null
    Get-ChildItem -LiteralPath $RepoRoot -Force | Where-Object { $_.Name -ne ".git" } | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $spRepo $_.Name) -Recurse -Force
    }
    $spInst = Join-Path $spRepo "scripts\install.ps1"
    $spSkillsDir = (Get-Item -LiteralPath (Join-Path $spRepo "skills")).FullName
    $spVictim = Join-Path $spSkillsDir "windows-python-powershell-env\SKILL.md"
    $spRunCmd = @"
`$ErrorActionPreference = 'Stop'
`$global:TriggeredSp = `$false
function global:Get-ChildItem {
    param([string]`$LiteralPath, [string]`$Path, [switch]`$Force, [switch]`$Recurse, [switch]`$File, [string]`$Filter)
    if (-not `$global:TriggeredSp -and `$LiteralPath -like '*\sp_repo\skills') {
        `$global:TriggeredSp = `$true
        Microsoft.PowerShell.Management\Remove-Item -LiteralPath '$spVictim' -Force
    }
    Microsoft.PowerShell.Management\Get-ChildItem @PSBoundParameters
}
& '$spInst' -Mode skills-only -TargetDir '$spTarget'
"@
    $spEnc = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($spRunCmd))
    $spOut = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -EncodedCommand $spEnc 2>&1) | Out-String
    $spExit = $LASTEXITCODE
    Assert-True -Cond ($spExit -ne 0 -and ($spOut -match "changed after preflight validation") -and -not (Test-Path -LiteralPath $spTarget)) -Name "PS-SOURCE-PARITY: Post-preflight source removal fails closed without creating target" -Detail "exit=$spExit"

    # --- PS-CLEANUP-FAIL: Staging backup cleanup failure is reported rather than hidden (DEFECT-01) ---
    $cfTarget = New-SeededSkillsTarget -Name "ps_cleanup_fail"
    $cfSkill = Join-Path $cfTarget "skills\windows-python-powershell-env\SKILL.md"
    $cfOrigHash = (Get-FileHash -LiteralPath $cfSkill -Algorithm SHA256).Hash
    $cfUnrelated = Join-Path $cfTarget "skills\custom-keep\SKILL.md"
    New-Item -ItemType Directory -Path (Split-Path $cfUnrelated -Parent) -Force | Out-Null
    Set-Content -Path $cfUnrelated -Value "KEEP_UNRELATED_PS" -Encoding UTF8
    $cfUnrelatedHash = (Get-FileHash -LiteralPath $cfUnrelated -Algorithm SHA256).Hash
    $cfPrelude = @'
function global:Copy-Item {
    param([string]$LiteralPath, [string]$Destination, [switch]$Force)
    if ($Destination -like '*.bak.*.tmp.*') {
        [System.IO.File]::WriteAllText($Destination, "PARTIAL_STAGING_CLEANUP_FAIL")
        throw "Simulated partial backup write before cleanup failure"
    }
    Microsoft.PowerShell.Management\Copy-Item -LiteralPath $LiteralPath -Destination $Destination -Force:$Force
}
function global:Remove-Item {
    param([string]$LiteralPath, [switch]$Force, [switch]$Recurse)
    if ($LiteralPath -like '*.bak.*.tmp.*') {
        throw "Simulated cleanup permission denial"
    }
    Microsoft.PowerShell.Management\Remove-Item @PSBoundParameters
}
'@
    $rCf = Invoke-ShadowedInstall -Prelude $cfPrelude -Target $cfTarget -UseYes
    $cfStaging = @(Get-ChildItem -Path (Split-Path $cfSkill -Parent) -Filter "SKILL.md.bak.*.tmp.*")
    $cfRb = @($rCf.Output -split "`r?`n" | Where-Object { $_ -match '^Remove-Item -LiteralPath ' })
    $cfHasCleanClaim = ($rCf.Output -match "CLEANED_STAGING_BACKUP")
    $cfHasFailOp = ($rCf.Output -match "FAILED CLEANUP_STAGING_BACKUP")
    $cfStagingContentOk = ($cfStaging.Count -eq 1) -and ([System.IO.File]::ReadAllText($cfStaging[0].FullName) -eq "PARTIAL_STAGING_CLEANUP_FAIL")
    foreach ($rl in $cfRb) { Invoke-Expression $rl }
    $cfBaksAfter = @(Get-ChildItem -Path (Split-Path $cfSkill -Parent) -Filter "SKILL.md.bak*").Count
    Assert-True -Cond ($rCf.Exit -ne 0 -and $cfStagingContentOk -and (-not $cfHasCleanClaim) -and $cfHasFailOp -and $cfRb.Count -eq 1 -and $cfBaksAfter -eq 0 -and ((Get-FileHash -LiteralPath $cfSkill -Algorithm SHA256).Hash -eq $cfOrigHash) -and ((Get-FileHash -LiteralPath $cfUnrelated -Algorithm SHA256).Hash -eq $cfUnrelatedHash)) -Name "PS-CLEANUP-FAIL: Failed staging backup cleanup preserves file, reports FAILED CLEANUP_STAGING_BACKUP, and emits recovery" -Detail "exit=$($rCf.Exit) staging=$($cfStaging.Count) rb=$($cfRb.Count) cleanClaim=$cfHasCleanClaim failOp=$cfHasFailOp"

    # --- PS-BACKUP-PROMOTE-FAIL: Move-Item promotion failure cleans staging backup & leaves dest intact ---
    $bpTarget = New-SeededSkillsTarget -Name "ps_bak_promote_fail"
    $bpSkill = Join-Path $bpTarget "skills\windows-python-powershell-env\SKILL.md"
    $bpOrigHash = (Get-FileHash -LiteralPath $bpSkill -Algorithm SHA256).Hash
    $bpPrelude = @'
function global:Move-Item {
    param([string]$LiteralPath, [string]$Destination, [switch]$Force)
    if ($LiteralPath -like '*.bak.*.tmp.*') {
        throw "Simulated backup promotion Move-Item failure"
    }
    Microsoft.PowerShell.Management\Move-Item @PSBoundParameters
}
'@
    $rBp = Invoke-ShadowedInstall -Prelude $bpPrelude -Target $bpTarget -UseYes
    $bpBaks = @(Get-ChildItem -Path (Split-Path $bpSkill -Parent) -Filter "SKILL.md.bak*").Count
    Assert-True -Cond ($rBp.Exit -ne 0 -and ($rBp.Output -match "FAILED BACKUP_CREATE") -and ($rBp.Output -match "CLEANED_STAGING_BACKUP") -and $bpBaks -eq 0 -and ((Get-FileHash -LiteralPath $bpSkill -Algorithm SHA256).Hash -eq $bpOrigHash)) -Name "PS-BACKUP-PROMOTE-FAIL: Backup promotion failure cleans staging backup and leaves destination untouched" -Detail "exit=$($rBp.Exit) baks=$bpBaks"

    # --- PS-CLEANUP-SILENT-FAIL: Remove-Item returning success without deleting still fails closed & tracks recovery ---
    $csTarget = New-SeededSkillsTarget -Name "ps_cleanup_silent_fail"
    $csSkill = Join-Path $csTarget "skills\windows-python-powershell-env\SKILL.md"
    $csOrigHash = (Get-FileHash -LiteralPath $csSkill -Algorithm SHA256).Hash
    $csPrelude = @'
function global:Copy-Item {
    param([string]$LiteralPath, [string]$Destination, [switch]$Force)
    if ($Destination -like '*.bak.*.tmp.*') {
        [System.IO.File]::WriteAllText($Destination, "PARTIAL_SILENT_REMOVE")
        throw "Simulated partial backup write before silent Remove-Item no-op"
    }
    Microsoft.PowerShell.Management\Copy-Item -LiteralPath $LiteralPath -Destination $Destination -Force:$Force
}
function global:Remove-Item {
    param([string]$LiteralPath, [switch]$Force, [switch]$Recurse)
    if ($LiteralPath -like '*.bak.*.tmp.*') {
        return
    }
    Microsoft.PowerShell.Management\Remove-Item @PSBoundParameters
}
'@
    $rCs = Invoke-ShadowedInstall -Prelude $csPrelude -Target $csTarget -UseYes
    $csStaging = @(Get-ChildItem -Path (Split-Path $csSkill -Parent) -Filter "SKILL.md.bak.*.tmp.*")
    $csRb = @($rCs.Output -split "`r?`n" | Where-Object { $_ -match '^Remove-Item -LiteralPath ' })
    $csContentOk = ($csStaging.Count -eq 1) -and ([System.IO.File]::ReadAllText($csStaging[0].FullName) -eq "PARTIAL_SILENT_REMOVE")
    foreach ($rl in $csRb) { Invoke-Expression $rl }
    $csBaksAfter = @(Get-ChildItem -Path (Split-Path $csSkill -Parent) -Filter "SKILL.md.bak*").Count
    Assert-True -Cond ($rCs.Exit -ne 0 -and $csContentOk -and (-not ($rCs.Output -match "CLEANED_STAGING_BACKUP")) -and ($rCs.Output -match "FAILED CLEANUP_STAGING_BACKUP") -and $csRb.Count -eq 1 -and $csBaksAfter -eq 0 -and ((Get-FileHash -LiteralPath $csSkill -Algorithm SHA256).Hash -eq $csOrigHash)) -Name "PS-CLEANUP-SILENT-FAIL: Silent Remove-Item no-op detected via Test-Path and tracked in recovery" -Detail "exit=$($rCs.Exit) stg=$($csStaging.Count) rb=$($csRb.Count) after=$csBaksAfter"

    # --- PS-STAGING-COLLISION: Pre-existing staging-path collision fails closed without deleting existing file ---
    $scTarget = New-SeededSkillsTarget -Name "ps_staging_collision"
    $scSkill = Join-Path $scTarget "skills\windows-python-powershell-env\SKILL.md"
    $scOrigHash = (Get-FileHash -LiteralPath $scSkill -Algorithm SHA256).Hash
    $scPrelude = @'
$global:ScInjected = $false
function global:Test-Path {
    param(
        [Parameter(Position = 0)][string]$Path,
        [string]$LiteralPath,
        [string]$PathType,
        [switch]$IsValid
    )
    if (-not $global:ScInjected -and $PSBoundParameters.ContainsKey('LiteralPath') -and $LiteralPath -like '*.bak.*.tmp.*') {
        $global:ScInjected = $true
        [System.IO.File]::WriteAllText($LiteralPath, "PRE_EXISTING_STAGING_OBJ")
    }
    Microsoft.PowerShell.Management\Test-Path @PSBoundParameters
}
'@
    $rSc = Invoke-ShadowedInstall -Prelude $scPrelude -Target $scTarget -UseYes
    $scStaging = @(Get-ChildItem -Path (Split-Path $scSkill -Parent) -Filter "SKILL.md.bak.*.tmp.*")
    $scRb = @($rSc.Output -split "`r?`n" | Where-Object { $_ -match '^Remove-Item -LiteralPath ' })
    $scPreserved = ($scStaging.Count -eq 1) -and ([System.IO.File]::ReadAllText($scStaging[0].FullName) -eq "PRE_EXISTING_STAGING_OBJ")
    Assert-True -Cond ($rSc.Exit -ne 0 -and ($rSc.Output -match "FAILED BACKUP_COLLISION") -and $scPreserved -and $scRb.Count -eq 0 -and ((Get-FileHash -LiteralPath $scSkill -Algorithm SHA256).Hash -eq $scOrigHash)) -Name "PS-STAGING-COLLISION: Pre-existing staging-path collision aborts without deleting or tracking collision object" -Detail "exit=$($rSc.Exit) stg=$($scStaging.Count) rb=$($scRb.Count)"

    # --- PS-REPARSE-SWAP: Reparse-point swapped at staging path is preserved safely without deletion ---
    $rsTarget = New-SeededSkillsTarget -Name "ps_reparse_swap"
    $rsSkill = Join-Path $rsTarget "skills\windows-python-powershell-env\SKILL.md"
    $rsOrigHash = (Get-FileHash -LiteralPath $rsSkill -Algorithm SHA256).Hash
    $rsOutside = Join-Path $TmpRoot "rs_outside_sink"
    New-Item -ItemType Directory -Path $rsOutside -Force | Out-Null
    Set-Content -Path (Join-Path $rsOutside "keep.txt") -Value "RS_KEEP" -Encoding UTF8
    $rsPrelude = @"
Import-Module Microsoft.PowerShell.Utility
function global:Get-FileHash {
    param([string]`$LiteralPath, [string]`$Algorithm = 'SHA256')
    if (`$LiteralPath -like '*.bak.*.tmp.*') {
        Microsoft.PowerShell.Management\Remove-Item -LiteralPath `$LiteralPath -Force
        & cmd /c mklink /J "`"`$LiteralPath`"" "`"$rsOutside`"" | Out-Null
        return [pscustomobject]@{ Hash = ('0' * 64) }
    }
    Microsoft.PowerShell.Utility\Get-FileHash -LiteralPath `$LiteralPath -Algorithm `$Algorithm
}
"@
    $rRs = Invoke-ShadowedInstall -Prelude $rsPrelude -Target $rsTarget -UseYes
    $rsRb = @($rRs.Output -split "`r?`n" | Where-Object { $_ -match '^Remove-Item -LiteralPath ' })
    $rsSafeMsg = ($rRs.Output -match "unsafe object preserved")
    $rsOutsideOk = ((Get-Content (Join-Path $rsOutside "keep.txt") -Raw).Trim() -eq "RS_KEEP")
    Assert-True -Cond ($rRs.Exit -ne 0 -and $rsSafeMsg -and (-not ($rRs.Output -match "CLEANED_STAGING_BACKUP")) -and $rsRb.Count -eq 0 -and $rsOutsideOk -and ((Get-FileHash -LiteralPath $rsSkill -Algorithm SHA256).Hash -eq $rsOrigHash)) -Name "PS-REPARSE-SWAP: Reparse-point swap at staging path preserved without deletion or recovery tracking" -Detail "exit=$($rRs.Exit) safeMsg=$rsSafeMsg rb=$($rsRb.Count)"

    # --- PS-DUP-RECOVERY: Add-TrackedCreatedFile prevents duplicate recovery commands ---
    $dupCmd = @"
`$tokens = `$null; `$errors = `$null
`$ast = [System.Management.Automation.Language.Parser]::ParseFile('$Installer', [ref]`$tokens, [ref]`$errors)
`$script:CreatedFiles = New-Object System.Collections.Generic.List[string]
foreach (`$fn in `$ast.FindAll({ param(`$n) `$n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and `$n.Name -eq 'Add-TrackedCreatedFile' }, `$true)) {
    . ([scriptblock]::Create(`$fn.Extent.Text))
}
Add-TrackedCreatedFile -Path 'C:\temp\dup_target.md'
Add-TrackedCreatedFile -Path 'C:\temp\dup_target.md'
Write-Output ("COUNT=" + `$script:CreatedFiles.Count)
"@
    $dupEnc = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($dupCmd))
    $dupOut = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -EncodedCommand $dupEnc 2>&1) | Out-String
    Assert-True -Cond ($LASTEXITCODE -eq 0 -and ($dupOut -match "COUNT=1")) -Name "PS-DUP-RECOVERY: Add-TrackedCreatedFile prevents duplicate recovery entries" -Detail "exit=$LASTEXITCODE"

    # --- PS-DANGLING-DEST-SYMLINK: Dangling file symlink / Test-Path=$false reparse object at dest rejected ---
    $ddTarget = Join-Path $TmpRoot "ps_dangling_dest"
    $ddParent = Join-Path $ddTarget "skills\windows-python-powershell-env"
    New-Item -ItemType Directory -Path $ddParent -Force | Out-Null
    $ddDest = Join-Path $ddParent "SKILL.md"
    $ddMissing = Join-Path $TmpRoot "dd_nonexistent.md"
    & cmd /c mklink "`"$ddDest`"" "`"$ddMissing`"" 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) {
        $outDd = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -Mode skills-only -TargetDir $ddTarget -Yes 2>&1) | Out-String
        Assert-True -Cond ($LASTEXITCODE -ne 0 -and ($outDd -match "reparse point|symlink") -and -not (Test-Path -LiteralPath $ddMissing)) -Name "PS-DANGLING-DEST-SYMLINK: Dangling file symlink at destination rejected safely" -Detail "exit=$LASTEXITCODE"
    } else {
        # Unprivileged fallback: real dangling NTFS junction (real ReparsePoint on disk) + Test-Path=$false shadow reproducing PS 5.1 dangling-symlink bug
        $ddGone = Join-Path $TmpRoot "dd_gone_dir"
        New-Item -ItemType Directory -Path $ddGone -Force | Out-Null
        $jOk = New-Junction -LinkPath $ddDest -TargetPath $ddGone
        Remove-Item -LiteralPath $ddGone -Force
        if ($jOk) {
            $ddPrelude = @'
function global:Test-Path {
    param([Parameter(Position = 0)][string]$Path, [string]$LiteralPath, [string]$PathType, [switch]$IsValid)
    if ($PSBoundParameters.ContainsKey('LiteralPath') -and $LiteralPath -like '*windows-python-powershell-env\SKILL.md') {
        return $false
    }
    Microsoft.PowerShell.Management\Test-Path @PSBoundParameters
}
'@
            $rDd = Invoke-ShadowedInstall -Prelude $ddPrelude -Target $ddTarget -UseYes
            Assert-True -Cond ($rDd.Exit -ne 0 -and ($rDd.Output -match "reparse point") -and -not (Test-Path -LiteralPath $ddGone)) -Name "PS-DANGLING-DEST-SYMLINK: Reparse object detected via GetAttributes even when Test-Path returns false (unprivileged junction fallback)" -Detail "exit=$($rDd.Exit)"
            cmd /c rmdir "`"$ddDest`"" 2>$null | Out-Null
        } else {
            $script:Skipped++; Write-Host "[SKIP] PS-DANGLING-DEST-SYMLINK: Neither file symlink nor junction available"
        }
    }

    # --- PS-DANGLING-ANCESTRY-LINK: Dangling directory reparse point in target ancestry rejected ---
    $daGone = Join-Path $TmpRoot "da_gone_target"
    New-Item -ItemType Directory -Path $daGone -Force | Out-Null
    $daJunc = Join-Path $TmpRoot "da_ancestry_dangling"
    if (New-Junction -LinkPath $daJunc -TargetPath $daGone) {
        Remove-Item -LiteralPath $daGone -Force
        $daNested = Join-Path $daJunc "nested_config"
        $outDa = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -Mode skills-only -TargetDir $daNested 2>&1) | Out-String
        Assert-True -Cond ($LASTEXITCODE -ne 0 -and ($outDa -match "reparse point|Unsafe") -and -not (Test-Path -LiteralPath $daGone)) -Name "PS-DANGLING-ANCESTRY-LINK: Dangling reparse point in target ancestry fails closed" -Detail "exit=$LASTEXITCODE"
        cmd /c rmdir "`"$daJunc`"" 2>$null | Out-Null
    } else {
        $script:Skipped++; Write-Host "[SKIP] PS-DANGLING-ANCESTRY-LINK: Junction creation unavailable"
    }

    # --- PS-PARENT-JUNC: Junction at leaf destination parent directory rejected cleanly ---
    $pjTarget = Join-Path $TmpRoot "ps_leaf_parent_junc"
    $pjSkills = Join-Path $pjTarget "skills"
    New-Item -ItemType Directory -Path $pjSkills -Force | Out-Null
    $pjSink = Join-Path $TmpRoot "pj_real_sink"
    New-Item -ItemType Directory -Path $pjSink -Force | Out-Null
    $pjParent = Join-Path $pjSkills "windows-python-powershell-env"
    if (New-Junction -LinkPath $pjParent -TargetPath $pjSink) {
        $outPj = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Installer -Mode skills-only -TargetDir $pjTarget -Yes 2>&1) | Out-String
        Assert-True -Cond ($LASTEXITCODE -ne 0 -and ($outPj -match "reparse point|Unsafe") -and ((Get-ChildItem -LiteralPath $pjSink | Measure-Object).Count -eq 0)) -Name "PS-PARENT-JUNC: Junction at destination parent directory rejected without writing into target" -Detail "exit=$LASTEXITCODE"
        cmd /c rmdir "`"$pjParent`"" 2>$null | Out-Null
    } else {
        $script:Skipped++; Write-Host "[SKIP] PS-PARENT-JUNC: Junction creation unavailable"
    }

    # --- PS-REPARSE-SWAP-STAGING: Reparse point swapped at parent between inspection and promotion rejected ---
    $rwTarget = Join-Path $TmpRoot "ps_reparse_swap_staging"
    $rwSink = Join-Path $TmpRoot "rw_sink"
    New-Item -ItemType Directory -Path $rwSink -Force | Out-Null
    $rwParent = Join-Path $rwTarget "skills\windows-python-powershell-env"
    $rwPrelude = @"
Import-Module Microsoft.PowerShell.Utility
`$global:RwSwapped = `$false
function global:Get-FileHash {
    param([string]`$LiteralPath, [string]`$Algorithm = 'SHA256')
    `$resHash = Microsoft.PowerShell.Utility\Get-FileHash -LiteralPath `$LiteralPath -Algorithm `$Algorithm
    if (-not `$global:RwSwapped -and `$LiteralPath -like '*windows-python-powershell-env\SKILL.md.tmp.*') {
        `$global:RwSwapped = `$true
        `$parentDir = Split-Path -Path `$LiteralPath -Parent
        Remove-Item -LiteralPath `$LiteralPath -Force
        Remove-Item -LiteralPath `$parentDir -Force
        & cmd /c mklink /J "`"`$parentDir`"" "`"$rwSink`"" | Out-Null
    }
    return `$resHash
}
"@
    $rRw = Invoke-ShadowedInstall -Prelude $rwPrelude -Target $rwTarget
    $rwHasPromotedFile = (Test-Path -LiteralPath (Join-Path $rwSink "SKILL.md"))
    cmd /c rmdir "`"$rwParent`"" 2>$null | Out-Null
    Assert-True -Cond ($rRw.Exit -ne 0 -and ($rRw.Output -match "Unsafe path component rejected") -and -not $rwHasPromotedFile) -Name "PS-REPARSE-SWAP-STAGING: Parent reparse swap before promotion fails closed without promoting" -Detail "exit=$($rRw.Exit) promoted=$rwHasPromotedFile"

    # --- PS-DEST-APPEARED-PROMOTE: Destination appearing between inspection and promotion aborts safely ---
    $dpTarget = Join-Path $TmpRoot "ps_dest_appeared_promote"
    $dpDest = Join-Path $dpTarget "skills\windows-python-powershell-env\SKILL.md"
    $dpPrelude = @'
function global:Copy-Item {
    param([string]$LiteralPath, [string]$Destination, [switch]$Force)
    Microsoft.PowerShell.Management\Copy-Item -LiteralPath $LiteralPath -Destination $Destination -Force:$Force
    if ($Destination -like '*windows-python-powershell-env\SKILL.md.tmp.*') {
        $realDest = $Destination -replace '\.tmp\.[0-9a-fA-F]+$', ''
        [System.IO.File]::WriteAllText($realDest, "RACING_DEST_CONTENT")
    }
}
'@
    $rDp = Invoke-ShadowedInstall -Prelude $dpPrelude -Target $dpTarget
    $dpRb = @($rDp.Output -split "`r?`n" | Where-Object { $_ -match '^Remove-Item -LiteralPath ' })
    $dpDestOk = (Test-Path -LiteralPath $dpDest) -and ([System.IO.File]::ReadAllText($dpDest) -eq "RACING_DEST_CONTENT")
    Assert-True -Cond ($rDp.Exit -ne 0 -and ($rDp.Output -match "FAILED STAGE_PROMOTE_COLLISION") -and $dpDestOk -and ($dpRb.Count -ge 1) -and -not ($dpRb -join "`n" -match "'$([regex]::Escape($dpDest))'")) -Name "PS-DEST-APPEARED-PROMOTE: Destination collision before promotion preserves racing dest and emits staging cleanup" -Detail "exit=$($rDp.Exit) rb=$($dpRb.Count)"

} finally {
    Remove-Item -LiteralPath $TmpRoot -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host "`nINSTALLER_TEST_SUMMARY: passed=$Passed failed=$Failed skipped=$Skipped"
if ($Failed -gt 0) { exit 1 }
exit 0
