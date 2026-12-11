$m = Item 'FB_Synth^Grp^Alpha'
Write-Host "impl was: [$([Plc]::Impl($m))]"
Write-Host ("before   " + (Hash 'FB_Synth.TcPOU'))
[Plc]::SetImpl($m, "Alpha := x > 1;`n")
Write-Host ("set      " + (Hash 'FB_Synth.TcPOU'))
Start-Sleep 2
Write-Host ("+2s      " + (Hash 'FB_Synth.TcPOU'))
# The PLC project as an EnvDTE project, nested under the TwinCAT project.
$plc = $null
function FindPlc($items) { foreach ($pi in $items) { if ($pi.SubProject) { if ($pi.SubProject.Name -eq 'XaeRT') { return $pi.SubProject }; $r = FindPlc $pi.SubProject.ProjectItems; if ($r) { return $r } } ; $r = FindPlc $pi.ProjectItems; if ($r) { return $r } } }
$plc = FindPlc $dte.Solution.Projects.Item(1).ProjectItems
Write-Host "plc project: $($plc.Name) $($plc.FullName) saved=$($plc.Saved)"
if ($plc) { $plc.Save(); Write-Host ("prj.Save " + (Hash 'FB_Synth.TcPOU')) }
$dte.ExecuteCommand('File.SaveAll')
Start-Sleep 2
Write-Host ("SaveAll  " + (Hash 'FB_Synth.TcPOU'))
