#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# The Mac keyboard map exists twice: dm/host/kbd_names.h (what the host reads) and dm/mac/KeyMap.swift (what the launcher's Keyboard section edits and shows).
# The two must carry the same actions, key names, codes and defaults, and the defaults must be valid maps.
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HEADER = (ROOT / 'dm/host/kbd_names.h').read_text(encoding='utf-8')
SWIFT = (ROOT / 'dm/mac/KeyMap.swift').read_text(encoding='utf-8')
STR = r'"((?:[^"\\]|\\.)*)"'


def unescape(s):
    return s.replace('\\\\', '\\')


def between(text, start, end):
    i = text.index(start)
    return text[i:text.index(end, i)]


class KbdMapTests(unittest.TestCase):
    def header(self):
        acts = [unescape(m) for m in re.findall(STR, between(HEADER, 'k_act_names[KA_COUNT] = {', '};'))]
        names = [(unescape(n), int(c)) for n, c in re.findall(r'\{' + STR + r',\s*(\d+)\}', between(HEADER, 'k_key_names[] = {', '};'))]
        d1 = re.search(r'#define DM_KBD_DEFAULT "([^"]*)"', HEADER).group(1)
        d2 = re.search(r'#define DM_KBD_DEFAULT_MOUSE "([^"]*)"', HEADER).group(1)
        return acts, names, d1, d2

    def swift(self):
        acts = re.findall(STR, between(SWIFT, 'static let actionNames = [', ']\n'))
        names = [(unescape(n), int(c)) for n, c in re.findall(r'\(' + STR + r',\s*(\d+)\)', between(SWIFT, 'static let keyNames: [(String, Int)] = [', '    ]\n'))]
        d1 = re.search(r'static let defaultKeyboard = "([^"]*)"', SWIFT).group(1)
        d2 = re.search(r'static let defaultMouse = "([^"]*)"', SWIFT).group(1)
        return acts, names, d1, d2

    def test_the_host_and_the_launcher_agree(self):
        h, s = self.header(), self.swift()
        self.assertEqual(h[0], s[0], 'the actions differ')
        self.assertEqual(h[1], s[1], 'the key names or codes differ')
        self.assertEqual(h[2], s[2], 'the keyboard defaults differ')
        self.assertEqual(h[3], s[3], 'the keyboard and mouse defaults differ')
        titles = re.findall(r'"([A-Z]+)": "', between(SWIFT, 'static let actionTitles', ']\n'))
        self.assertEqual(sorted(titles), sorted(h[0]), 'an action has no title in the launcher')

    def test_defaults_are_valid_maps(self):
        acts, names, d1, d2 = self.header()
        codes = dict(names)
        self.assertEqual(len(set(n for n, _ in names)), len(names), 'a key name is listed twice')
        self.assertEqual(len(set(codes.values())), len(codes), 'two names share a key code')
        for text, mouse in ((d1, False), (d2, True)):
            used = {}
            for entry in text.split(','):
                action, key = entry.split('=')
                self.assertIn(action, acts, entry)
                self.assertIn(key, codes, entry)
                self.assertNotIn(key, used, f'{key} is bound twice in {text[:20]}...')
                used[key] = action
                if key.startswith('MOUSE'):
                    self.assertTrue(mouse, 'the keyboard layer holds a mouse button')


if __name__ == '__main__':
    unittest.main()
