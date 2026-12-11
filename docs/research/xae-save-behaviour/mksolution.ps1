# Makes C:\src\twincat-dev\XaeRoundTrip from Cetos_Units_Tests' solution, as athanor's guide does over SSH.
$ErrorActionPreference = 'Stop'
$src = 'C:\src\twincat-dev\Cetos_Units_Tests'
$dst = 'C:\src\twincat-dev\XaeRoundTrip'
New-Item -ItemType Directory -Force $dst | Out-Null
$sln = [IO.File]::ReadAllText("$src\Cetos_Units_Tests.sln")
$sln = $sln.Replace('"Cetos_Units_Tests", "Cetos_Units_Tests.tsproj"', '"XaeRoundTrip", "XaeRoundTrip.tsproj"')
$sln = $sln.Replace('0B38E22A-4B9F-423C-9FF0-5BAFD57722EA', 'A1A72E47-10BE-4EF8-98C6-A1FE1C060AFA').Replace('D0DD7D21-0B8D-4BC5-AF4F-952F9AC6780F', '7DE9316F-B0A6-4C7E-93BB-88F825A205C9')
[IO.File]::WriteAllText("$dst\XaeRoundTrip.sln", $sln, (New-Object Text.UTF8Encoding $true))
$ts = [IO.File]::ReadAllText("$src\Cetos_Units_Tests.tsproj")
$ts = $ts.Replace('0B38E22A-4B9F-423C-9FF0-5BAFD57722EA', 'A1A72E47-10BE-4EF8-98C6-A1FE1C060AFA').Replace('D0DD7D21-0B8D-4BC5-AF4F-952F9AC6780F', '7DE9316F-B0A6-4C7E-93BB-88F825A205C9')
$ts = $ts.Replace('Z:\athanor\controls\Cetos_Units_Tests\Cetos_Units_Tests', 'Z:\scratch-xae-roundtrip\XaeRT\XaeRT').Replace('Cetos_Units_Tests', 'XaeRT')
$ts = [Text.RegularExpressions.Regex]::Replace($ts, ' TmcHash="[^"]*"', '')
[IO.File]::WriteAllText("$dst\XaeRoundTrip.tsproj", $ts, (New-Object Text.UTF8Encoding $false))
Get-Content "$dst\XaeRoundTrip.tsproj"
Select-String -Path "$dst\XaeRoundTrip.sln" -Pattern 'Project\(' 
