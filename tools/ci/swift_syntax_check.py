#!/usr/bin/env python3
"""Syntax-checks every ios/*.swift with the tree-sitter Swift grammar (no Mac needed). Type errors still need the real build.
pip install tree-sitter tree-sitter-swift"""
import glob, sys
import tree_sitter_swift as tss
from tree_sitter import Language, Parser
parser = Parser(Language(tss.language())); bad = 0
def walk(n, src, out):
    if n.type == 'ERROR' or n.is_missing: out.append((src[:n.start_byte].count(b'\n') + 1, src[n.start_byte:n.start_byte + 60].decode('utf8', 'replace')))
    for c in n.children: walk(c, src, out)
for f in sorted(glob.glob((sys.argv[1] if len(sys.argv) > 1 else '.') + '/ios/*.swift')):
    src = open(f, 'rb').read(); out = []; walk(parser.parse(src).root_node, src, out); bad += len(out)
    print(f, 'ok' if not out else out[:5])
sys.exit(1 if bad else 0)
