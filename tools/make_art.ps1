# Makes the PNG files in game\art and the WAV files in game\audio again.
# Overwrites any you have replaced by hand.
$godot = & "$PSScriptRoot\find_godot.ps1"
$game = Resolve-Path "$PSScriptRoot\..\game"
Start-Process $godot -ArgumentList "--headless", "--path", "`"$game`"", "-s", "res://art/make_art.gd" -NoNewWindow -Wait
Start-Process $godot -ArgumentList "--headless", "--path", "`"$game`"", "-s", "res://audio/make_sound.gd" -NoNewWindow -Wait
Start-Process $godot -ArgumentList "--headless", "--path", "`"$game`"", "--import" -NoNewWindow -Wait
