function Esc($s) { $s -replace "`r", '\r' -replace "`n", '\n' }
# ITF accessor: late-bound
$i = Item 'I_CM^Quality^Get'
foreach ($p in 'DeclarationText','ImplementationText') { try { Write-Host "ITF Get $p = [$(Esc ([System.__ComObject].InvokeMember($p, [Reflection.BindingFlags]::GetProperty, $null, $i, $null)))]" } catch { Write-Host "ITF Get $p : $($_.Exception.InnerException.Message)" } }
$q = Item 'I_CM^Quality'; Write-Host "ITF prop decl = [$(Esc ([Plc]::Decl($q)))]"
$im = Item 'I_CM'; Write-Host "ITF decl = [$(Esc ([Plc]::Decl($im)))]"
try { [System.__ComObject].InvokeMember('DeclarationText', [Reflection.BindingFlags]::SetProperty, $null, $i, @("VAR`nEND_VAR`n// edited`n")) ; Write-Host 'ITF Get decl set' } catch { Write-Host "ITF Get set: $($_.Exception.InnerException.Message)" }
[Plc]::SetDecl($q, [Plc]::Decl($q) + "// edited`n")
# no-op sets
$d = Item 'ST_Test_UnitStatus'; [Plc]::SetDecl($d, [Plc]::Decl($d))
$m = Item 'FB_CM_CV^Public^Commands^SetPosition'; [Plc]::SetImpl($m, [Plc]::Impl($m))
# FolderPath on a property: FB_CM_CV's FailPosition has none; read whether XAE reports one
Hashes
