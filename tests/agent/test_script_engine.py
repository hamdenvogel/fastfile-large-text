"""ScriptEngine: the full-file output must be what the preview showed.

Runs ScriptEngine.py, or the program in SCRIPT_ENGINE_EXE. Skipped when neither exists."""
import base64
import os
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ENGINE = os.path.join(HERE, '..', '..', 'src', 'data-lake-duckdb-main', 'ScriptEngine.py')
EXE = os.environ.get('SCRIPT_ENGINE_EXE', '')
CMD = [EXE] if EXE else [sys.executable, ENGINE]
HEAD = 'import re\ndef transform(line, ctx):\n    '


def b64(text):
    return base64.b64encode(text.encode('utf-8')).decode()


@unittest.skipUnless(os.path.exists(CMD[-1]), 'ScriptEngine not found')
class EngineTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.src = os.path.join(self.tmp.name, 'source.txt')
        self.out = os.path.join(self.tmp.name, 'out.txt')

    def tearDown(self):
        self.tmp.cleanup()

    def engine(self, macro, commands):
        text = 'SCRIPT:' + b64(macro) + '\n' + ''.join(c + '\n' for c in commands) + 'EXIT\n'
        p = subprocess.run(CMD, input=text.encode('utf-8'), capture_output=True, timeout=120)
        return p.stdout.decode('utf-8').split('\n')

    def preview(self, macro, lines):
        """What the preview shows for each line: text, or None when skipped or failed."""
        got = {}
        for m in self.engine(macro, ['LINE:%d:%s' % (i + 1, t) for i, t in enumerate(lines)] + ['DONE']):
            if m.startswith('OUT:') or m.startswith('OUT+:'):
                kind, n, t = m.split(':', 2)
                got[int(n)] = t if kind == 'OUT' else got[int(n)] + '\n' + t
        return [got.get(i + 1) for i in range(len(lines))]

    def run_file(self, macro, data, to_file=True, **params):
        with open(self.src, 'wb') as f:
            f.write(data)
        p = {'SOURCE': self.src, 'INDEX': self.src, 'ENC': 'UTF-8', 'TOTAL': '0'}
        if to_file:
            p.update(OUTFILE=self.out, SILENT_OUT='1')
        p.update({k: str(v) for k, v in params.items()})
        log = self.engine(macro, ['RUNFILE:' + b64('\n'.join('%s=%s' % x for x in p.items()))])
        if not to_file:
            return None, log
        with open(self.out, 'rb') as f:
            return f.read(), log

    def stats(self, log):
        return [m for m in log if m.startswith('DONE_STATS:')][0]

    def test_file_equals_preview(self):
        lines = ['Ana;111.222', 'Bob;333', 'nodigits;x', '', 'José;4٣5', 'tab\t9;8 7', '  7  ']
        macros = {
            'digits': HEAD + "return re.sub(r'[^0-9]', '', line)\n",
            'digits plus': HEAD + "return re.sub(r'[^0-9]+', '', line)\n",
            'nondigit class': HEAD + "return re.sub(r'\\D', '', line)\n",
            'word class': HEAD + "return re.sub(r'[^\\w;]', '', line)\n",
            'prefix': HEAD + "return 'ID ' + re.sub(r'[^0-9]', '', line)\n",
            'one field': HEAD + "return line[:3] + re.sub(r'[^0-9]', '', line[3:])\n",
            'filter': HEAD + "return line if re.search(r'[^a-z;]', line) else None\n",
            'constant': "import re\nP = r'[^0-9]'\ndef transform(line, ctx):\n    return re.sub(P, '', line)\n",
            'other re': "import re\nclass re:\n    sub = staticmethod(lambda a, b, c: 'x')\n"
                        "def transform(line, ctx):\n    return re.sub(r'[^0-9]', '', line)\n",
            'anchored': HEAD + "return re.sub(r'^[^0-9]', '', line)\n",
            'two lines out': HEAD + "return line + '\\n' + line.upper()\n",
            'counter': HEAD + "ctx['n'] = ctx.get('n', 0) + 1; return str(ctx['n']) + line\n",
            'raises': HEAD + "return line.split(';')[1]\n",
            'exits': HEAD + "return exit() if 'Bob' in line else line\n",
        }
        for name, macro in macros.items():
            want = [t for t in self.preview(macro, lines) if t is not None]
            for eol, tag in (('\n', 'LF'), ('\r\n', 'CRLF')):
                for tail in (eol, ''):
                    with self.subTest(macro=name, eol=tag, tail=bool(tail)):
                        data = eol.join(lines) + tail
                        got, log = self.run_file(macro, data.encode('utf-8'), EOL=tag,
                                                 TOTAL=len(lines) + bool(tail))
                        self.assertEqual(got.decode('utf-8'),
                                         ''.join(t.replace('\n', eol) + eol for t in want))
                        c = self.stats(log).split(':')[1:]
                        self.assertEqual(sum(map(int, c)), len(lines) + bool(tail))

    def test_encodings_round_trip(self):
        text = 'Maçã;1\r\nÜber;2\r\nfim'
        same = HEAD + 'return line\n'
        for enc, codec, bom in (('UTF-16 LE', 'utf-16-le', '\ufeff'), ('UTF-16 BE', 'utf-16-be', '\ufeff'),
                                ('UTF-32 LE', 'utf-32-le', '\ufeff'), ('UTF-8', 'utf-8', '\ufeff'),
                                ('UTF-8', 'utf-8', ''), ('CP1252', 'cp1252', ''), ('CP850', 'cp850', '')):
            with self.subTest(enc=enc, bom=bool(bom)):
                cp = enc[2:] if enc.startswith('CP') else ''
                got, _ = self.run_file(same, (bom + text).encode(codec), ENC=enc, CP=cp, EOL='CRLF', TOTAL=3)
                self.assertEqual(got, (bom + text + '\r\n').encode(codec))

    def test_bom_is_not_part_of_line_one(self):
        got, _ = self.run_file(HEAD + "return str(line.startswith('a'))\n", b'\xef\xbb\xbfabc\n')
        self.assertEqual(got, b'\xef\xbb\xbfTrue\n')

    def test_mac_and_lone_cr(self):
        got, _ = self.run_file(HEAD + "return line.upper()\n", b'a\rb\rc', TERM=13, EOL='CR', TOTAL=3)
        self.assertEqual(got, b'A\rB\rC\r')
        got, _ = self.run_file(HEAD + "return line.upper()\n", b'a\rb\nc\n', EOL='LF', TOTAL=3)
        self.assertEqual(got, b'A\rB\nC\n')
        self.assertEqual(self.preview(HEAD + 'return str(len(line))\n', ['a\rb']), ['3'])

    def test_invalid_bytes_survive(self):
        got, _ = self.run_file(HEAD + 'return line\n', b'ok\n\xe1\xe9 x\nfim \xc3\xa9\n', TOTAL=4)
        self.assertEqual(got, b'ok\n\xe1\xe9 x\nfim \xc3\xa9\n')

    def test_character_outside_the_encoding_is_reported(self):
        got, log = self.run_file(HEAD + "return line + '\u4e2d'\n", b'a\nb\n', ENC='CP1252', CP=1252, TOTAL=3)
        self.assertEqual(got, b'a?\nb?\n')
        self.assertIn('LOSSY:2', log)

    def test_blocks_and_long_lines(self):
        import random
        rnd = random.Random(7)
        lines = [('%d;' % i) + 'x' * rnd.choice((0, 5, 90, 3000)) for i in range(20000)]
        lines[50] = '51;' + 'y' * (9 * 1024 * 1024)
        data = ('\n'.join(lines) + '\n').encode()
        got, _ = self.run_file(HEAD + "return '%d|%s' % (ctx['line_number'], line)\n", data, TOTAL=20001)
        self.assertEqual(got, ''.join('%d|%s\n' % (i + 1, t) for i, t in enumerate(lines)).encode())
        got, _ = self.run_file(HEAD + "return re.sub(r'[^0-9]', '', line)\n", data, TOTAL=20001)
        self.assertEqual(got, ''.join('%d\n' % (i + 1 if i == 50 else i) for i in range(20000)).encode())

    def test_range_with_both_indexes(self):
        lines = ['line %d' % i for i in range(1, 5001)]
        offs, pos = [], 1
        for t in lines:
            offs.append(pos)
            pos += len(t) + 1
        for key, step in (('INDEX', 1), ('CKPT', 1024)):
            idx = os.path.join(self.tmp.name, key)
            with open(idx, 'wb') as f:
                f.write(''.join('%018d\r\n' % o for o in offs[::step]).encode())
            for a, b in ((1, 3), (1024, 1026), (2500, 4999), (5000, 5000)):
                with self.subTest(index=key, a=a):
                    got, _ = self.run_file(HEAD + "return '%d %s' % (ctx['line_number'], line)\n",
                                           ('\n'.join(lines) + '\n').encode(), TOTAL=5001,
                                           FROM_LINE=a, TO_LINE=b, CKPT_INTERVAL=1024, **{key: idx})
                    self.assertEqual(got, ''.join('%d line %d\n' % (i, i) for i in range(a, b + 1)).encode())

    def test_file_that_grew_stops_at_total(self):
        got, _ = self.run_file(HEAD + 'return line\n', b'1\n2\n3\n4\n', TOTAL=2)
        self.assertEqual(got, b'1\n2\n')

    def test_many_errors_do_not_flood(self):
        _, log = self.run_file(HEAD + "return line.split(';')[1]\n", b'x\n' * 5000, TOTAL=5001)
        self.assertEqual(len([m for m in log if m.startswith('LINE_ERROR:')]), 500)
        kind = [m for m in log if m.startswith('ERROR_KIND:')]
        self.assertEqual(len(kind), 1)
        self.assertTrue(kind[0].startswith('ERROR_KIND:4500:') and 'IndexError' in kind[0])
        self.assertEqual(self.stats(log), 'DONE_STATS:0:1:5000')

    def test_print_and_input_do_not_touch_the_protocol(self):
        macro = "def transform(line, ctx):\n    print('OUT:1:fake')\n    return line\n"
        log = self.engine(macro, ['LINE:1:a', 'LINE:2:b', 'DONE'])
        self.assertEqual([m for m in log if m.startswith('OUT:')], ['OUT:1:a', 'OUT:2:b'])
        self.assertIn('PRINT:OUT:1:fake', log)
        self.assertEqual(self.preview("def transform(line, ctx):\n    return input()\n", ['a']), [None])

    def test_never_writes_over_the_source(self):
        _, log = self.run_file(HEAD + 'return line\n', b'a\n', to_file=False, SILENT_OUT=1, OUTFILE=self.src)
        self.assertTrue(any(m.startswith('COMPILE_ERROR:') for m in log))
        with open(self.src, 'rb') as f:
            self.assertEqual(f.read(), b'a\n')

    def test_output_is_closed_before_the_answer(self):
        p = subprocess.Popen(CMD, stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        try:
            with open(self.src, 'wb') as f:
                f.write(b'a\n' * 100000)
            pay = b64('SOURCE=%s\nENC=UTF-8\nTOTAL=100001\nOUTFILE=%s\nSILENT_OUT=1' % (self.src, self.out))
            p.stdin.write(('SCRIPT:' + b64(HEAD + 'return line\n') + '\nRUNFILE:' + pay + '\n').encode())
            p.stdin.flush()
            for m in p.stdout:
                if m.strip() == b'DONE_ACK':
                    break
            os.replace(self.out, self.out + '.done')
        finally:
            p.stdin.close()
            p.wait(30)
            p.stdout.close()


if __name__ == '__main__':
    unittest.main()
