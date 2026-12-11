function Esc($s) { $s -replace "`r", '\r' -replace "`n", '\n' }
function Try_($label, [scriptblock]$b) { try { $r = & $b; Write-Host "$label ok $r" } catch { Write-Host "$label FAILED: $($_.Exception.InnerException.Message) $($_.Exception.Message.Substring(0,[Math]::Min(160,$_.Exception.Message.Length)))" } }
$pou = Item 'FB_Synth'
$i = 0
foreach ($v in @($null, 'ST', 'BOOL', [string[]]@('ST','BOOL'), [string[]]@('BOOL'))) {
  $i++; $nm = "beta$i"
  $desc = if ($null -eq $v) { 'null' } else { "$($v.GetType().Name):$($v -join ',')" }
  Try_ "method $nm vInfo=$desc" { $n = $pou.CreateChild($nm, 609, '', $v); "decl=[$(Esc ([Plc]::Decl($n)))]" }
}
foreach ($v in @($null, [string[]]@('INT'), 'INT')) {
  $i++; $nm = "Prop$i"
  $desc = if ($null -eq $v) { 'null' } else { "$($v.GetType().Name):$($v -join ',')" }
  Try_ "property $nm vInfo=$desc" { $n = $pou.CreateChild($nm, 611, '', $v); "decl=[$(Esc ([Plc]::Decl($n)))] children=$($n.ChildCount)" }
}
Try_ 'rename A->Z in AI_Test' { $a = Item 'FB_CM_AI_Test^Tests^AModuleFaultIsBad'; $a.Name = 'ZModuleFaultIsBad'; 'renamed' }
Hashes
