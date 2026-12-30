# Runs every headless test, split across several Godot processes to save time.
param([int]$Shards = [Math]::Max(2, [Math]::Min(8, [Environment]::ProcessorCount / 2)))
$godot = & "$PSScriptRoot\find_godot.ps1"
$game = Resolve-Path "$PSScriptRoot\..\game"
$logs = Join-Path ([IO.Path]::GetTempPath()) "premierrugby-tests-$PID"
New-Item -ItemType Directory $logs | Out-Null

# Godot must register script classes before tests can use them. Skip that if no file changed since.
$stamp = Join-Path $game ".godot\test_import_stamp"
$newest = Get-ChildItem $game -Recurse -File | Where-Object { $_.FullName -notlike "*\.godot\*" } |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not (Test-Path $stamp) -or $newest.LastWriteTime -gt (Get-Item $stamp).LastWriteTime) {
    Start-Process $godot -ArgumentList "--headless", "--path", "`"$game`"", "--import" -NoNewWindow -Wait `
        -RedirectStandardOutput "$logs\import.txt" -RedirectStandardError "$logs\import.err.txt"
    Set-Content $stamp "" -Encoding ascii
}

$running = foreach ($i in 1..$Shards) {
    $p = Start-Process $godot -PassThru -NoNewWindow -RedirectStandardOutput "$logs\$i.txt" -RedirectStandardError "$logs\$i.err.txt" `
        -ArgumentList "--headless", "--path", "`"$game`"", "-s", "res://tests/run_tests.gd", "--", "--shard=$i/$Shards"
    $null = $p.Handle  # Keeps ExitCode readable after the process ends.
    $p
}
$failed = $false
foreach ($p in $running) {
    if (-not $p.WaitForExit(90000)) { $p.Kill(); $failed = $true; Write-Host "A test process timed out" }
    elseif ($p.ExitCode -ne 0) { $failed = $true }
}
foreach ($i in 1..$Shards) {
    Get-Content "$logs\$i.txt" | Where-Object { $_ -and $_ -notmatch "^Godot Engine" }
    # A script error can repeat every tick, so show only the start.
    Get-Content "$logs\$i.err.txt" | Select-Object -First 20
    if (Select-String -Path "$logs\*.err.txt" -Pattern "SCRIPT ERROR" -Quiet) { $failed = $true }
}
Remove-Item -Recurse $logs
if ($failed) { Write-Host "`nTESTS FAILED"; exit 1 }
Write-Host "`nALL TESTS PASSED"
