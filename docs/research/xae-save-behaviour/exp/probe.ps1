Hashes
$p = $sys.LookupTreeItem($prj)
function Walk($it, $d) { for ($i = 1; $i -le $it.ChildCount; $i++) { $c = $it.Child($i); Write-Host ("{0}{1}  [type {2}]" -f ('  ' * $d), $c.Name, $c.ItemType); if ($d -lt 4) { Walk $c ($d + 1) } } }
Walk $p 0
$m = Item 'FB_Synth^Alpha'
Write-Host "Alpha decl: [$($m.DeclarationText)]"
Write-Host "Alpha impl: [$($m.ImplementationText)]"
Write-Host "Projects in solution:"
foreach ($pr in $dte.Solution.Projects) { Write-Host " $($pr.Name) $($pr.Kind) $($pr.FullName)" }
Write-Host "DTE windows/docs dirty?"; $dte.Documents | ForEach-Object { Write-Host " doc $($_.FullName) saved=$($_.Saved)" }
Hashes
