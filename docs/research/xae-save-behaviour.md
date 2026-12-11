# What XAE writes when it edits and saves an object file

Resolves [Have XAE edit and save objects on the VM](https://github.com/andapony/emacs.d/issues/64), on the map [Edit TwinCAT object files as plain Structured Text in Emacs](https://github.com/andapony/emacs.d/issues/57).
Run 2026-12-11 on the XAE VM (`twincat-vm`, TwinCAT XAE 3.1 Build 4026.28, headless in session 0, "Separate LineIDs" on), driven through the Automation Interface.

## Setup

- Scratch project `~/cetos/scratch-xae-roundtrip/XaeRT` (seen by the VM as `Z:\scratch-xae-roundtrip`), its own throwaway git repo, so every XAE write is a `git diff`.  Solution `C:\src\twincat-dev\XaeRoundTrip`, made from `Cetos_Units_Tests`' by `mksolution.ps1`.
- Objects, copied byte for byte: `FB_CM_CV` (athanor, LF, sorted, methods + property + folders), `FB_CM_AI_Test` (athanor, unsorted), `ST_Test_UnitStatus` (DUT), `GVL_U410_EM` (GVL), `I_CM` (ITF, `.TcIO`), `FB_Permissive` (PLC-Template, `LineIds`, `ProductVersion="3.1.4024.12"`), `FB_RecoveryStation` (Skid, CRLF, unsorted), and `FB_Synth` (hand-written: pragmas before `FUNCTION_BLOCK` and `METHOD`, a method in a folder, a property).
- Driver: [`xae-save-behaviour/rt.ps1`](xae-save-behaviour/rt.ps1) (skeleton from athanor's `controls/xae/xae.ps1`) runs one experiment script from [`exp/`](xae-save-behaviour/exp/) in a fresh XAE; [`run.sh`](xae-save-behaviour/run.sh) runs it over SSH with a time limit and kills XAE on a hang.  Evidence of each run is a branch in the scratch repo (`ev-edits`, `ev-noop`, `ev-struct`, `ev-struct2`, `ev-misc`; baseline `master`, and `base2` for the last run).

Two driver traps worth keeping: `DeclarationText`/`ImplementationText` are not reachable late-bound from PowerShell -- cast through `TCatSysManagerLib` (GAC) in a small C# helper; and a function returning an `ITcSmTreeItem` must return it with `,` or PowerShell enumerates its children instead.

## Answers

### How a scripted edit reaches disk (the round-trip spike)

- **Setting `DeclarationText` or `ImplementationText` writes the object file immediately.**  No save call is needed; `Project.Save()` and `File.SaveAll` afterwards change nothing further.  Opening the solution, or reading text, writes nothing.
- **XAE rewrites the whole file**, in its own serialization, whenever any section is set -- **even to the text it already holds** (`ST_Test_UnitStatus`, `FB_CM_CV.SetPosition`: content unchanged, every line now CRLF).
- **Only that object's file is written.**  Every other object file's hash was unchanged in every run.  The `.plcproj` is untouched by text edits; structural edits (create, rename, delete) made XAE add its default `<PlcProjectOptions>` to `ProjectExtensions`, as athanor has seen on open.
- **No dialog** in any edit, create, rename or delete.  One open of the solution hung (145 s, then `Item` failed and `Quit` was rejected) right after a run that had renamed and created; the next identical run was normal.  Cause not found; a driver needs the time limit and kill.

### The open questions from What XAE writes in an object file

| # | Question | Answer (evidence branch) |
|---|---|---|
| 1 | Line endings on save | **CRLF, everywhere**, inside CDATA as well: an LF file comes back CRLF throughout, and text set with `\n` is stored `\r\n`.  A CRLF file stays CRLF.  BOM kept, still no newline after `</TcPlcObject>` (`ev-edits`, `ev-noop`).  athanor's "LF in the objects, as XAE writes them" is wrong: XAE has simply never saved them. |
| 2 | Re-sorting | **Yes.**  A save re-sorts `Method`/`Property` siblings into name order, **case-insensitively** (`Alpha`, `beta1`..`beta4`, `Level`, `Prop8`), methods and properties mixed; `Folder` elements stay first (`ev-edits`: `FB_CM_AI_Test`, `FB_RecoveryStation`; `ev-struct2`).  A rename moves the member to its new place.  Global "Sort by name" vs `SubObjectsSortedByName` not separated (both on). |
| 3 | Scope of a save | The one object file, whole (above).  Apart from CRLF and order, every other byte in it is kept: other members' CDATA (including a missing or present final newline), attribute order, indentation, GUIDs.  Line multisets match except the edit (`ev-edits`). |
| 4 | `ProductVersion` | Follows the project's `WriteProductVersion`: **false drops** an existing `ProductVersion="3.1.4024.12"`; **true writes `ProductVersion="3.1.4026.21"`** -- the PLC component's build, not the XAE shell's 4026.28 -- replacing any older value (`ev-edits`, `ev-misc`). |
| 5 | Stale `LineIds` | With Separate LineIDs on (this VM, athanor's documented setting), a save **drops every in-file `LineIds` block** and writes `LineIDs.dbg` (binary) beside the `.plcproj`.  XAE loaded `FB_Permissive` with its `LineIds` without complaint (`ev-edits`).  Behaviour with Separate LineIDs off not tested. |
| 6 | `FolderPath` on properties and ITF members | **Accepted and kept**: a `Property` with `FolderPath="Grp\"` shows under `Grp` in the tree and survives a save, in a POU and in an ITF (whose `Folder` element is kept too) (`ev-misc`).  The Automation Interface cannot create a method or property inside a folder (`CreateChild` on a folder fails), so whether XAE itself writes it is unseen, but it reads it. |
| 7 | Rename keeps the GUID | **Yes**: `Name` and the declared name change, the `Id` stays.  XAE's rename is a **refactoring**: it also rewrote a call `AModuleFaultIsBad();` in the POU body (not the string literal `'AModuleFaultIsBad'`), and wrote `XaeRT.tmcRefac` beside the project recording the rename (`ev-struct`, `ev-struct2`). |
| 8 | `]]>` in code | Split as `]]]]><![CDATA[>` (`ev-edits`). |
| 9 | `ObjectProperties` | **Not seen**: nothing done here produced it, and the Automation Interface has no call found that would.  Keep treating it as opaque XML to preserve. |
| 10 | CDATA normalisation | **None** beyond `\n` to `\r\n`: trailing spaces, tabs, three trailing blank lines, and a declaration with no final newline all stored exactly (`ev-misc`). |
| 11 | Pragmas before `FUNCTION_BLOCK`/`METHOD` | Kept as written (`ev-edits`, `ev-misc`). |

### What XAE writes for new members

- **Method** (`CreateChild(name, 609, '', vInfo)`; `vInfo` a return type string, or `null` for none): fresh braced lowercase v4 `Id`; declaration `METHOD name : TYPE` with **no** final newline and no `VAR` block; `<Implementation><ST><![CDATA[]]></ST></Implementation>`.  `vInfo` is taken literally (`'ST'` gave `METHOD beta2 : ST`).
- **Property** (`611`, `vInfo` the type): declaration `PROPERTY PUBLIC name : TYPE`, **no accessors** created.  An accessor (`CreateChild('Set', 614, '', $null)`) gets its own fresh GUID, declaration `PUBLIC\nVAR\nEND_VAR` (no final newline), empty body, and goes after `Get`.
- **Folder** (`601` under a POU): `<Folder Name Id />`, among the folders in name order.
- **Delete** removes the element and nothing else.
- **ITF accessors** (`Get` 654, `Set` 655) expose neither `ITcPlcDeclaration` nor anything late-bound: their text cannot be set through the Automation Interface.  The ITF property's own declaration can.

## What this means for the map

- "What XAE itself would write" for an edited object is: CRLF throughout, members re-sorted case-insensitively, `ProductVersion` per the project's `WriteProductVersion`, no in-file `LineIds` (on a Separate LineIDs machine), CDATA otherwise verbatim.  For athanor's LF, hand-ordered files, matching XAE exactly means the first edit converts the whole file to CRLF and may reorder it -- a real choice between "indistinguishable from XAE" and "smallest diff", now for a grilling ticket.
- XAE's rename refactors callers; a rename made as text in the ST view would not.  Worth weighing in the view's format and rename handling.
- The round-trip check is feasible as designed: set each section's text from the ST view through the Automation Interface, and XAE writes its own file at once; compare with ours.  ITF accessors are the exception: their text can't be set this way.
