function Show($label, $o) { Write-Host "--- $label decl: [$(([Plc]::Decl($o)) -replace "`r", '\r' -replace "`n", '\n')]" }
# 1 scope: one method body in an LF, sorted, athanor file
$m = Item 'FB_CM_CV^Protected^Logic^StatusOut'; $t = [Plc]::Impl($m); [Plc]::SetImpl($m, $t + "// edited`n")
Write-Host "impl as read back: [$(([Plc]::Impl($m)) -replace "`r", '\r' -replace "`n", '\n' | ForEach-Object { $_.Substring([Math]::Max(0, $_.Length - 40)) })]"
# 2 unsorted file
$m = Item 'FB_CM_AI_Test^Tests^ScalesTheLoopCurrent'; [Plc]::SetImpl($m, [Plc]::Impl($m) + "// edited`n")
# 3 LineIds + ProductVersion 4024.12
$m = Item 'FB_Permissive^Public^Control^Reset'; [Plc]::SetImpl($m, [Plc]::Impl($m) + "// edited`n")
# 4 CRLF file
$m = Item 'FB_RecoveryStation^Public^Control^Reset'; [Plc]::SetImpl($m, [Plc]::Impl($m) + "// edited`r`n")
# 5 ]]> in code, pragma kept, decl edit
$m = Item 'FB_Synth^Grp^Alpha'
[Plc]::SetImpl($m, "Alpha := x > 0; // a ]]> in a comment`n")
[Plc]::SetDecl($m, ([Plc]::Decl($m)).Replace('x	: INT;', 'x	: DINT;'))
Show 'Alpha' $m
# 6 GVL, DUT, ITF property accessor decl
$g = Item 'GVL_U410_EM'; [Plc]::SetDecl($g, ([Plc]::Decl($g)) + "// edited`n")
$i = Item 'I_CM^Quality^Get'; Show 'I_CM.Quality.Get' $i; [Plc]::SetDecl($i, "VAR`nEND_VAR`n// edited`n")
# 7 unchanged text set again
$d = Item 'ST_Test_UnitStatus'; [Plc]::SetDecl($d, [Plc]::Decl($d))
Hashes
