function Esc($s) { $s -replace "`r", '\r' -replace "`n", '\n' }
function Try_($label, [scriptblock]$b) { try { $r = & $b; Write-Host "$label ok $r" } catch { Write-Host "$label FAILED: $($_.Exception.Message) $($_.Exception.InnerException.Message)" } }
$st = [TCatSysManagerLib.IECLANGUAGETYPES]::IECLANGUAGE_ST
$pou = Item 'FB_Synth'
Try_ 'method beta' { $n = $pou.CreateChild('beta', 609, '', $st); "decl=[$(Esc ([Plc]::Decl($n)))] impl=[$(Esc ([Plc]::Impl($n)))]" }
Try_ 'property Mode' { $n = $pou.CreateChild('Mode', 611, '', $st); "decl=[$(Esc ([Plc]::Decl($n)))] children=$($n.ChildCount)" }
Try_ 'folder Grp2' { $n = $pou.CreateChild('Grp2', 601, '', $null); "name=$($n.Name)" }
Try_ 'method in folder' { $fo = Item 'FB_Synth^Grp2'; $n = $fo.CreateChild('Delta', 609, '', $st); "ok" }
Try_ 'property in folder' { $fo = Item 'FB_Synth^Grp2'; $n = $fo.CreateChild('Pp', 611, '', $st); "children=$($n.ChildCount)" }
Try_ 'rename Alpha->Zeta' { $a = Item 'FB_Synth^Grp^Alpha'; $a.Name = 'Zeta'; "now=$($a.Name) decl=[$(Esc ([Plc]::Decl($a)))]" }
Try_ 'delete Level' { $pou.DeleteChild('Level'); 'deleted' }
Hashes
