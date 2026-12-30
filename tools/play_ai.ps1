# Opens one window and starts a match against the AI.
#   tools\play_ai.ps1 -Half 1    one-minute halves
param([double]$Half = 0)
$godot = & "$PSScriptRoot\find_godot.ps1"
$game = Resolve-Path "$PSScriptRoot\..\game"
if (-not (Test-Path "$game\.godot\global_script_class_cache.cfg")) {
    Start-Process $godot -ArgumentList "--headless", "--path", "`"$game`"", "--import" -NoNewWindow -Wait
}
Start-Process $godot -ArgumentList "--path", "`"$game`"", "--", "--solo", "--half=$Half" -NoNewWindow
