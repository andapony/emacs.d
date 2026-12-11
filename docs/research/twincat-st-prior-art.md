# Prior art for TwinCAT ST as plain text

Research for [#58](https://github.com/andapony/emacs.d/issues/58), a
child of the map [#57](https://github.com/andapony/emacs.d/issues/57).
Researched 2026-12-11 from primary sources (repositories, their source
and tests, Beckhoff InfoSys, the PLCopen and IEC schemas) and the
corpus.  Repository names are given as `owner/repo` on GitHub unless
another host is named.

## Answer in brief

- **No existing tool does what #57 wants**: none gives one editable ST
  buffer for a `.TcPOU` *and* writes it back byte-identically.  None
  keeps member GUIDs tied to edited text except by regenerating them,
  and none updates `LineIds`.
- **Byte preservation has precedent, but only for rewriting code in
  place**: tools that rewrite just the text inside each `<Declaration>`
  and `<ST>` CDATA and copy every other byte unchanged (STFormat,
  twincat-tools' `tc_format`) are the model for the write-back.  Tools
  that rebuild the XML (blark, TcBlack, Plaincat) are not
  byte-identical.
- **No shared plain-text layout exists** for methods and properties.
  There are four incompatible layouts, compared below.  Beckhoff has
  none: in XAE, methods and properties are separate objects, and no
  Beckhoff format puts them inline in one ST file.
- **Emacs has no usable ST mode**: nothing is on MELPA or either ELPA.
  The best base for a mode is a tree-sitter grammar,
  `HeytalePazguato/tree-sitter-iec61131-3-st` (MIT), with its Beckhoff
  dialect.

## Corpus facts relevant here

Counts across `athanor/controls`, `PLC-Template` and
`Skid-VirtualCommissioning`:

- Every file starts with a UTF-8 BOM and `<TcPlcObject Version="1.1.0.1">`.
  158 files also carry `ProductVersion="3.1.4024.12"`; 87 do not.
- Skid-VirtualCommissioning's 40 object files are CRLF.  Every file in
  the other two repositories is LF.
- `.TcIO` is the **interface** (ITF) file: its root element is `<Itf>`,
  and its members have a `<Declaration>` but no `<Implementation>`.  It
  is not an I/O file.
- 90 files have `<Method>`, 8 have `<Property>`, 87 have `<Folder>`
  (methods name theirs in a `FolderPath="Public\Commands\"` attribute),
  95 have `{attribute ...}` pragmas, 6 have `<ObjectProperties>`, and 4
  (all in PLC-Template) have `<LineIds>`, with one block per member
  named `FB.Member`.  No file has `<Action>` or `<Transition>`.
- An empty body is written `<ST><![CDATA[]]></ST>`.  A body has no
  trailing newline before `]]>`, but a declaration does.
- A property's accessors are `<Get Name="Get" Id=...>` and
  `<Set Name="Set" Id=...>`.  Each accessor has its own
  `VAR END_VAR` declaration and its own GUID.

## Beckhoff and standard formats

- **Native object files**: Beckhoff publishes no schema.  XAE options
  that affect what gets written:
  - *Separate Line IDs* (default TRUE) moves them to `LineIDs.dbg`.
  - *Sort by name* (default TRUE).
  - In 4026, *Write Line IDs* (default FALSE) and *Write PLC
    Bookmarks* (default FALSE).

  PLC-Template's `LineIds` show that at least one project was saved
  with these options set differently.
- **PLCopenXML export**: exports a subset of a project.  Beckhoff's
  documentation says 100% compatibility is not ensured.  Declarations
  can optionally be exported as plain text.  PLCopen TC6 v2.01 has no
  methods or properties.  The IEC 61131-10 XSD has `Method` but no
  `Property`.  So PLCopen XML cannot round-trip our object files.
- **Automation Interface**: exposes `DeclarationText` and
  `ImplementationText` for each object, with no combined text, plus
  `PlcOpenExport`/`PlcOpenExport2` (from 4019).  These are useful for
  checks on the XAE VM, not as a format.
- **TwinCAT PLC++** (announced October 2024) promises plain-text
  storage.  Its format is undocumented and it has no release date.
  Watch it, but do not wait for it.
- **CODESYS File-Based Storage** is the closest prior art, though it
  is still not inline:
  - one `Name.class.lang` file per object (`Timer.fb.st`), with each
    child in a directory (`Timer.fb.st^/Start.meth.st`);
  - the declaration and then the implementation, with no marker
    between them;
  - the GUID in a `(* METADATA {json} *)` comment;
  - `.folder_meta.json` sidecar files for folders.

  CODESYS Git stores one JSON file per object.
- **IEC 61131-3 3rd edition** textual syntax for `METHOD ... END_METHOD`
  inside `FUNCTION_BLOCK`: not verified, because the standard is behind
  a paywall.  TwinCAT's own editor never shows `END_METHOD` or
  `END_PROPERTY`.
- TwinCAT accepts **nested `(* *)` comments**.  Static analysis rule
  SA0163 warns against them.

## Open-source tools

### Tools that rewrite CDATA in place (precedent for the write-back)

| Tool | Licence, language | Notes |
|---|---|---|
| `elconfa/STFormat` | MIT, C# | Regex-based.  Rewrites only the CDATA contents.  Preserves the EOL style, whether a newline comes before `]]>`, and the BOM.  Its tests include `Preserves_crlf_and_no_trailing_newline_before_cdata_close` and `Is_idempotent_on_documents`. |
| `DEMCON/twincat-tools` (`tc_format`) | BSD-4-Clause, Python | A line state machine, opened with `newline=""`.  Risk: it reads with `errors="ignore"`, which can drop bytes silently. |
| TcTidier | MIT, TypeScript | Not byte-preserving: trims blank lines and forces `\n` before `]]>`. |

`Serhioromano/vscode-st` (MIT) injects its ST grammar into the
`Declaration` and `ST` CDATA of the XML.  That is a model for editing
in place in an editor.

### Tools with a flat-ST view

| Tool | Licence | Layout of methods and properties | Write-back |
|---|---|---|---|
| `klauer/blark` (v0.8.3) | GPL-2.0, Python | The "plain" output joins all units.  Its `get_implicit_block_end` and `strip_implicit_lines` add and remove an implied `END_METHOD`/`END_PROPERTY`.  It has no `GET`/`SET` markers: Get and Set are printed as two separate `PROPERTY ... END_PROPERTY` blocks. | The plain output is output-only.  Its writer rebuilds the whole XML: lxml indentation, CRLF everywhere, always a BOM and a trailing newline, and every root attribute dropped except `Version` and `ProductVersion`.  It has no round-trip test. |
| `Zeugwerk/Plaincat` | Archived, no licence | One `.st` file per object.  `END_FUNCTION_BLOCK`, then the members at top level.  A property is a `PROPERTY` header followed by `GET ... END_GET` and `SET ... END_SET`. | Encoding regenerates every GUID and drops `LineIds` and `Folder`.  Its README calls it "a poor basis for a real workflow" and points to the closed-source PlcSense/zkplaincat. |
| TwinSight (Codeberg) | GPL-3.0 | Members nested inside the FB: `PROPERTY ... PROPERTY_GET ... END_GET PROPERTY_SET ... END_SET END_PROPERTY`. | One-way only. |
| st-lsp | MIT | A virtual document with a line map.  Generates `END_METHOD`/`END_PROPERTY`, with no GET/SET markers. | Read-only. |
| `Roald87/TcBlack` | MIT, C#; inactive since 2022 | Reformats declarations only. | Re-serialises the whole XML, so not byte-identical. |

### Candidate view layouts for #57

These are the layouts the prototype ticket can choose between:

1. **Implicit ends** (blark, st-lsp): members follow the body, each
   with a generated `END_METHOD` or `END_PROPERTY`.  blark's style
   splits a property's Get and Set into two `PROPERTY` blocks.
2. **Top-level members with `GET`/`SET` blocks** (Plaincat):
   `END_FUNCTION_BLOCK`, then `METHOD ... END_METHOD` and
   `PROPERTY X : T` with `GET ... END_GET` and `SET ... END_SET`.
3. **Members nested in the FB** (TwinSight): `PROPERTY_GET` and
   `PROPERTY_SET` sub-blocks, closed by `END_PROPERTY`.
4. **Markers in comments** (CODESYS): a `(* METADATA {json} *)` comment
   carries the GUID.  The prior art for keeping GUIDs, folder paths and
   `ObjectProperties` attached to text, or for hiding them.

None of these four layouts carries a property accessor's own `VAR`
block or its GUID.  #57's view has to decide where those go.

## Emacs modes and grammars

- **Nothing is on MELPA, GNU ELPA or NonGNU ELPA.**
- `wadoon/st-mode` (`iec61131-mode`; MIT; last changed 2018; 197
  lines):
  - derives from `fundamental-mode`;
  - has no keywords for `METHOD`, `PROPERTY`, `INTERFACE`, `EXTENDS`
    or `REFERENCE`, and misspells `ELSIF`;
  - has a greedy `#` regexp, and parentheses lose their syntax;
  - indents weakly, by regexp, and has no imenu.

  Not worth adopting.
- Project_Icarus `structuredtext.el` (2014–15): weak.
- **No Emacs `*-ts-mode` for ST exists.**
- **Best base**: `HeytalePazguato/tree-sitter-iec61131-3-st`:
  - MIT; v0.1.2 (October 2026); ABI 15; case-insensitive;
  - parses `METHOD`, `PROPERTY` with `GET`/`SET`, `INTERFACE` and
    typed literals;
  - ships queries for highlights, locals, tags, folds, indents and
    injections;
  - does not nest `(* *)` comments.

  Its **Beckhoff dialect** (MIT; 0.1.0, November 2026; not on npm;
  highlights queries only) adds attribute pragmas, `AND_THEN`/`OR_ELSE`,
  `REFERENCE TO` and `__NEW`.
- Other grammars, not evaluated in depth: `Zeugwerk/tree-sitter-iec61131-3-st`
  (MIT), and grammars by tmatijevich, kmpm, jamie8johnson, teunreyniers,
  kropochev and ArthurkaX.
- Neither main grammar nests `(* *)` comments, but TwinCAT accepts
  them.  The mode needs to handle them, for example in its syntax table
  with the `n` comment flag, or accept the gap.

## Caveats

- No tool was run against the corpus.  Statements about how a tool
  round-trips come from its source and tests.
- The exact layouts are as each tool's source and tests show them.  The
  prototype should check them against a real file before choosing one.
- PLC++'s storage format is unknown.  If it ships, it may become the
  layout to match.
