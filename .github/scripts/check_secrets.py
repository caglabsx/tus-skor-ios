"""Kasa kontrolü: bir GitHub kasasındaki (environment) gizli bilgilerin doğru girilip girilmediğine bakar.

Değerleri hiçbir zaman yazmaz; yalnızca "var / doğru / yanlış" der.
- ASC_KEY_P8, ASC_KEY_ID, ASC_ISSUER_ID: App Store Connect'e bu anahtarla bağlanılıp Chronie görülebiliyor mu?
- CODEMAGIC_TOKEN (yalnızca appstore kasası): Codemagic anahtarı kabul ediyor mu?
- CK_MANAGEMENT_TOKEN: yalnızca var mı yok mu (CloudKit aracı Linux'ta yok).
Ortam değişkeni KASA: appstore ya da appstore-test.
"""
import base64
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request

BUNDLE_ID = "com.caglartezcan.chronie"
CODEMAGIC_APP_ID = "6b2c2484e95f0262ca8c3d0c"

kasa = os.environ.get("KASA", "?")
lines, problems = [], []


def ok(name, text):
    lines.append(f"✅ {name}: {text}")


def bad(name, text):
    lines.append(f"❌ {name}: {text}")
    problems.append(name)


def note(name, text):
    lines.append(f"➖ {name}: {text}")


def http(req):
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return r.status, r.read()
    except urllib.error.HTTPError as e:
        return e.code, e.read()
    except (urllib.error.URLError, TimeoutError, OSError):
        return 0, b""


def pem_from(raw):
    body = re.sub(r"-----(BEGIN|END)[^-]*-----", "", raw)
    body = re.sub(r"[^A-Za-z0-9+/=]", "", body)
    base64.b64decode(body, validate=True)  # bozuksa hata verir
    wrapped = "\n".join(body[i:i + 64] for i in range(0, len(body), 64))
    return f"-----BEGIN PRIVATE KEY-----\n{wrapped}\n-----END PRIVATE KEY-----\n"


def check_asc():
    p8 = os.environ.get("ASC_KEY_P8", "").strip()
    key_id = os.environ.get("ASC_KEY_ID", "").strip()
    issuer = os.environ.get("ASC_ISSUER_ID", "").strip()
    missing = [n for n, v in (("ASC_KEY_P8", p8), ("ASC_KEY_ID", key_id), ("ASC_ISSUER_ID", issuer)) if not v]
    for n in missing:
        bad(n, "yok ya da boş")
    if missing:
        return
    if re.fullmatch(r"[A-Z0-9]{10}", key_id):
        ok("ASC_KEY_ID", "biçimi doğru (10 karakter)")
    else:
        bad("ASC_KEY_ID", "10 karakterlik harf/rakam olmalı (dosya adındaki AuthKey_ sonrası)")
    if re.fullmatch(r"[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}", issuer):
        ok("ASC_ISSUER_ID", "biçimi doğru")
    else:
        bad("ASC_ISSUER_ID", "biçimi yanlış (xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx olmalı)")
    try:
        import jwt
        from cryptography.hazmat.primitives.serialization import load_pem_private_key
        key = load_pem_private_key(pem_from(p8).encode(), password=None)
        ok("ASC_KEY_P8", "dosya içeriği okunabiliyor")
    except Exception as e:  # içerik yazılmaz
        bad("ASC_KEY_P8", f"dosya içeriği okunamadı ({type(e).__name__}); dosyanın tamamını kopyaladığından emin ol")
        return
    now = int(time.time())
    token = jwt.encode({"iss": issuer, "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"},
                       key, algorithm="ES256", headers={"kid": key_id, "typ": "JWT"})
    req = urllib.request.Request(
        f"https://api.appstoreconnect.apple.com/v1/apps?filter[bundleId]={BUNDLE_ID}&fields[apps]=name",
        headers={"Authorization": f"Bearer {token}"})
    status, raw = http(req)
    if status == 200:
        try:
            found = bool(json.loads(raw).get("data"))
        except ValueError:
            found = False
        if found:
            ok("App Store Connect", "anahtar çalışıyor, Chronie görünüyor")
        else:
            bad("App Store Connect", "anahtar çalışıyor ama Chronie görünmüyor")
    elif status == 401:
        bad("App Store Connect", "anahtar reddedildi (401): .p8, Key ID ve Issuer ID birbirine uymuyor")
    else:
        bad("App Store Connect", f"beklenmeyen yanıt (HTTP {status})")


def check_codemagic():
    token = os.environ.get("CODEMAGIC_TOKEN", "").strip()
    if kasa != "appstore":
        if token:
            note("CODEMAGIC_TOKEN", "görünüyor: eski (depo düzeyindeki) bilgi henüz silinmediyse normal, sildikten sonra görünmemeli")
        else:
            note("CODEMAGIC_TOKEN", "bu kasada yok (doğru)")
        return
    if not token:
        bad("CODEMAGIC_TOKEN", "yok ya da boş")
        return
    req = urllib.request.Request(f"https://codemagic.io/api/v3/apps/{CODEMAGIC_APP_ID}/builds?page_size=1",
                                 headers={"x-auth-token": token, "Accept": "application/json"})
    status, _ = http(req)
    if status == 200:
        ok("CODEMAGIC_TOKEN", "Codemagic anahtarı kabul etti")
    elif status in (401, 403):
        bad("CODEMAGIC_TOKEN", f"Codemagic anahtarı reddetti (HTTP {status})")
    else:
        note("CODEMAGIC_TOKEN", f"var, ama doğrulanamadı (HTTP {status})")


def check_cloudkit():
    token = os.environ.get("CK_MANAGEMENT_TOKEN", "").strip()
    if kasa != "appstore":
        if token:
            note("CK_MANAGEMENT_TOKEN", "görünüyor: eski (depo düzeyindeki) bilgi henüz silinmediyse normal, sildikten sonra görünmemeli")
        return
    if token:
        ok("CK_MANAGEMENT_TOKEN", "var")
    else:
        note("CK_MANAGEMENT_TOKEN", "yok (şimdilik gerekmiyor; CloudKit şeması değişirse eklenir)")


check_asc()
check_codemagic()
check_cloudkit()

title = f"Kasa: {kasa}"
print(title)
print("\n".join(lines))
summary = os.environ.get("GITHUB_STEP_SUMMARY")
if summary:
    with open(summary, "a") as f:
        f.write(f"### {title}\n\n" + "\n\n".join(lines) + "\n\n")
if problems:
    print(f"::error title=Kasa {kasa}::Sorunlu bilgiler: {', '.join(problems)}")
    sys.exit(1)
