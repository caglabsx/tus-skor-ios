"""Chronie'yi yedek derleme yeri Codemagic'te derletir ve sonucunu bekler.

GitHub'ın Mac'leri dolu olduğunda kullanılır (TestFlight yeniden dene ve Codemagic iş akışları).
Ortam değişkenleri:
  CODEMAGIC_TOKEN     Codemagic API anahtarı (GitHub secret'ı)
  CODEMAGIC_APP_ID    Codemagic'teki uygulamanın kimliği
  BRANCH              derlenecek dal
  CODEMAGIC_WORKFLOW  codemagic.yaml içindeki iş akışı (varsayılan: testflight)

Derleme başarısız olursa hatalı adımın kaydının sonu buraya yazılır; kayıt metni Codemagic'ten gelir,
GitHub komutu olarak yorumlanmaması için ::stop-commands:: arasında basılır.
"""
import json
import os
import secrets
import sys
import time
import urllib.error
import urllib.request

API = "https://codemagic.io/api/v3"
LEGACY = "https://api.codemagic.io"  # eski API; yenisi yanıt vermezse durum buradan okunur
DONE = {"finished", "failed", "canceled", "timeout", "skipped"}
LIMIT_MIN = 110

token = os.environ.get("CODEMAGIC_TOKEN", "").strip()
app_id = os.environ.get("CODEMAGIC_APP_ID", "").strip()
branch = os.environ.get("BRANCH", "").strip()
workflow = os.environ.get("CODEMAGIC_WORKFLOW", "testflight").strip() or "testflight"


def esc(text):
    return str(text).replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")


def fail(msg):
    print(f"::error title=Codemagic::{esc(msg)}", flush=True)
    summary(f"Codemagic: {msg}")
    sys.exit(1)


def summary(line):
    path = os.environ.get("GITHUB_STEP_SUMMARY")
    if path:
        with open(path, "a") as f:
            f.write(line + "\n\n")


class ApiError(Exception):
    def __init__(self, code, detail):
        super().__init__(f"HTTP {code}: {detail}")
        self.code = code
        self.detail = detail


class NotJson(Exception):
    pass


def call(method, path, body=None, tries=4, base=API, raw_text=False):
    data = json.dumps(body).encode() if body is not None else None
    last = None
    for n in range(tries):
        req = urllib.request.Request(path if path.startswith("https://") else base + path, data=data, method=method, headers={
            "x-auth-token": token,
            "Accept": "application/json",
            "Content-Type": "application/json",
            "User-Agent": "chronie-ci",
        })
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                raw = r.read()
                if raw_text:
                    return raw.decode("utf-8", "replace")
                if not raw.strip():
                    return {}
                try:
                    return json.loads(raw)
                except ValueError:
                    last = NotJson(f"HTTP {r.status}, {r.headers.get('Content-Type')}: {raw[:120]!r}")
        except urllib.error.HTTPError as e:
            detail = e.read()[:600].decode("utf-8", "replace")
            if e.code in (401, 403):
                fail(f"Codemagic anahtarı kabul etmedi (HTTP {e.code}). GitHub'daki CODEMAGIC_TOKEN secret'ını kontrol edin.")
            last = ApiError(e.code, detail)
            if e.code < 500 and e.code != 429:
                raise last
        except (urllib.error.URLError, TimeoutError, ConnectionError) as e:
            last = e
        time.sleep(15 * (n + 1))
    if isinstance(last, NotJson):
        raise last
    raise RuntimeError(f"Codemagic'e ulaşılamadı ({method} {path}): {last}")


api_mode = "v3"


def get_build(build_id):
    """Derlemenin durumunu okur: önce yeni API, olmazsa eski API."""
    global api_mode
    if api_mode == "v3":
        try:
            return call("GET", f"/builds/{build_id}", tries=2).get("data") or {}
        except (NotJson, ApiError, RuntimeError) as e:
            print(f"Yeni API durumu vermedi ({e}); eski API deneniyor.", flush=True)
            api_mode = "legacy"
    b = call("GET", f"/builds/{build_id}", base=LEGACY).get("build") or {}
    return {"status": b.get("status"), "failure_message": b.get("message"), "legacy": b}


def print_log(text):
    marker = secrets.token_hex(16)
    print(f"::stop-commands::{marker}")
    print(text)
    print(f"::{marker}::", flush=True)


def legacy_failure(build):
    errors = []
    for a in (build.get("legacy") or {}).get("buildActions") or []:
        if a.get("status") != "failed":
            continue
        print(f"::group::Hatalı adım: {esc(a.get('name', '?'))}")
        try:
            text = call("GET", a["logUrl"], base=LEGACY, raw_text=True) if a.get("logUrl") else "(kayıt adresi yok)"
        except Exception as e:
            text = f"(kayıt okunamadı: {e})"
        lines = text.splitlines()
        print_log("\n".join(lines[-200:]))
        print("::endgroup::")
        errors += [l.strip() for l in lines if "error:" in l or "❌" in l or "[!]" in l]
    return errors


def report_build_number(build_id):
    """Başarılı derlemede fastlane'in yazdığı sürüm numarası satırını bulur."""
    try:
        actions = call("GET", f"/builds/{build_id}/actions?page_size=100").get("data") or []
        for a in reversed(actions):
            log = call("GET", f"/builds/{build_id}/actions/{a['id']}/log?max_bytes=65536").get("data") or {}
            for line in (log.get("text") or "").splitlines():
                if "CURRENT_PROJECT_VERSION=" in line and "Sürüm numarası" in line:
                    number = line.split("CURRENT_PROJECT_VERSION=", 1)[1].strip().split()[0]
                    if number.isdigit():
                        return number
    except Exception as e:
        print(f"Sürüm numarası kayıttan okunamadı: {e}")
    return None


def report_failure(build_id, build):
    if build.get("failure_message"):
        print(f"Codemagic: {build['failure_message']}")
    if build.get("legacy") is not None:
        errors = legacy_failure(build)
        for line in errors[-30:]:
            print(f"::error title=Codemagic derleme hatası::{esc(line[:400])}")
        return
    try:
        actions = call("GET", f"/builds/{build_id}/actions?page_size=100").get("data") or []
    except Exception as e:  # kayıt okunamasa da sonuç bildirilir
        print(f"Adımlar okunamadı: {e}")
        return
    errors = []
    for a in actions:
        if a.get("status") != "failed":
            continue
        print(f"::group::Hatalı adım: {esc(a.get('name', '?'))}")
        text = ""
        try:
            log = call("GET", f"/builds/{build_id}/actions/{a['id']}/log?max_bytes=65536").get("data") or {}
            size = log.get("size") or 0
            if log.get("state") == "available" and log.get("truncated") and size > 65536:
                tail = call("GET", f"/builds/{build_id}/actions/{a['id']}/log?max_bytes=65536&offset={size - 65536}").get("data") or {}
                if tail.get("state") == "available" and tail.get("text"):
                    log = tail
            text = log.get("text") or f"(kayıt: {log.get('state')})"
        except Exception as e:
            text = f"(kayıt okunamadı: {e})"
        lines = text.splitlines()
        print_log("\n".join(lines[-200:]))
        print("::endgroup::")
        errors += [l.strip() for l in lines if "error:" in l or "❌" in l or "[!]" in l]
    for line in errors[-30:]:
        print(f"::error title=Codemagic derleme hatası::{esc(line[:400])}")


def main():
    if not token:
        fail("CODEMAGIC_TOKEN secret'ı yok ya da boş.")
    if not app_id or not branch:
        fail("CODEMAGIC_APP_ID ya da BRANCH eksik.")
    if branch != "main" and not branch.startswith("guncelleme-"):
        fail(f"Codemagic yalnızca main ve guncelleme-… dallarını derler (istenen: {branch}).")

    build_id = os.environ.get("CODEMAGIC_BUILD_ID", "").strip()
    if build_id:
        print(f"Var olan Codemagic derlemesi izleniyor: {build_id}", flush=True)
    else:
        try:
            res = call("POST", f"/apps/{app_id}/builds", {"workflow_id": workflow, "branch": branch})
        except ApiError as e:
            fail(f"Derleme başlatılamadı ({e.code}): {e.detail}")
        build_id = (res.get("data") or {}).get("id")
        if not build_id:
            fail(f"Codemagic derleme kimliği vermedi: {json.dumps(res)[:300]}")
        print(f"Codemagic derlemesi başlatıldı ({branch}): https://codemagic.io/app/{app_id}/build/{build_id}", flush=True)
        time.sleep(20)  # 202: istek alındı; derleme kaydı birkaç saniye sonra oluşur
    url = f"https://codemagic.io/app/{app_id}/build/{build_id}"
    summary(f"Codemagic derlemesi: {url}")

    status, started, misses = None, time.time(), 0
    while True:
        try:
            build = get_build(build_id)
            misses = 0
        except Exception as e:  # kısa kesintiler derlemeyi durdurmaz; 10 dakika üst üste okunamazsa bırakılır
            misses += 1
            print(f"Durum okunamadı ({misses}): {e}", flush=True)
            if misses >= 20:
                fail(f"Codemagic derlemesinin durumu okunamıyor: {e}. {url}")
            time.sleep(30)
            continue
        if build.get("status") != status:
            status = build.get("status")
            print(f"{time.strftime('%H:%M:%S')}  {status}", flush=True)
        if status in DONE:
            break
        if time.time() - started > LIMIT_MIN * 60:
            fail(f"Codemagic derlemesi {LIMIT_MIN} dakikada bitmedi: {url}")
        time.sleep(30)

    minutes = round((time.time() - started) / 60)
    if status == "finished":
        number = report_build_number(build_id)
        print(f"Codemagic derlemesi başarılı (~{minutes} dk). TestFlight'a yüklendi.")
        print(f"Sürüm numarası: CURRENT_PROJECT_VERSION={number or '?'}")
        summary(f"Sonuç: başarılı (~{minutes} dk), sürüm numarası {number or '?'}")
        return
    report_failure(build_id, build)
    fail(f"Codemagic derlemesi bitmedi: {status} (~{minutes} dk). {url}")


if __name__ == "__main__":
    main()
