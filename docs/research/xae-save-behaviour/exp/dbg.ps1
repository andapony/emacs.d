$m = Item 'FB_Synth^Grp^Alpha'
Write-Host "m: $($m.Name) type=$($m.GetType().FullName) itemtype=$($m.ItemType) null=$($null -eq $m)"
try { Write-Host ("invoke decl: [" + [System.__ComObject].InvokeMember('DeclarationText', [Reflection.BindingFlags]::GetProperty, $null, $m, $null) + "]") } catch { Write-Host "invoke: $($_.Exception.InnerException.Message)" }
try { $i = [TCatSysManagerLib.ITcPlcImplementation]$m; Write-Host "ps cast ok: [$($i.ImplementationText)]" } catch { Write-Host "ps cast: $($_.Exception.Message)" }
try { Write-Host "Plc.Decl: [$([Plc]::Decl($m))]" } catch { Write-Host "Decl: $($_.Exception.InnerException)" }
$f = Item 'FB_Synth'
try { Write-Host "FB decl: [$([Plc]::Decl($f))]" } catch { Write-Host "FB Decl: $($_.Exception.InnerException)" }
try { Write-Host "FB impl: [$([Plc]::Impl($f))]" } catch { Write-Host "FB Impl: $($_.Exception.InnerException)" }
