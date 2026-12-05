#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# The Mac keyboard map exists twice: dm/host/kbd_names.h (what the host reads) and dm/mac/KeyMap.swift (what the launcher's Keyboard section edits and shows).
# The two must carry the same actions, key names, codes and default, and the default must be a valid map.
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HEADER = (ROOT / 'dm/host/kbd_names.h').read_text(encoding='utf-8')
SWIFT = (ROOT / 'dm/mac/KeyMap.swift').read_text(encoding='utf-8')
STR = r'"((?:[^"\\]|\\.)*)"'


def c_string(s):   # a C string literal's text: \xE2\x88\x92 as the character it spells
    return re.sub(r'(?:\\x[0-9A-Fa-f]{2})+', lambda m: bytes(int(h, 16) for h in re.findall(r'\\x([0-9A-Fa-f]{2})', m.group(0))).decode('utf-8'), s)


def unescape(s):
    return s.replace('\\\\', '\\')


def between(text, start, end):
    i = text.index(start)
    return text[i:text.index(end, i)]


class KbdMapTests(unittest.TestCase):
    def header(self):
        acts = [unescape(m) for m in re.findall(STR, between(HEADER, 'k_act_names[KA_COUNT] = {', '};'))]
        names = [(unescape(n), int(c)) for n, c in re.findall(r'\{' + STR + r',\s*(\d+)\}', between(HEADER, 'k_key_names[] = {', '};'))]
        d = re.search(r'#define DM_KBD_DEFAULT "([^"]*)"', HEADER).group(1)
        return acts, names, d

    def test_groups_agree(self):
        acts = self.header()[0]
        hg = []
        for title, body in re.findall(r'\{' + STR + r',\s*\d+,\s*\{([^}]*)\}\}', between(HEADER, 'k_groups[KG_COUNT] = {', '};\n')):
            ids = []
            for x in body.split(','):
                x = x.strip()
                if x.startswith('KA_'):
                    x = x[3:]
                    ids.append(x)
                elif x:
                    ids.append(acts[int(x)])
            hg.append((title, ids))
        sg = [(t, re.findall(STR, a)) for t, a in re.findall(r'\(' + STR + r',\s*\[([^\]]*)\]\)', between(SWIFT, 'static let groups', 'static let shownActions'))]
        self.assertEqual(hg, sg)

    def swift(self):
        acts = re.findall(STR, between(SWIFT, 'static let actionNames = [', ']\n'))
        names = [(unescape(n), int(c)) for n, c in re.findall(r'\(' + STR + r',\s*(\d+)\)', between(SWIFT, 'static let keyNames: [(String, Int)] = [', '    ]\n'))]
        d = re.search(r'static let defaultTemplate = "([^"]*)"', SWIFT).group(1)
        return acts, names, d

    def test_the_host_and_the_launcher_agree(self):
        h, s = self.header(), self.swift()
        self.assertEqual(h[0], s[0], 'the actions differ')
        self.assertEqual(h[1], s[1], 'the key names or codes differ')
        self.assertEqual(h[2], s[2], 'the keyboard and mouse defaults differ')
        titles = re.findall(r'"([A-Z]+)": "', between(SWIFT, 'static let actionTitles', ']\n'))
        self.assertEqual(sorted(titles), sorted(h[0]), 'an action has no title in the launcher')

    def test_titles_and_roles_agree(self):
        acts = self.header()[0]
        c_titles = [c_string(m) for m in re.findall(STR, between(HEADER, 'k_act_titles[KA_COUNT] = {', '};'))]
        c_roles = [m for m in re.findall(STR, between(HEADER, 'k_act_roles[KA_COUNT] = {', '};'))]
        pairs = lambda block: dict((a, b.replace('\\u{2212}', '\u2212')) for a, b in re.findall(STR + r':\s*' + STR, block))
        s_titles = pairs(between(SWIFT, 'static let actionTitles', ']\n'))
        s_roles = pairs(between(SWIFT, 'static let actionRoles', ']\n'))
        self.assertEqual(len(c_titles), len(acts)); self.assertEqual(len(c_roles), len(acts))
        for act, title, role in zip(acts, c_titles, c_roles):
            self.assertEqual(title, s_titles.get(act), f'the title of {act} differs')
            self.assertEqual(role, s_roles.get(act, ''), f'the role of {act} differs')

    def test_defaults_are_a_valid_map(self):
        acts, names, text = self.header()
        codes = dict(names); codes['TOPLEFT'] = -1   # the key above Tab: a code that depends on the keyboard (ISO 10, else 50)
        self.assertEqual(len(set(n for n, _ in names)), len(names), 'a key name is listed twice')
        self.assertEqual(len(set(codes.values())), len(codes), 'two names share a key code')
        used = {}
        for entry in text.split(','):
            action, key = entry.split('=')
            self.assertIn(action, acts, entry)
            self.assertIn(key, codes, entry)
            self.assertNotIn(key, used, f'{key} is bound twice')
            used[key] = action


if __name__ == '__main__':
    unittest.main()
