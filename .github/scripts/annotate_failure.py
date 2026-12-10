"""Derleme başarısız olursa günlüğün özetini GitHub'da hata notu (annotation) olarak gösterir."""
import glob
import os
import re

ANSI = re.compile(r'\x1b\[[0-9;]*[A-Za-z]')


def clean(text):
    return ANSI.sub('', text)


def emit(title, lines):
    msg = '\n'.join(lines)[-3500:]
    msg = msg.replace('%', '%25').replace('\r', '%0D').replace('\n', '%0A')
    print(f'::error title={title}::{msg}')


log = 'fastlane.log'
if os.path.exists(log):
    lines = [l.rstrip() for l in clean(open(log, errors='replace').read()).splitlines() if l.strip()]
    key = [l for l in lines if re.search(r'error|\[!\]|❌|failed|Error', l)]
    emit('fastlane hata satırları', key[-30:] or ['(yok)'])
    emit('fastlane son satırlar', lines[-45:])

for path in glob.glob(os.path.expanduser('~/Library/Logs/gym/*.log')):
    lines = [l.rstrip() for l in clean(open(path, errors='replace').read()).splitlines()]
    errs = [l for l in lines if ': error:' in l or 'error:' in l.lower()]
    emit('xcodebuild hataları', errs[-25:] or lines[-30:])
