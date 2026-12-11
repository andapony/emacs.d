#!/usr/bin/env python3
"""PROTOTYPE -- throwaway.  Answers "what should the ST view look like?"
for the wayfinder ticket "The ST view's format" (andapony/emacs.d#61).

Renders TwinCAT object files as an ST view in three layouts, writes samples
you can open in Emacs, and checks each layout over a corpus: does parsing
the rendered view give back every section's text?

  python3 -I render.py OUTDIR SAMPLE... -- CORPUSDIR...

Not the real tool: it reads with ElementTree and never writes XML back.
"""
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

KINDS = ('POU', 'DUT', 'GVL', 'Itf')


# ---------------------------------------------------------------- the model
# An object is a list of sections, each (key, text).  Keys identify what
# the XML holds: ('decl',) and ('impl',) for the object, and
# ('m', name, 'decl'|'impl'), ('p', name, 'decl'), ('p', name, 'Get'|'Set',
# 'decl'|'impl') for members.  Folder paths and GUIDs ride alongside.

def load(path):
    root = ET.parse(path).getroot()
    obj = next(e for e in root if e.tag in KINDS)
    o = {'kind': obj.tag, 'name': obj.get('Name'), 'guid': obj.get('Id'),
         'decl': text(obj.find('Declaration')), 'impl': impl(obj),
         'members': []}
    for e in obj:
        if e.tag == 'Method':
            o['members'].append({'kind': 'METHOD', 'name': e.get('Name'), 'guid': e.get('Id'),
                                 'folder': e.get('FolderPath', ''),
                                 'decl': text(e.find('Declaration')), 'impl': impl(e)})
        elif e.tag == 'Property':
            acc = []
            for a in e:
                if a.tag in ('Get', 'Set'):
                    acc.append({'which': a.tag, 'guid': a.get('Id'),
                                'decl': text(a.find('Declaration')), 'impl': impl(a)})
            o['members'].append({'kind': 'PROPERTY', 'name': e.get('Name'), 'guid': e.get('Id'),
                                 'folder': e.get('FolderPath', ''),
                                 'decl': text(e.find('Declaration')), 'accessors': acc})
        elif e.tag in ('Action', 'Transition'):
            raise ValueError(f'{e.tag} not handled')
    return o


def text(e):
    return None if e is None else (e.text or '')


def impl(e):
    i = e.find('Implementation')
    if i is None:
        return None
    st = i.find('ST')
    if st is None:
        raise ValueError('non-ST implementation')
    return st.text or ''


def sections(o):
    out = [(('decl',), o['decl'])]
    if o['impl'] is not None:
        out.append((('impl',), o['impl']))
    for m in o['members']:
        out.append((('m', m['name'], 'decl'), m['decl']))
        if m['kind'] == 'METHOD':
            if m['impl'] is not None:
                out.append((('m', m['name'], 'impl'), m['impl']))
        else:
            for a in m['accessors']:
                out.append((('m', m['name'], a['which'], 'decl'), a['decl']))
                if a['impl'] is not None:
                    out.append((('m', m['name'], a['which'], 'impl'), a['impl']))
    return out


def norm(s):
    """What the view keeps of a section: trailing newlines don't survive.
    The writer keeps the original bytes when norm(new) == norm(old)."""
    return s.rstrip('\n')


def nl(s):
    return norm(s) + '\n' if norm(s) else ''


# ------------------------------------------------- layout A: plain ST, implicit
# The view is ST only.  A declaration runs to its last END_VAR (or, with no
# VAR block, to its header line); the body follows.  Members follow the body,
# each closed by a generated END_METHOD / END_PROPERTY, a property's accessors
# as GET ... END_GET / SET ... END_SET.  Folders and GUIDs are hidden: kept by
# member name.

HEADER = re.compile(r'^\s*(FUNCTION_BLOCK|FUNCTION|PROGRAM|METHOD|PROPERTY|INTERFACE|TYPE|VAR_GLOBAL)\b', re.I | re.M)


def render_a(o):
    out = [nl(o['decl'])]
    if o['impl'] is not None:
        out.append(nl(o['impl']))
    for m in o['members']:
        out.append('\n')
        out.append(member_a(m))
    return ''.join(out)


def member_a(m):
    if m['kind'] == 'METHOD':
        body = nl(m['impl']) if m['impl'] is not None else ''
        return nl(m['decl']) + body + 'END_METHOD\n'
    s = nl(m['decl'])
    for a in m['accessors']:
        s += a['which'].upper() + '\n' + nl(a['decl'])
        if a['impl'] is not None:
            s += nl(a['impl'])
        s += 'END_' + a['which'].upper() + '\n'
    return s + 'END_PROPERTY\n'


def split_decl(lines):
    """Index just past the declaration in LINES: after the last END_VAR
    (or END_TYPE / END_STRUCT for a DUT), else after the header line."""
    last = None
    for i, l in enumerate(lines):
        if re.match(r'^\s*END_(VAR|TYPE)\b', l, re.I):
            last = i
    if last is not None:
        return last + 1
    for i, l in enumerate(lines):
        if HEADER.match(l):
            return i + 1
    return len(lines)


def parse_a(view, o):
    """Read layout A back into sections, using O only for which sections
    exist (a real tool would know the kind from the XML)."""
    lines = view.split('\n')
    # Members start at a line that opens a METHOD or PROPERTY, possibly
    # after attribute pragmas, outside the object's own declaration.
    starts = []
    i = 0
    first_member = None
    for k, l in enumerate(lines):
        if re.match(r'^(METHOD|PROPERTY)\b', l):
            j = k
            while j > 0 and lines[j - 1].startswith('{'):
                j -= 1
            if first_member is None:
                first_member = j
            starts.append(j)
    head = lines[:first_member] if first_member is not None else lines
    out = []
    n = split_decl(head)
    out.append((('decl',), '\n'.join(head[:n])))
    if o['impl'] is not None:
        out.append((('impl',), '\n'.join(head[n:])))
    for s, e in zip(starts, starts[1:] + [len(lines)]):
        block = lines[s:e]
        # drop the generated end line and the blank separator
        while block and block[-1] == '':
            block.pop()
        end = block.pop()
        hdr = next(l for l in block if not l.startswith('{'))
        name = re.match(r'^(?:METHOD|PROPERTY)\s+(?:(?:PUBLIC|PRIVATE|PROTECTED|INTERNAL|FINAL|ABSTRACT)\s+)*(\w+)', hdr).group(1)
        if end == 'END_METHOD':
            n = split_decl(block)
            out.append((('m', name, 'decl'), '\n'.join(block[:n])))
            if any(k == ('m', name, 'impl') for k, _ in sections(o)):
                out.append((('m', name, 'impl'), '\n'.join(block[n:])))
        else:
            k = next(i for i, l in enumerate(block) if l in ('GET', 'SET'))
            out.append((('m', name, 'decl'), '\n'.join(block[:k])))
            while k < len(block):
                which = block[k].title()
                endk = block.index('END_' + block[k], k)
                acc = block[k + 1:endk]
                n = split_decl(acc)
                out.append((('m', name, which, 'decl'), '\n'.join(acc[:n])))
                if any(kk == ('m', name, which, 'impl') for kk, _ in sections(o)):
                    out.append((('m', name, which, 'impl'), '\n'.join(acc[n:])))
                k = endk + 1
    return out


# ----------------------------------------------- layout B: outline headings
# Layout A, but grouped under outline headings that carry the folders,
# for outline-minor-mode / imenu folding:  "//* FB_Name" for the object,
# "//** Protected\Logic" for a folder, "//*** Name" for each member.  A new
# member under a folder heading lands in that folder.

def render_b(o):
    out = ['//* ' + o['name'] + '\n', nl(o['decl'])]
    if o['impl'] is not None:
        out.append(nl(o['impl']))
    folder = None
    for m in sorted(o['members'], key=lambda m: (m['folder'].lower(), m['name'].lower())):
        if m['folder'] != folder:
            folder = m['folder']
            out.append('\n//** ' + (folder.rstrip('\\') or '(no folder)') + '\n')
        out.append('\n//*** ' + m['name'] + '\n')
        out.append(member_a(m))
    return ''.join(out)


def parse_b(view, o):
    kept = [l for l in view.split('\n') if not l.startswith('//*')]
    # strip the blank line each heading added before it
    txt = '\n'.join(kept)
    txt = re.sub(r'\n\n\n+(?=(\{|METHOD|PROPERTY))', '\n\n', txt)
    return parse_a(txt, o)


# ------------------------------------------- layout C: explicit section markers
# Every section opens with a marker comment, which also carries the GUID and
# folder: nothing is inferred, a rename keeps its GUID, and the split is exact.

def render_c(o):
    out = [f'(*@ {o["kind"]} {o["name"]} {o["guid"]} *)\n', nl(o['decl'])]
    if o['impl'] is not None:
        out.append('(*@ body *)\n' + nl(o['impl']))
    for m in o['members']:
        f = f' folder="{m["folder"]}"' if m['folder'] else ''
        out.append(f'\n(*@ {m["kind"]} {m["name"]} {m["guid"]}{f} *)\n' + nl(m['decl']))
        if m['kind'] == 'METHOD':
            if m['impl'] is not None:
                out.append('(*@ body *)\n' + nl(m['impl']))
        else:
            for a in m['accessors']:
                out.append(f'(*@ {a["which"].upper()} {a["guid"]} *)\n' + nl(a['decl']))
                if a['impl'] is not None:
                    out.append('(*@ body *)\n' + nl(a['impl']))
    return ''.join(out)


def parse_c(view, o):
    out = []
    member = None
    which = None
    key = None
    buf = []
    def flush():
        if key is not None:
            out.append((key, '\n'.join(buf)))
    for l in view.split('\n'):
        mk = re.match(r'^\(\*@ (\S+)(?: (\S+))?.*\*\)$', l)
        if mk:
            flush(); buf = []
            tag, arg = mk.group(1), mk.group(2)
            if tag in KINDS:
                key = ('decl',)
            elif tag == 'body':
                key = ('impl',) if member is None else (('m', member, 'impl') if which is None else ('m', member, which, 'impl'))
            elif tag in ('METHOD', 'PROPERTY'):
                member, which = arg, None
                key = ('m', member, 'decl')
            else:
                which = tag.title()
                key = ('m', member, which, 'decl')
        else:
            buf.append(l)
    flush()
    return out


# ------------------------------------- layout D: standard shape (agreed, Q1-Q5)
# Declaration, then the members (METHOD ... END_METHOD; PROPERTY ... GET ...
# END_GET ... END_PROPERTY), then the object's body, then a generated
# END_FUNCTION_BLOCK / END_PROGRAM / END_FUNCTION / END_INTERFACE -- the shape
# tree-sitter-iec61131-3-st parses.  A member's folder is one
# {folder '...'} line above it.  GUIDs are hidden; members match by name.
# Members in file order.  Where a declaration's end can't be told from the
# body by rule, and only there, the line (*@ body *) marks it.

MARK = '(*@ body *)'
END_OF = {'FUNCTION_BLOCK': 'END_FUNCTION_BLOCK', 'PROGRAM': 'END_PROGRAM',
          'FUNCTION': 'END_FUNCTION', 'INTERFACE': 'END_INTERFACE'}


def lines_of(s):
    s = norm(s or '')
    return s.split('\n') if s else []


def pair(decl, body):
    """Lines for a declaration and its body (None: no body)."""
    dl = lines_of(decl)
    if body is None:
        return dl
    bl = lines_of(body)
    if split_decl(dl + bl) == len(dl):
        return dl + bl
    return dl + [MARK] + bl


def unpair(block, has_body):
    if not has_body:
        return '\n'.join(block), None
    if MARK in block:
        k = block.index(MARK)
        return '\n'.join(block[:k]), '\n'.join(block[k + 1:])
    k = split_decl(block)
    return '\n'.join(block[:k]), '\n'.join(block[k:])


def kind_end(decl):
    m = re.search(r'^\s*(FUNCTION_BLOCK|PROGRAM|FUNCTION|INTERFACE)\b', decl or '', re.M)
    return END_OF[m.group(1)] if m else None


def member_d(m):
    out = []
    if m['folder']:
        out.append("{folder '%s'}" % m['folder'].rstrip('\\'))
    if m['kind'] == 'METHOD':
        out += pair(m['decl'], m['impl'])
        out.append('END_METHOD')
    else:
        out += lines_of(m['decl'])
        for a in m['accessors']:
            out.append(a['which'].upper())
            out += pair(a['decl'], a['impl'])
            out.append('END_' + a['which'].upper())
        out.append('END_PROPERTY')
    return out


def render_d(o):
    end = kind_end(o['decl'])
    if not o['members']:
        out = pair(o['decl'], o['impl'])
    else:
        out = lines_of(o['decl'])
        for m in o['members']:
            out += [''] + member_d(m)
        if o['impl'] is not None:
            out += [''] + lines_of(o['impl'])
    if end:
        out.append(end)
    return '\n'.join(out) + '\n'


def parse_d(view, o):
    lines = view.split('\n')
    while lines and lines[-1] == '':
        lines.pop()
    if lines and lines[-1] in END_OF.values():
        lines.pop()
    has = {k for k, _ in sections(o)}
    starts = []
    for k, l in enumerate(lines):
        if re.match(r'^(METHOD|PROPERTY)\b', l):
            j = k
            while j > 0 and lines[j - 1].startswith('{'):
                j -= 1
            starts.append(j)
    out = []
    if not starts:
        d, b = unpair(lines, ('impl',) in has)
        out.append((('decl',), d))
        if b is not None:
            out.append((('impl',), b))
        return out
    head = lines[:starts[0]]
    if head and head[-1] == '':
        head = head[:-1]
    out.append((('decl',), '\n'.join(head)))
    pos = 0
    for s in starts:
        if s < pos:
            continue
        hdr = next(l for l in lines[s:] if not l.startswith('{'))
        endtok = 'END_METHOD' if hdr.startswith('METHOD') else 'END_PROPERTY'
        e = lines.index(endtok, s)
        block = lines[s:e]
        pos = e + 1
        if block[0].startswith("{folder '"):
            block = block[1:]
        name = re.match(r'^(?:METHOD|PROPERTY)\s+(?:(?:PUBLIC|PRIVATE|PROTECTED|INTERNAL|FINAL|ABSTRACT)\s+)*(\w+)', hdr).group(1)
        if endtok == 'END_METHOD':
            d, b = unpair(block, ('m', name, 'impl') in has)
            out.append((('m', name, 'decl'), d))
            if b is not None:
                out.append((('m', name, 'impl'), b))
        else:
            k = next(i for i, l in enumerate(block) if l in ('GET', 'SET'))
            out.append((('m', name, 'decl'), '\n'.join(block[:k])))
            while k < len(block):
                which = block[k].title()
                endk = block.index('END_' + block[k], k)
                d, b = unpair(block[k + 1:endk], ('m', name, which, 'impl') in has)
                out.append((('m', name, which, 'decl'), d))
                if b is not None:
                    out.append((('m', name, which, 'impl'), b))
                k = endk + 1
    tail = lines[pos:]
    if tail and tail[0] == '':
        tail = tail[1:]
    if ('impl',) in has:
        out.append((('impl',), '\n'.join(tail)))
    return out


LAYOUTS = {'A-plain': (render_a, parse_a), 'B-outline': (render_b, parse_b), 'C-markers': (render_c, parse_c), 'D-standard': (render_d, parse_d)}


def check(path):
    o = load(path)
    want = {k: norm(v) for k, v in sections(o)}
    res = {}
    for name, (render, parse) in LAYOUTS.items():
        try:
            got = {k: norm(v) for k, v in parse(render(o), o)}
            bad = [k for k in want if got.get(k) != want[k]] + [k for k in got if k not in want]
        except Exception as e:  # noqa: BLE001 -- prototype
            bad = [('crash', repr(e))]
        res[name] = bad
    exact = sum(1 for _, v in sections(o) if v != norm(v) + ('\n' if v.endswith('\n') else '') or v.endswith('\n\n'))
    return res, exact


def main():
    args = sys.argv[1:]
    cut = args.index('--')
    outdir, samples, corpus = Path(args[0]), args[1:cut], args[cut + 1:]
    outdir.mkdir(parents=True, exist_ok=True)
    for s in samples:
        o = load(s)
        for name, (render, _) in LAYOUTS.items():
            d = outdir / name
            d.mkdir(exist_ok=True)
            (d / (Path(s).stem + '.st')).write_text(render(o))
    files = [p for c in corpus for p in Path(c).rglob('*')
             if p.suffix in ('.TcPOU', '.TcDUT', '.TcGVL', '.TcIO') and '/.claude/' not in str(p)]
    tally = {n: 0 for n in LAYOUTS}
    failures = {n: [] for n in LAYOUTS}
    for f in files:
        res, _ = check(f)
        for n, bad in res.items():
            if not bad:
                tally[n] += 1
            else:
                failures[n].append((f, bad[:3]))
    print(f'{len(files)} object files')
    for n in LAYOUTS:
        print(f'  {n:10} sections read back: {tally[n]}/{len(files)} files')
        for f, bad in failures[n][:6]:
            print(f'      {f}: {bad}')


if __name__ == '__main__':
    main()
