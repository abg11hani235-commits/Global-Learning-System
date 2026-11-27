<#
.SYNOPSIS
    Isolated Windows PowerShell 5.1 test suite for scripts/install.ps1.
.DESCRIPTION
    Exercises all 8 path-hardening / junction / reparse-point scenarios and all
    6 failure-injection & rollback scenarios inside isolated temporary directories.
    Never modifies the real user customization directory.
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

} finally {
    Remove-Item -LiteralPath $TmpRoot -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host "`nINSTALLER_TEST_SUMMARY: passed=$Passed failed=$Failed skipped=$Skipped"
if ($Failed -gt 0) { exit 1 }
exit 0
