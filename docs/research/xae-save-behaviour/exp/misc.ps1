function Esc($s) { $s -replace "`r", '\r' -replace "`n", '\n' -replace "`t", '\t' }
function Try_($label, [scriptblock]$b) { try { $r = & $b; Write-Host "$label ok $r" } catch { Write-Host "$label FAILED: $($_.Exception.InnerException.Message) $($_.Exception.Message.Substring(0,[Math]::Min(200,$_.Exception.Message.Length)))" } }
function Walk($it, $d) { for ($i = 1; $i -le $it.ChildCount; $i++) { $c = $it.Child($i); Write-Host ("{0}{1}  [{2}]" -f ('  ' * $d), $c.Name, $c.ItemType); Walk $c ($d + 1) } }
Walk (Item 'FB_Synth') 1; Walk (Item 'I_CM') 1
Try_ 'trailing ws impl' { $m = Item 'FB_Synth^Grp^Alpha'; [Plc]::SetImpl($m, "Alpha := x > 0;   `n`n`n"); "read back [$(Esc ([Plc]::Impl($m)))]" }
Try_ 'trailing ws decl' { $m = Item 'FB_Synth^Grp^Alpha'; [Plc]::SetDecl($m, "{attribute 'hide'}`nMETHOD Alpha : BOOL`t`nVAR_INPUT`n`tx`t: INT;  `nEND_VAR"); "read back [$(Esc ([Plc]::Decl($m)))]" }
Try_ 'Set on Level' { $l = Item 'FB_Synth^Grp^Level'; $n = $l.CreateChild('Set', 614, '', $null); "decl=[$(Esc ([Plc]::Decl($n)))] impl=[$(Esc ([Plc]::Impl($n)))]" }
Try_ 'Level path no folder' { $l = Item 'FB_Synth^Level'; 'found at root' }
Try_ 'ITF prop edit' { $q = Item 'I_CM^Quality'; [Plc]::SetDecl($q, [Plc]::Decl($q)) ; 'ok' }
Try_ 'Permissive edit' { $m = Item 'FB_Permissive^Public^Control^Reset'; [Plc]::SetImpl($m, [Plc]::Impl($m)); 'ok' }
Try_ 'Synth decl noop' { $f = Item 'FB_Synth'; [Plc]::SetDecl($f, [Plc]::Decl($f)); 'ok' }
Hashes
