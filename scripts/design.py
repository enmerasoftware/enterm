#!/usr/bin/env python3
"""Holds the apps to the design language in Sources/EntermCore/DesignTokens.swift (the guide is docs/design.md).

The phone's screens take every gap, corner, control height, symbol and colour from there. The Mac app takes its
colours from there; its denser gaps are its own. A picture's or a page's own size (a height over 56) is free.

Usage: scripts/design.py --check    lists what strays, as file:line, and fails when there is any
"""
import glob, os, re, sys
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PHONE = [
    (r'\b(?:s|horizontalS|verticalS)pacing: \d', 'a gap: use Space'),
    (r'\bpadding\((?:\.\w+, )?\d+\)', 'a gap: use Space'),
    (r'\bcornerRadius(?:\(|: )\d', 'a corner: use Radius'),
    (r'\bminHeight: (?:\d|[1-4]\d|5[0-6])\b', 'a control height: use Height'),
    (r'\b(?:systemName|systemImage|symbol|icon): (?:[\w.]+ \? )?"', 'a symbol: use Icon'),
    (r'\.system\(size: \d', 'a fixed text size: use a text style'),
]
COLOUR = [(r'\b0x[0-9A-Fa-f]{6}\b|\bColor\(red:|\bUIColor\(red:', 'a colour: use Tone')]
# Where the shared values become fonts and colours, and room kept for what floats over a page.
FREE = {('Style.swift', '.system(size: 34'), ('NewShell.swift', 'padding(.bottom, 96)'), ('NewShell.swift', 'padding(.horizontal, 64)'),
        ('Style.swift', 'padding(.horizontal, 64)'), ('Style.swift', 'self.init(red:'), ('EntermWidgets.swift', 'Color(red: Double((tone')}
# The terminal's colour schemes and the pictures that leave the app keep palettes of their own.
MAC_FREE = {'TerminalThemes.swift'}

def stray(path, rules):
    name = os.path.basename(path)
    for number, line in enumerate(open(path, encoding='utf8'), 1):
        code = line.split('//')[0]
        if any(name == f and part in code for f, part in FREE): continue
        for pattern, why in rules:
            if re.search(pattern, code): yield f'{os.path.relpath(path, root)}:{number}: {why}: {code.strip()[:100]}'

found = []
for path in sorted(glob.glob(root + '/enterm-ios/Enterm/*.swift') + glob.glob(root + '/enterm-ios/EntermWidgets/*.swift')):
    found += stray(path, PHONE + COLOUR)
for path in sorted(glob.glob(root + '/Sources/EntermApp/*.swift')):
    if os.path.basename(path) not in MAC_FREE: found += stray(path, COLOUR)
print('\n'.join(found) if found else 'Design language: nothing strays.')
sys.exit(1 if found and '--check' in sys.argv else 0)
