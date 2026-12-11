# Checking a round trip on the XAE VM

Research for [#60](https://github.com/andapony/emacs.d/issues/60), under the map [#57](https://github.com/andapony/emacs.d/issues/57).

**Question.** How can the XAE VM that `~/cetos/athanor/controls/xae/xae.ps1` drives be used to check a round trip: open an edited object file in XAE, have XAE save it, and diff the result against the file we wrote? What access, steps and limits does that involve, and can it run unattended?

Sources: the athanor repo at commit `8974185` (2026-12-11), read only -- nothing was run against the VM -- and Beckhoff's TE1000 Automation Interface documentation on infosys.beckhoff.com. Paths below are relative to `~/cetos/athanor` unless they are URLs.

## Short answer

- **The VM** is a Windows 11 on Arm guest in Parallels on the Mac, running TwinCAT XAE 3.1 Build 4026.28 (TcXaeShell, DTE ProgID `TcXaeShell.DTE.17.0`). It is reached by SSH as the `twincat-vm` host alias (10.211.55.3, key `~/.ssh/twincat_vm`), from the Mac or from an OrbStack container on it. The Mac's `~/cetos` is the Parallels share `\\Mac\cetos`, mapped as `Z:`, so XAE edits the Mac's checkout in place: **the diff is simply `git diff` on the Mac.**
- **`xae.ps1` today** opens a solution, runs Check all objects, Save as library and install, clean/build, activate, and TcUnit. It has **no verb that edits or saves an object.** It saves only as a side effect: XAE rewrites a `.plcproj` it disagrees with when it opens or builds a project, and athanor relies on `git status` afterwards to catch that.
- **XAE does not rewrite an object it has not changed.** Opening, checking, building or installing leaves a `.TcPOU`/`.TcDUT` byte-for-byte alone (athanor's own docs, below). So the existing verbs cannot check a round trip of an *object file*: an edited file we wrote would pass unexamined. To get XAE's own serialization of an object, XAE must be made to *change and save* it.
- **What to add:** a new verb in a copy of `xae.ps1` (or a new driver beside it) that opens a solution containing the object's project, sets the object's text through the Automation Interface (`ITcPlcDeclaration.DeclarationText` / `ITcPlcImplementation.ImplementationText`, per method and property), saves, and quits; then `git diff` (or `cmp`) on the Mac against the file the ST view wrote. Whether a scripted text change is written to disk by a DTE save, and whether XAE writes the *whole* file afresh, is **not documented** and needs a spike (below).
- **Unattended:** yes, in the same way `codegen/cmd/xae` already runs -- from the Mac or a container over SSH, headless in session 0, with a time limit and a kill of XAE's PID on timeout. **Not in CI**: there is no TwinCAT CI runner yet (athanor #95). **Limits:** one VM, one XAE run at a time; about 30 to 70 s per run, most of it starting XAE and opening the solution; the solution must not be open in the desktop XAE; trial licenses expire weekly but only gate the runtime, not editing or saving.

## 1. The VM and how it is reached

| Fact | Source |
|---|---|
| Windows 11 (10.0.26300) on Arm, in Parallels on an Arm Mac; TwinCAT XAE 3.1 Build 4026.28 | `_spikes/xae/README.md` ("Run 2026-12-08 against ..."); `docs/twincat-on-parallels.md` line 21 ("Checked with TwinCAT 3.1 Build 4026.28") |
| XAE is TcXaeShell, started over COM as `TcXaeShell.DTE.17.0` from `C:\Program Files\Beckhoff\TcXaeShell` | `controls/xae/xae.ps1` param block; `_spikes/xae/README.md` answer 1 |
| Installed with `tcpkg` from the Ansible role `twincat_dev` (`TwinCAT.Standard.XAE`, unpinned) | `infra/ansible/roles/twincat_dev/defaults/main.yml` |
| One checkout, on the Mac. `~/cetos` is shared as `\\Mac\cetos`; Windows maps it to `Z:`; XAE opens the repo's projects in place from `Z:\athanor\...`. Git runs on the Mac only | `docs/twincat-on-parallels.md`, "How it fits together" and rules 1-3 |
| XAE solutions live outside the repo, in `C:\src\twincat-dev\` (e.g. `Cetos_Libraries.sln`), naming the repo's `.plcproj` files by `Z:` paths | same, section 3 |
| SSH: OpenSSH Server on Windows, PowerShell as default shell, firewall open to 10.211.55.0/24 only, key login only. Client side: `Host twincat-vm`, `HostName 10.211.55.3`, `IdentityFile ~/.ssh/twincat_vm` (no passphrase) in the Mac's or container's `~/.ssh/config`. A container needs OrbStack's Local Network permission | same, section 6 |
| An SSH logon is session 0: no desktop (a dialog would hang forever), no `Z:` until `net use Z: \\Mac\cetos`, empty Error List (messages are read from the Output window's Build pane), its own XAE instance (cannot reach the desktop's), elevated | same, section 6, "How an SSH session differs from your desktop"; `_spikes/xae/README.md` answers 2-4 |

**Consequence for the ST view.** Because `Z:` *is* the Mac's working tree, XAE's save lands in the same file Emacs wrote. No copying back and forth is needed: write the file on the Mac, have XAE save it, and `git diff` / `cmp` on the Mac. The athanor guide already uses exactly this for hand experiments ("Try a change in XAE first": edit and save in XAE, then `git diff` on the Mac; section 7). An emacs.d check would need the object to live in a project XAE can open from the share -- in practice an athanor project (`controls/...`), or a scratch project placed under `~/cetos` (anything outside `~/cetos` is invisible to the VM).

## 2. What `xae.ps1` does today

`controls/xae/xae.ps1` (273 lines) is the VM side; `codegen/cmd/xae/main.go` is the Mac side, which SSHes in and runs `powershell -NoProfile -STA -ExecutionPolicy Bypass -File \\Mac\cetos\athanor\controls\xae\xae.ps1 <verb> ...`, streams its output and judges it (`codegen/internal/xae`).

Verbs: `license`, `check`, `install`, `build`, `test`, `activate`. Each run:

1. prints the VM's UTC offset and the runtime's `.tclrs` license files;
2. registers a COM message filter that retries `RPC_E_CALL_REJECTED` for up to two minutes (XAE refuses calls while busy);
3. compiles a small C# reader for the Build pane against XAE's EnvDTE assemblies;
4. maps `Z:` if missing;
5. starts a fresh XAE (`New-Object -ComObject TcXaeShell.DTE.17.0`, `SuppressUI`, hidden, `UserControl = $false`) and prints its PID;
6. `$dte.Solution.Open(...)`, then per verb: `LookupTreeItem("TIPC^p^p Project").CheckAllObjects()`, `SaveAsLibrary(...)`, `SolutionBuild.Clean/Build`, `GenerateBootProject`, `ActivateConfiguration`, `StartRestartTwinCAT`, and waiting for TcUnit's xUnit file;
7. quits XAE and waits up to 30 s for its process to exit.

Output protocol: `##xae result NAME pass|fail`, `##xae begin/end BLOCK`, `##xae pid`, `##xae utcoffset`; exit 0/1/2. The Mac side kills the PID over SSH (`taskkill /PID ... /F`) if its time limit (default 10 min) passes.

What it does **not** do: open a single object, change any object's text, or call any save. The solution and projects are fixed (eight libraries in `Cetos_Libraries.sln`, three test solutions, the simulation build), overridable with `-Solution` / `-Projects`.

`controls/Cetos_FDU_SimBuild/setup.ps1` is a second driver in the same style that *creates* things through the Automation Interface (`CreateChild` of a PLC project, `ConsumeXml`), and edits a closed `.tsproj` as text. It shows the pattern works over SSH but does not touch objects.

## 3. What athanor already knows about what XAE saves

- **XAE does not rewrite an unchanged object.** "XAE doesn't rewrite an object it hasn't changed, so building doesn't settle them" (`docs/twincat-on-parallels.md`, section 8). "XAE didn't rewrite the `.TcDUT` files, so these points are still unchecked against a file XAE saved. Edit and save an object in XAE to settle them" (`interfaces/module/README.md`, "Format and style").
- **It does rewrite `.plcproj` files** on open/build when it disagrees: it writes its default `PlcProjectOptions` into a runnable project, its own build into `ProgramVersion`, re-escapes or un-escapes characters in `Description`, and dropped TcUnit's `xUnitEnablePublish` on a first build (`controls/README.md`, "Checked in XAE"; commit `1dc2a84`). Athanor keeps `.plcproj` files as XAE saves them so a run leaves them unchanged, and tells agents to check `git status` after every run (`docs/agents/twincat.md`).
- **The open questions athanor recorded are the same ones #57 lists** under "Not yet specified": whether XAE keeps a comment line before `<TcPlcObject>`, whether it adds `ProductVersion`, the order of pragmas, and line endings. Athanor's procedure to settle them is manual and at the desktop: make a small edit, save, undo, save again, `git diff` (section 8). It has not been done yet.
- **LineIds** are kept out of the files by a per-user XAE option (Tools > Options > TwinCAT > PLC Environment > Write options > *Separate LineIDs* = True), which writes them to `LineIDs.dbg` instead (`controls/README.md`, "Working on them in XAE"). This is a VM setting, not a project one, so a round-trip check's result depends on it; the PLC-Template files with `LineIds` would come back without them on this VM.
- **Line endings: the evidence conflicts.** `.gitattributes` says the controls objects are "LF in the objects and CRLF in the .plcproj, as XAE writes them", but `interfaces/module/README.md` says the generated `.TcDUT` files "keep LF line endings until XAE has been seen to save one". Whether XAE preserves an object's existing line endings or imposes CRLF is unsettled; Skid-VirtualCommissioning's CRLF objects suggest XAE can write CRLF.

## 4. Can it open an edited object, have XAE save it, and let us diff?

Not with today's verbs, for the reason in section 3: XAE would load the file, find nothing *it* changed, and leave it as we wrote it. A diff would always be empty, proving nothing. A check needs XAE to produce its own serialization of the content.

The Automation Interface offers three ways in (Beckhoff TE1000):

1. **Set the text through the object's tree item.** "Each POU with a declaration and implementation area exposes these via the interfaces `ITcPlcDeclaration` and `ITcPlcImplementation`. You can read and set both areas using the properties `DeclarationText` and `ImplementationText`" -- for programs, functions, function blocks, methods and properties (Get/Set) both; actions and transitions implementation only; DUTs, interfaces and GVLs declaration only. Methods and properties are their own tree items (`TIPC^PLC1^PLC1 Project^POUs^MyFB^MyMethod`). ([Reading and setting the declaration and implementation of a POU](https://infosys.beckhoff.com/content/1033/tc3_automationinterface/21842480395.html))
2. **Replace the whole file through `DocumentXml`.** `ITcPlcPou` inherits `DocumentXml` from `ITcXmlDocument`: "Entire object file as XML ... set: replaces the Name attribute with the current caption, sets the ID to an empty value, deletes and overwrites the POU file, and reloads it." ([ITcPlcPou](https://infosys.beckhoff.com/content/1033/tc3_automationinterface/21841383947.html)) Setting it writes *our* XML (adjusted), so it is not a check of XAE's serialization; but *getting* it after a load may show XAE's in-memory view of the file, which is worth comparing in the spike.
3. **Import a file as a new object.** `CreateChild(name, 58, null, pathToPouFile)` on the PLC project node imports a `.TcPOU` (or DUT/GVL file), or an array of paths. ([Creating PLC objects](https://infosys.beckhoff.com/content/1033/tc3_automationinterface/21842468363.html)) This creates a new object in the project, so it suits a scratch project rather than the object's own.

The most faithful check is (1): from the original file, have XAE apply our edit as text -- each section's declaration and implementation from the ST view -- then save, and compare what XAE wrote with what the ST view wrote from the same edit. Byte identity there is #57's "what XAE would itself write".

**What is not documented, and needs a spike before anything is built on it:**

- whether setting `DeclarationText`/`ImplementationText` marks the object dirty and which save writes it: `$dte.ExecuteCommand('File.SaveAll')`, `$dte.Solution.Projects.Item(i).Save()`, or something on the PLC project. No Beckhoff page found says. (Setting them may write immediately, as `DocumentXml` does.)
- whether XAE then writes the whole file in its own format (BOM, line endings, CDATA, attribute order, `LineIds`, `ProductVersion`) or patches only the changed section;
- whether a headless save in session 0 raises any dialog (only open and Check all objects are known to be dialog-free; `_spikes/xae/README.md` answer 2);
- whether adding, removing or renaming a method or property, which #57 puts in scope, can be done the same way: `CreateChild` on the POU for a new method or property, `ITcSmTreeItem` delete and rename for the others. Each mints its own GUID, so the comparison would have to mask GUIDs or copy XAE's into our file.

## 5. What would need adding

A driver -- best kept in emacs.d or a new repo rather than athanor, whose `xae.ps1` is part of athanor's own pipeline -- following `xae.ps1`'s proven skeleton (STA PowerShell, retry filter, map `Z:`, fresh hidden XAE, PID out, `##` lines, `Quit()` and wait), with one new verb, say `roundtrip`:

1. Inputs: a solution path (in `C:\src\twincat-dev`), the PLC project name, the object's tree path, and for each section (declaration, implementation, each method's and property's) the text to set -- passed as files on the share rather than on the SSH command line.
2. Open the solution; `LookupTreeItem` the object and each child; set `DeclarationText` / `ImplementationText`; save (the spike decides how); print a result; quit.
3. On the Mac: `cmp` or `git diff --no-index` between the file the ST view wrote (saved aside) and the file XAE now holds on the share; restore the original afterwards.

Plus, on the athanor side or in a scratch solution, a project for the objects under test, since the VM can open only what is in a solution under `C:\src\twincat-dev` pointing at `Z:` (adding one has been done over SSH by editing a closed `.tsproj`; `docs/twincat-on-parallels.md`, section 3, step 10). A scratch project under `~/cetos` keeps the check away from athanor's working tree and its libraries.

The Mac-side wrapper can copy `codegen/cmd/xae`'s pattern (Go or shell): SSH with a timeout, stream, kill the PID on timeout.

## 6. Running it unattended, and from where

- **From the Mac or an OrbStack container: yes.** `codegen/cmd/xae` already does this with no person present, exit codes for pass/fail/run-failed, and cleanup of a hung XAE. Requirements: the `twincat-vm` key and alias in that machine's `~/.ssh`, and for a container OrbStack's Local Network permission (`docs/twincat-on-parallels.md`, section 6). The VM must be running.
- **From the emacs.d claude-container:** only if that container mounts `~/cetos` (the share) and has the key; the Cetos work container (`claude-cetos`) is the natural one. Not tested.
- **CI: no.** "CI can't build TwinCAT (#95)"; the Linux CI doesn't run TwinCAT (ADR 0008). A TwinCAT CI runner, an x64 Windows machine configured by the same Ansible role, is planned in athanor #95 but does not exist.
- **Not while someone works in the VM's desktop XAE on the same solution.** A desktop XAE with the solution open can save its stale copy over files changed underneath it (rule 3 of the guide). The headless run uses its own XAE instance, but both write the same files on `Z:`.

## 7. Limits

| Limit | Detail | Source |
|---|---|---|
| Time | About 30 to 70 s per run: 8 s to start XAE, ~19 s to open the library solution, 2-3 s per Check all objects; a few seconds for XAE to exit after `Quit()`. A small scratch solution should open faster | `_spikes/xae/README.md`, "Timing"; `docs/agents/twincat.md` |
| Concurrency | One at a time: each run starts its own XAE, and runs share the solutions and the share. One VM per developer; no pool | `docs/agents/twincat.md` ("Run them one at a time") |
| Licensing | The 7-day trial licenses gate the runtime (activation, TcUnit, TF6100), and renewal needs a person at the desktop (captcha). Engineering -- opening, checking, editing, saving -- ran with no license message; whether it needs none was not formally settled, but nothing in athanor reports a license block on check or install | `_spikes/xae/README.md` answer 5; `codegen/internal/xae/license.go`; `docs/twincat-on-parallels.md` section 4 |
| Version | One XAE build, 4026.28, installed unpinned by `tcpkg`. A file saved by another build can differ (e.g. `ProgramVersion` in `.plcproj`; `ProductVersion` in objects if written). A round trip checks "what *this* XAE writes" | `interfaces/module/README.md`; `docs/twincat-on-parallels.md`, Troubleshooting |
| XAE options | *Separate LineIDs* is a per-user option on the VM; the result depends on it | `controls/README.md` |
| Share | Every file read goes through the Parallels share, which is slow for large solutions; the share records no owners, so XAE's Git integration is refused (keep it so) | `docs/twincat-on-parallels.md`, Troubleshooting and section 6 |
| Dialogs | A dialog in session 0 hangs the run; always run under a timeout. Saving headless is untested | same, section 6 |
| Windows on Arm | XAE runs on Windows on Arm; only the user mode runtime is available. Irrelevant to editing and saving | same, line 21 |

## 8. Suggested spike

At the VM, one scratch solution with one PLC project under `~/cetos` holding a few corpus objects (a POU with methods and a property, a DUT, a GVL, an ITF; LF and CRLF variants; one with `LineIds`):

1. Open headless, do nothing, quit: confirm no object file changes (expected, per athanor).
2. Read `DocumentXml`, `DeclarationText`, `ImplementationText` for each; compare with the file.
3. Set each text to itself, save with each candidate save call: which writes, and what changes?
4. Set a one-line body edit, save: record XAE's bytes -- BOM, line endings, CDATA, `LineIds`, `ProductVersion`, attribute order -- and whether untouched sections are rewritten.
5. Add, rename and remove a method through `CreateChild` and the tree item; record GUIDs and folder paths.

Its answers settle both #60's open "how" and several of #57's "Edge cases waiting on what XAE writes".
