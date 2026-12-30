# Returns the path to Godot: the GODOT environment variable, then PATH, then Documents.
if ($env:GODOT) { return $env:GODOT }
$cmd = Get-Command godot -ErrorAction SilentlyContinue
if ($cmd) { return $cmd.Source }
$found = Get-ChildItem "$HOME\Documents\Godot_v4.7*_console.exe", "$HOME\Documents\Godot_v4.7*\Godot_v4.7*_console.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
if ($found) { return $found.FullName }
throw "Godot 4.7 was not found. Set the GODOT environment variable to the path of the Godot executable."
