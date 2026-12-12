#!/usr/bin/env python3
"""Collects every error from the CI logs into ONE file (ERRORS.log) plus a fuller BUILD-REPORT.txt.

usage: report.py LOG_DIR OUT_DIR [--strip PREFIX] [--step name=outcome ...]
Reads LOG_DIR/*.log. Understands Xcode/Swift/Clang diagnostics ("file:line:col: error: ..."), linker errors,
xcodebuild failure summaries, CTest / test-runner failures and sanitizer reports. Never fails: it always writes the files.
"""
import argparse, datetime, glob, os, re, sys

DIAG = re.compile(r'^(?P<file>/?[^\s:][^:]*?):(?P<line>\d+):(?P<col>\d+): (?P<sev>fatal error|error): (?P<msg>.*)$')
NOTE = re.compile(r'^(?P<file>/?[^\s:][^:]*?):(\d+):(\d+): note: ')
PLAIN = [  # lines that are failures even without a file:line prefix
    (re.compile(r'^(xcodebuild|clang|ld|swiftc|error): .*(error|fatal|undefined|not found|failed|requires).*', re.I), None),
    (re.compile(r'^(clang|ld): error: .*'), None), (re.compile(r'^error: .*'), None),
    (re.compile(r'^Undefined symbols for architecture .*'), None), (re.compile(r'^ld: (symbol|library|framework|warning: .*not found).*'), None),
    (re.compile(r'^\*\* (BUILD|ARCHIVE|TEST) FAILED \*\*'), None), (re.compile(r'^The following build commands failed:'), 'block'),
    (re.compile(r'^FAIL: .*'), None), (re.compile(r'^.*(TESTS|SUITE) FAILED.*'), None), (re.compile(r'^The following tests FAILED:'), 'block'),
    (re.compile(r'^.*ERROR: (Address|Leak|Undefined)Sanitizer.*'), None), (re.compile(r'^.*runtime error: .*'), None),
    (re.compile(r'^CMake Error.*'), None), (re.compile(r'^.*No such file or directory.*(sdk|SDK|project|xcodeproj).*'), None),
    (re.compile(r'^.*(xcodegen|Spec validation error|Failed to load).*', re.I), None),
]
HINTS = [
    (r'overriding property must be as accessible|cannot override with a stored property|invalid redeclaration',
     'A property/method name clashes with a UIKit member (e.g. next, title, menu). Rename it.'),
    (r'is only available in iOS', 'API is newer than the iOS 15 deployment target: use an older API or an #available check.'),
    (r"cannot find '(nge_\w+)'|has no member '(\w+)'",
     'The C API changed: check game/capi.h is up to date and that ios/NGE1-Bridging-Header.h includes it.'),
    (r'Undefined symbols|symbol\(s\) not found', 'A C++ source is missing from the target: check "sources" in project.yml.'),
    (r'No such module', 'Missing framework/module: check the imports and the target settings in project.yml.'),
    (r'[Cc]ode ?sign|provisioning|development team', 'Signing: the unsigned build must use CODE_SIGNING_ALLOWED=NO; signed builds need the IOS_* secrets.'),
    (r'expression is too complex', 'Split the expression into smaller statements.'),
    (r'use of unresolved identifier|cannot find .* in scope', 'A name is misspelled or declared in a file that is not part of the target.'),
]
def hint(msg):
    for pat, h in HINTS:
        if re.search(pat, msg): return h
    return None

def clean(path, strip):
    for pre in strip:
        if pre and path.startswith(pre): path = path[len(pre):].lstrip('/'); break
    return path

def parse(logfile, strip):
    errs, plain = [], []
    try: lines = open(logfile, errors='replace').read().splitlines()
    except OSError: return errs, plain
    n = len(lines); i = 0
    while i < n:
        ln = lines[i]; m = DIAG.match(ln)
        if m:
            ctx = []; j = i + 1
            while j < n and len(ctx) < 8:
                nx = lines[j]
                if DIAG.match(nx): break
                if NOTE.match(nx) or nx.startswith((' ', '\t', '|')): ctx.append(nx.rstrip()); j += 1; continue
                break
            errs.append(dict(file=clean(m['file'], strip), line=m['line'], col=m['col'], msg=m['msg'], ctx=[clean(c, strip) for c in ctx], log=os.path.basename(logfile)))
            i = j; continue
        for pat, kind in PLAIN:
            if pat.match(ln):
                block = [ln]
                if kind == 'block':
                    j = i + 1
                    while j < n and lines[j].startswith((' ', '\t')) and len(block) < 25: block.append(lines[j]); j += 1
                    i = j - 1
                plain.append((os.path.basename(logfile), clean('\n'.join(block), strip))); break
        i += 1
    return errs, plain

def main():
    ap = argparse.ArgumentParser(); ap.add_argument('logdir'); ap.add_argument('outdir'); ap.add_argument('--strip', action='append', default=[]); ap.add_argument('--step', action='append', default=[])
    a = ap.parse_args(); os.makedirs(a.outdir, exist_ok=True)
    strip = [s if s.endswith('/') else s + '/' for s in a.strip if s]
    steps = [tuple(x.split('=', 1)) for x in a.step if '=' in x]
    all_errs, all_plain, seen, seenp = [], [], set(), set()
    logs = sorted(glob.glob(os.path.join(a.logdir, '*.log')))
    for lf in logs:
        e, p = parse(lf, strip)
        for x in e:
            k = (x['file'], x['line'], x['col'], x['msg'])
            if k not in seen: seen.add(k); all_errs.append(x)
        for x in p:
            if x[1] not in seenp: seenp.add(x[1]); all_plain.append(x)
    failed = [s for s in steps if s[1] not in ('success', 'skipped', '')]
    now = datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%d %H:%M:%S UTC'); sha = os.environ.get('GITHUB_SHA', '')[:10]
    ok = not all_errs and not all_plain and not failed
    out = [f'NGE1 BUILD ERRORS   {now}   commit {sha or "local"}', '=' * 72, '']
    if ok: out += ['No errors. The build succeeded.' , '']
    else:
        out += [f'RESULT: FAILED   compiler/linker errors: {len(all_errs)}   other failures: {len(all_plain)}   failed steps: {len(failed)}', '']
        for idx, e in enumerate(all_errs, 1):
            out.append(f'[{idx}] {e["file"]}:{e["line"]}:{e["col"]}  error: {e["msg"]}')
            out += ['      ' + c.strip('\n') for c in e['ctx']]
            h = hint(e['msg']); 
            if h: out.append('      -> ' + h)
            out.append('')
        if all_plain:
            out += ['-' * 72, 'OTHER FAILURES (no file/line)', '-' * 72]
            for lg, txt in all_plain: out += [f'[{lg}]', *['   ' + t for t in txt.split('\n')], '']
    out += ['-' * 72, 'STEPS', '-' * 72] + [f'  {n:<22} {o or "not run"}' for n, o in steps]
    open(os.path.join(a.outdir, 'ERRORS.log'), 'w').write('\n'.join(out) + '\n')
    # fuller report: errors + tail of every failed step's log, so nothing is hidden even if the parser misses a line
    rep = list(out)
    for n, o in steps:
        if o not in ('success', 'skipped', ''):
            for lf in logs:
                if os.path.basename(lf).split('-', 1)[-1].startswith(n.split('-')[0]) or n in os.path.basename(lf):
                    t = open(lf, errors='replace').read().splitlines()[-60:]
                    rep += ['', '=' * 72, f'LAST 60 LINES OF {os.path.basename(lf)} (step "{n}" = {o})', '=' * 72] + [clean(x, strip) for x in t]
    open(os.path.join(a.outdir, 'BUILD-REPORT.txt'), 'w').write('\n'.join(rep) + '\n')
    sm = os.environ.get('GITHUB_STEP_SUMMARY')
    if sm:
        with open(sm, 'a') as f:
            f.write('## NGE1 build: ' + ('✅ success' if ok else f'❌ {len(all_errs)} errors, {len(all_plain)} other failures') + '\n\n')
            for e in all_errs[:40]: f.write(f'- `{e["file"]}:{e["line"]}` {e["msg"]}\n')
            f.write('\n```\n' + '\n'.join(f'{n}: {o or "not run"}' for n, o in steps) + '\n```\n')
    print('\n'.join(out)); return 0
if __name__ == '__main__': sys.exit(main())
