# Opens a host and a client side by side on this machine.
#   tools\run_two.ps1 -Rtt 100 -Loss 2
#   tools\run_two.ps1 -HostPad 0 -ClientPad 1    one gamepad per window, both always active
param([int]$Rtt = 0, [int]$Loss = 0, [string]$HostPad = "", [string]$ClientPad = "")
$godot = & "$PSScriptRoot\find_godot.ps1"
$game = Resolve-Path "$PSScriptRoot\..\game"
if (-not (Test-Path "$game\.godot\global_script_class_cache.cfg")) {
    Start-Process $godot -ArgumentList "--headless", "--path", "`"$game`"", "--import" -NoNewWindow -Wait
}
$common = "--path", "`"$game`"", "--resolution", "940x529"
$hostArgs = $common + @("--position", "10,200", "--", "--host", "--rtt=$Rtt", "--loss=$Loss")
$joinArgs = $common + @("--position", "960,200", "--", "--join=127.0.0.1")
if ($HostPad) { $hostArgs += "--pad=$HostPad" }
if ($ClientPad) { $joinArgs += "--pad=$ClientPad" }
Start-Process $godot -ArgumentList $hostArgs -NoNewWindow
Start-Process $godot -ArgumentList $joinArgs -NoNewWindow
