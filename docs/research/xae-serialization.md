# What XAE writes in an object file

Research for [#59](https://github.com/andapony/emacs.d/issues/59), a
ticket of the map [#57](https://github.com/andapony/emacs.d/issues/57)
(edit TwinCAT object files as plain Structured Text).  Analysed
2026-12-11.

The corpus was read mechanically, with scripts kept outside it:
`~/cetos/athanor/controls` (96 object files at the time of the last
run; another session was adding files while this ran),
`~/cetos/PLC-Template` (118) and `~/cetos/Skid-VirtualCommissioning`
(40).  The Beckhoff sources are InfoSys pages, cited where used.

## First, a caveat about provenance

**Most of the corpus was not written by XAE.**  XAE accepts it
(it builds, installs and passes tests), but agents wrote most of it to
look like XAE's output:

- athanor's `controls/` was written outside XAE.  Its style skill
  (`athanor/.claude/skills/cetos-controls-style/SKILL.md`, "Editing
  outside XAE") gives the rules the agents follow.
  `athanor/controls/README.md` ("Checked in XAE") records that XAE
  4026.28 installs these libraries "and leave[s] their files unchanged".
  Its `docs/twincat-on-parallels.md` §8 says that "XAE doesn't rewrite
  an object it hasn't changed".  So no file in `controls/` shows what
  XAE writes.  It shows only what XAE accepts.
- PLC-Template's history on GitHub
  (`github.com/dubelandy/PLC-Template/commits/main`) has 11 commits by
  a human (AndyHeirloom), which are XAE saves, and 14 by `claude`.
  Those 14 include `FB_PID.TcPOU`, `FB_VFD.TcPOU` and the restructure
  that moved every file.  Its style skill
  (`PLC-Template/.claude/skills/machinelibrary-style/SKILL.md`,
  "Editing files outside TwinCAT") gives the same kind of rules.
- Skid-VirtualCommissioning derives from PLC-Template (same
  `ProductVersion`, same layout).  Its history was not checked.

So the rules below are graded:

- **XAE-observed**: seen in a file XAE saved.  The main evidence is
  PLC-Template commit `42fa493` ("updated naming", by AndyHeirloom),
  which adds `FB_Axis.TcPOU`, `FB_VFD.TcPOU` and `I_SpeedController.TcIO`
  as XAE saved them.  Files that still carry in-file `LineIds` or
  non-v4 GUIDs (`RTO.TcPOU`) are also XAE residue.
- **Documented**: stated on a Beckhoff InfoSys page.
- **Accepted**: true of every corpus file, so XAE 4024/4026 at least
  accepts it, but XAE has not been seen writing it.

## The file, line by line

Every object file in all three repos has this shape (**accepted**, and
**XAE-observed** in `42fa493`).  `⇥` marks a tab inside CDATA, and the
indentation outside CDATA is two spaces per level:

```
﻿<?xml version="1.0" encoding="utf-8"?>
<TcPlcObject Version="1.1.0.1" ProductVersion="3.1.4024.12">
  <POU Name="FB_X" Id="{…}" SpecialFunc="None">
    <Declaration><![CDATA[FUNCTION_BLOCK FB_X
…]]></Declaration>
    <Implementation>
      <ST><![CDATA[…]]></ST>
    </Implementation>
    <Folder Name="Public" Id="{…}">
      <Folder Name="Commands" Id="{…}" />
    </Folder>
    <Method Name="Start" Id="{…}" FolderPath="Public\Commands\">
      <Declaration><![CDATA[METHOD PUBLIC Start : BOOL
]]></Declaration>
      <Implementation>
        <ST><![CDATA[…]]></ST>
      </Implementation>
    </Method>
    <Property Name="Running" Id="{…}">
      <Declaration><![CDATA[PROPERTY PUBLIC Running : BOOL]]></Declaration>
      <Get Name="Get" Id="{…}">
        <Declaration><![CDATA[VAR
END_VAR
]]></Declaration>
        <Implementation>
          <ST><![CDATA[Running := …;]]></ST>
        </Implementation>
      </Get>
    </Property>
    <LineIds Name="FB_X">
      <LineId Id="9" Count="0" />
    </LineIds>
  </POU>
</TcPlcObject>
```

The last line has no newline after `</TcPlcObject>`.

### Encoding, line endings, end of file

| Point | Corpus | Grade |
|---|---|---|
| UTF-8 BOM | all 254 files | accepted; XAE-observed (PLC-Template) |
| XML declaration | exactly `<?xml version="1.0" encoding="utf-8"?>`, line 1 | accepted, XAE-observed |
| Line endings | athanor and PLC-Template working trees: LF in every file; Skid: CRLF in every file; never mixed within a file | see below |
| End of file | no newline after `</TcPlcObject>` in all 254; `42fa493`'s diff shows "No newline at end of file" | XAE-observed |
| Blank lines or trailing whitespace outside CDATA | none | accepted |

The line endings on disk are git's doing, not XAE's.  Skid's
`.gitattributes` sets `*.TcPOU text eol=crlf` (likewise `.TcDUT`,
`.TcGVL`, `.plcproj`; *not* `.TcIO`) under `* text=auto` ("TwinCAT
files keep Windows line endings on every checkout").  PLC-Template has
no attributes, so its LF is whatever its committers' `autocrlf` made of
XAE's output.  athanor marks `controls/**` `-text`, saying the objects
are LF "as XAE writes them".  But its objects were not written by XAE,
and `interfaces/module/README.md` says the generated `.TcDUT` files
"keep LF line endings until XAE has been seen to save one".  XAE reads
both LF and CRLF files (athanor's LF files build in 4026.28).  **What
XAE writes when it saves an LF file is unknown.**  The tool must keep
each file's own line ending, never assume one.

### `TcPlcObject`: `Version` and `ProductVersion`

- `Version="1.1.0.1"` in every file.  **Documented**: 1.1.0.1 is the
  XML storage format and 1.2.0.0 is Base64, which is optional from
  4024 and only for graphical objects, visualisations and the like
  ([Command Properties (object)](https://infosys.beckhoff.com/content/1033/tc3_plc_intro/3245438475.html)).
  An ST object is therefore always 1.1.0.1.
- `ProductVersion` is the build that saved the file, and is written
  only if the project says so.  **Documented**: the "Write
  ProductVersion" property, set with "Write product version in files"
  under the PLC project's Category Advanced (same page).  The corpus
  bears this out.  PLC-Template's and Skid's `.plcproj` have
  `<WriteProductVersion>true</WriteProductVersion>` and every object
  has `ProductVersion="3.1.4024.12"`.  Every athanor `.plcproj` has
  `false` (with `ProgramVersion` 3.1.4026.28) and no athanor object has
  the attribute.
- So the `ProductVersion` attribute says nothing about the format.  It
  is a stamp of the XAE build that last saved the object.  Reading:
  accept it present or absent, with any value.  Writing back: keep
  the file's own `TcPlcObject` line byte for byte.  A save from XAE
  4026 in a `WriteProductVersion=true` project would presumably stamp
  `3.1.4026.x`.  That is a churn XAE itself makes, not one the tool
  must imitate.

### Object elements

| Type | Ext | Root child | Attributes, in order | Children, in order |
|---|---|---|---|---|
| POU (PROGRAM, FUNCTION_BLOCK, FUNCTION) | `.TcPOU` | `POU` | `Name`, `Id`, `SpecialFunc="None"` (the only value seen, 121 files) | `Declaration`, `Implementation`, `Folder`*, then `Method`/`Property`*, then `LineIds`* |
| DUT | `.TcDUT` | `DUT` | `Name`, `Id` | `Declaration` |
| GVL | `.TcGVL` | `GVL` | `Name`, `Id` | `Declaration` |
| ITF | `.TcIO` | `Itf` (sic) | `Name`, `Id` | `Declaration`, then `Method`/`Property`* |

`Name` equals the file's stem and the name in the declaration in every
file.  `Implementation` holds exactly one `<ST>`, because every
implementation in the corpus is ST.  No `Action`, `Transition`,
`ObjectProperties`, XML comment or entity outside CDATA occurs in the
corpus.  (athanor's *generated* libraries, outside `controls/`, add an
XML comment on line 2, a separate experiment that is also unverified
against an XAE save: `interfaces/module/README.md`.)

### Members

- **Method in a POU**: `<Method Name Id [FolderPath]>` holding
  `Declaration`, then `Implementation/ST`.  (XAE-observed in
  `42fa493`, accepted everywhere.)
- **Method in an ITF**: `<Method Name Id>` holding only
  `Declaration`, with no `Implementation` element at all
  (XAE-observed: `I_SpeedController.TcIO` in `42fa493`).
- **Property in a POU**: `<Property Name Id>` holding `Declaration`
  (`PROPERTY [modifiers] Name : Type`), then `Get` and/or `Set`, Get
  first.  Each accessor is `<Get Name="Get" Id>` or `<Set Name="Set" Id>`
  with its own GUID, holding a `Declaration` (always `VAR\nEND_VAR\n`
  in the corpus) and `Implementation/ST`.  (Accepted; one XAE-residue
  example, `RTO.TcPOU`.)
- **Property in an ITF**: the same, but each accessor has only its
  `Declaration` (athanor's `I_CM`, `I_CM_Device`, `I_EM`; accepted
  only.  PLC-Template has no ITF property.)
- A property that is read-only has only `Get`, and a write-only one
  only `Set`.
- The `Name` attribute equals the name declared after
  `METHOD`/`PROPERTY` and its modifiers in all 880 methods and 32
  properties.
- No property carries `FolderPath` anywhere in the corpus, though some
  sit beside methods that do.  Whether XAE writes `FolderPath` on a
  property in a folder is **unknown**.

### Folders

- A POU's method folders are `Folder` elements, each with its own
  GUID.  They are nested to mirror the folder tree, self-closing when
  a folder has no subfolder, and placed after the POU's
  `Implementation` and before every member (XAE-observed in
  `FB_Axis`/`FB_VFD` of `42fa493`; also PLC-Template's skill).
- Members do not nest inside `Folder`.  Each method names its folder in
  `FolderPath`: the folder names joined by `\`, *with* a trailing `\`
  (`Public\Commands\`).  All 855 `FolderPath`s in the corpus end in `\`
  and name a folder that exists in the tree.  A method at the top
  level has no `FolderPath`.
- Sibling `Folder` elements are in name order in every file (43 with
  several).
- Empty folders survive.  PLC-Template's `FB_ActuatorAnalog` keeps
  `Public\Commands\`, `Public\Control\` and `_ENUMs\` with no method
  in them.  Removing the last method from a folder must not remove the
  folder.

### Order of members

**Documented**: the Write options page says that with "Sort by name"
TRUE, the default, "the subelements of POUs (actions, methods,
properties) are sorted by name and not by internal ID"
([Dialog Options – Write Options](https://infosys.beckhoff.com/content/1033/tc3_userinterface/4692665483.html)).
Command Properties (object) calls the alternative "GUID order".  In
the project file this is `<SubObjectsSortedByName>True</SubObjectsSortedByName>`,
which every corpus `.plcproj` has except
`athanor/controls/Cetos_FDU_SimBuild`, where it is absent.

Methods and properties are interleaved in that order, not grouped by
kind (`RTO.TcPOU`: `Reset`, property `RunTime`, `Start`, `Stop`), and
folders play no part (`FB_Axis` in `42fa493`).  The `LineIds` blocks
are in the same order.

The corpus is not consistent with this:

- 74 POUs and ITFs with several members are in case-insensitive name
  order.
- 13 of the 74 are in case-insensitive but not case-sensitive order
  (athanor, `APumpFault…` after `AbortPuts…`).
- 20 files (5 PLC-Template, 7 Skid, 8 athanor) are in neither name nor
  GUID order.  PLC-Template's `FB_PID` is sorted up to a point and then
  has members appended at the end.  Its history shows `claude` wrote
  it, so the unsorted files are agent appends, not XAE output.

Still **unknown**: whether XAE re-sorts an unsorted file on its next
save (expected, if a save rewrites the whole object), and whether its
name order is case-sensitive.

### CDATA

- Every `Declaration` and `ST` holds exactly one CDATA section, opened
  on the element's own line right after the start tag and closed
  immediately before the end tag (`…]]></Declaration>`).  None starts
  with a newline.
- The text is verbatim, with no trailing newline added or removed.
  Whether a CDATA section ends `\n]]>` or `x]]>` varies within one file
  and one repo.  For example, PLC-Template's POU declarations: 90 end
  with a newline, 137 do not.  In XAE-saved `I_SpeedController`,
  `METHOD PUBLIC JogFwd ]]>` keeps a trailing space while
  `ReadStatus` ends `…Status\n]]>`.  An empty body is
  `<ST><![CDATA[]]></ST>`, with the `Implementation` element kept (51
  cases).  The ST view must therefore keep each section's exact text,
  including its final newline or lack of one and its trailing
  whitespace (108 PLC-Template sections have trailing whitespace on
  some line).
- Indentation inside CDATA is the user's, mostly tabs (tab width 4 is
  the house style in both style skills).  Some lines are indented with
  spaces.
- No CDATA content contains `]]>`, so how XAE escapes it (presumably
  by splitting the section) is **unknown**.  The tool should refuse
  such a view.

### GUIDs (`Id`)

- Braced, lowercase, 8-4-4-4-12: `{e081533c-fdb1-4025-847e-c3bb1b1caa36}`.
  All 1,484 GUIDs in the corpus are lowercase.
- New GUIDs that XAE minted are random version 4 (`42fa493`: the third
  group starts with `4`, and the variant is 8/9/a/b).  Every athanor and
  Skid GUID is v4.  11 PLC-Template GUIDs are not RFC 4122 at all
  (version nibble `0`, any variant: `RTO`'s
  `{7bd5f544-ace3-0fd8-1320-69915a65ae31}`).  They are older objects
  brought in from HeirloomLibrary, and XAE has kept them.  So XAE
  treats an existing `Id` as opaque, and the tool must too.
- Every object, method, property, accessor and folder has its own
  `Id`.  No GUID repeats within a repo.
- A file moved with its content unchanged keeps its GUIDs (the 100%
  renames in `42fa493`).  Whether XAE keeps a method's GUID when the
  method is *renamed* is **unknown**, but likely, since the GUID is the
  object's identity.
- athanor's generators use name-based v5 GUIDs for generated objects
  (`codegen/internal/twincat/twincat.go`, `codegen/internal/plcobj/plcobj.go`),
  and XAE accepts them.  For hand edits, both style skills say "a fresh
  random GUID".

### `LineIds`

- Present only when the project stores line IDs in the object.
  **Documented**: "Separate LineIDs" TRUE (the default) writes them to
  `LineIDs.dbg` instead.  From 4026, "Write Line IDs" (default FALSE for
  new projects) can turn them off entirely
  ([Write Options](https://infosys.beckhoff.com/content/1033/tc3_userinterface/4692665483.html);
  [Project settings, source control](https://infosys.beckhoff.com/content/1033/tc3_sourcecontrol/767894795.html):
  "By default, they are stored at the end of a POU").  athanor sets
  Separate LineIDs (`controls/README.md`).  Only 4 PLC-Template files
  (26 blocks) still carry them.  They are XAE residue that agents have
  been deleting ("Stale `<LineIds>` blocks can be deleted; TwinCAT
  regenerates them", PLC-Template's skill, not verified).
- Shape, checked in all 26 blocks:
  - one `<LineIds Name="…">` per implementation, named `POU`,
    `POU.Method` or `POU.Property.Get`/`.Set`;
  - the blocks are the POU's last children, in name order, and cover
    every implementation, an empty body included;
  - each `<LineId Id="n" Count="k" />` stands for `k+1` lines with
    consecutive IDs from `n`, and the counts sum to the body's line
    count (newlines + 1) in all 26 blocks;
  - the IDs are per implementation, not per file.  A fresh method's
    single line is typically `Id="5"`, and an accessor's `Id="2"`.
    Edited bodies get new IDs above the old maximum, with the
    original last line keeping its low ID (`FB_Permissive`:
    `404 +3, 437, 408 +4, 349`).
- ITFs, DUTs and GVLs have none.

## What a new method or property must look like

For XAE to take an added member as its own, it should be exactly what
XAE would have written:

1. **Element**:
   - a method is `<Method Name="M" Id="{v4}">`, adding
     ` FolderPath="A\B\"` (trailing backslash) only if it is in a folder;
   - a property is `<Property Name="P" Id="{v4}">`, with no
     `FolderPath` (see uncertainties);
   - attributes are in that order, the GUID braced, lowercase and
     freshly random, and unique in the project.
2. **Children**:
   - a POU method holds `Declaration`, then `Implementation` with one `ST`;
   - an ITF method holds `Declaration` only;
   - a property holds `Declaration`, then `<Get Name="Get" Id="{v4}">`
     and/or `<Set Name="Set" Id="{v4}">`, Get first, each with its own
     GUID.  In a POU each accessor holds `Declaration` and
     `Implementation/ST`; in an ITF, `Declaration` only.  An accessor's
     declaration is `VAR\nEND_VAR\n` unless it has locals.
3. **Declaration text** begins `METHOD`/`PROPERTY`, then modifiers, then
   the same name as `Name`.  The CDATA holds the view's text verbatim:
   the tool adds no newline, and an empty body is `<![CDATA[]]>`.
4. **Position**:
   - in a project with `SubObjectsSortedByName` True (all of the
     corpus), among the `Method`/`Property` siblings in name order,
     ignoring kind and folder;
   - after every `Folder`, and before any `LineIds`;
   - otherwise, presumably appended at the end (creation order).
5. **Folder**: a new folder in the method's path gets its `Folder`
   element and GUID, nested under its parent, among its siblings in name
   order, and self-closing if it has no subfolders.  Folders already
   there keep their GUIDs, and an emptied folder stays.
6. **Indentation and layout**: two spaces per level outside CDATA,
   one element per line, the file's own line ending, no blank lines,
   and still no newline after `</TcPlcObject>`.
7. **LineIds**: write none where the file has none.  In a file that has
   them, the safe choices are to add a block for each new
   implementation (one `<LineId Id="…" Count="lines-1" />`, in name
   order) or to drop the blocks of changed bodies.  Which XAE prefers
   is an open question (below).
8. **Everything else is untouched**: the XML declaration, the
   `TcPlcObject` line, other members' bytes, and the order of existing
   members.  A rename keeps the GUID and changes `Name`, the declared
   name and, in a LineIds file, that member's `LineIds Name`.  A
   rename also moves the member to its new place in name order, since
   XAE would.

## Open questions that only XAE can settle

Run on the XAE VM (`athanor/controls/xae/xae.ps1`).  The Automation
Interface can make XAE create and save members headlessly, without
editing by hand.  Each question is settled by diffing the saved
files.

1. **Line endings on save.**  Does XAE keep an LF file LF, or write
   CRLF?  (athanor's claim of "LF, as XAE writes them" is untested.)
   And does it write CRLF inside CDATA as well as between elements?
2. **Re-sorting.**  Does a save re-sort an unsorted file such as
   `FB_CM_AI_Test`?  Is name order case-sensitive?  Is a folder's
   position independent of its members?  Does the global "Sort by
   name" option or the project's `SubObjectsSortedByName` win?
3. **Scope of a save.**  When one method changes, does XAE rewrite only
   that object file, keeping its siblings' bytes, including unsorted
   order and CDATA trailing newlines?  (Expected yes:
   `twincat-on-parallels.md` §8, "XAE doesn't rewrite an object it
   hasn't changed".)
4. **`ProductVersion`.**  With `WriteProductVersion` true, does a 4026
   save rewrite `3.1.4024.12` to its own build?  With it false, does a
   save drop an existing attribute?
5. **Stale `LineIds`.**  Does XAE accept counts that no longer match
   the body, and does it regenerate the blocks or keep them?  Does a
   project with Separate LineIDs strip in-file `LineIds` on save?
6. **Property in a folder.**  Does XAE put `FolderPath` on a
   `Property`?  And on an ITF member?
7. **Rename.**  Does renaming a method in XAE keep its GUID?
8. **`]]>` in code**, for example in a string or comment: how is it
   split?
9. **`ObjectProperties`.**  It is absent from the corpus.  Where does
   XAE put it, and what does it hold (exclude from build, a
   per-object Sort or LineIds override)?  Until that is seen, treat it
   as opaque XML to preserve, never to synthesise.
10. **CDATA normalisation.**  Confirm that XAE never adds or removes a
    final newline or trailing whitespace in a section it saves.
11. **Attribute pragmas and comments** between members or before
    `METHOD` live inside the declaration CDATA.  Check that XAE keeps a
    leading `{attribute …}` line in a method's declaration as written.

## Sources

- Corpus: `~/cetos/athanor/controls`, `~/cetos/PLC-Template`,
  `~/cetos/Skid-VirtualCommissioning` (working trees, 2026-12-11), and
  their `.plcproj` files.
- athanor: `.gitattributes`; `codegen/internal/twincat/twincat.go`;
  `codegen/internal/plcobj/plcobj.go`; `interfaces/module/README.md`
  ("Format and style"); `controls/README.md`;
  `docs/twincat-on-parallels.md` §7–8;
  `.claude/skills/cetos-controls-style/SKILL.md`.
  `codegen/internal/xae/testdata` is captured driver output only, with
  no object files.
- PLC-Template: `.claude/skills/machinelibrary-style/SKILL.md`; history
  at `github.com/dubelandy/PLC-Template/commits/main` and commit
  `42fa493`.
- Skid-VirtualCommissioning: `.gitattributes`.
- Beckhoff InfoSys:
  [Dialog Options – Write Options](https://infosys.beckhoff.com/content/1033/tc3_userinterface/4692665483.html),
  [Command Properties (object)](https://infosys.beckhoff.com/content/1033/tc3_plc_intro/3245438475.html),
  [Project settings (source control)](https://infosys.beckhoff.com/content/1033/tc3_sourcecontrol/767894795.html).
