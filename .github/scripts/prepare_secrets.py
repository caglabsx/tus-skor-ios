"""GitHub secret'larından imzalama için gereken dosya ve değişkenleri hazırlar.

- ASC_KEY_P8: .p8 dosyasının içeriği. Kopyalarken satır sonları bozulmuş olabilir; burada
  temizlenip doğru PEM biçiminde yeniden yazılır.
- match şifresi .p8 anahtarından türetilir; böylece ek bir secret gerekmez.
"""
import base64
import hashlib
import os
import re
import sys

raw = os.environ.get('ASC_KEY_P8', '')
body = re.sub(r'-+\s*(BEGIN|END)[^-]*-+', '', raw)
body = re.sub(r'[^A-Za-z0-9+/=]', '', body)
try:
    der = base64.b64decode(body, validate=True)
except Exception:
    der = b''
if len(der) < 100:
    print('::error title=ASC_KEY_P8::ASC_KEY_P8 secret okunamadı. .p8 dosyasının tüm içeriğini '
          '(BEGIN ve END satırları dahil) yeniden ekleyin.')
    sys.exit(1)
ids = {}
for name in ('ASC_KEY_ID', 'ASC_ISSUER_ID'):
    val = re.sub(r'\s+', '', os.environ.get(name, ''))
    if not val:
        print(f'::error title={name}::{name} secret boş ya da eksik.')
        sys.exit(1)
    ids[name] = val

tmp = os.environ.get('RUNNER_TEMP', '/tmp')
key_path = os.path.join(tmp, 'AuthKey.p8')
pem = '-----BEGIN PRIVATE KEY-----\n' + '\n'.join(body[i:i + 64] for i in range(0, len(body), 64)) + '\n-----END PRIVATE KEY-----\n'
with open(key_path, 'w') as f:
    f.write(pem)
os.chmod(key_path, 0o600)

match_password = hashlib.sha256(der + b'chronie-match-v1').hexdigest()
token = os.environ['GH_TOKEN']
basic = base64.b64encode(f'x-access-token:{token}'.encode()).decode()

for secret in (match_password, basic, ids['ASC_KEY_ID'], ids['ASC_ISSUER_ID']):
    print(f'::add-mask::{secret}')
with open(os.environ['GITHUB_ENV'], 'a') as f:
    f.write(f"ASC_KEY_ID={ids['ASC_KEY_ID']}\n")
    f.write(f"ASC_ISSUER_ID={ids['ASC_ISSUER_ID']}\n")
    f.write(f'ASC_KEY_PATH={key_path}\n')
    f.write(f'MATCH_PASSWORD={match_password}\n')
    f.write(f'MATCH_GIT_BASIC_AUTHORIZATION={basic}\n')
print('Anahtar hazır.')
