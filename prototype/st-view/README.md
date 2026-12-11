# PROTOTYPE -- the ST view's format (throwaway)

For the wayfinder ticket [The ST view's format](https://github.com/andapony/emacs.d/issues/61).
`render.py` renders object files as an ST view in four layouts (D, the agreed one: standard IEC shape with members before the body, a `{folder}` line per member and a `(*@ body *)` marker only where needed; A plain ST with implicit ends,
B the same under outline headings carrying folders, C explicit `(*@ ... *)` section markers carrying
GUIDs and folders), writes samples, and checks over the corpus whether each layout reads back to
every section's text.  Never merged.

    python3 -I render.py OUTDIR SAMPLE... -- CORPUSDIR...
