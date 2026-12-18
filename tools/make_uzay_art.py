"""UZAY temasının kokpit resimlerini ve yerleşim ölçülerini üretir.

Kaynak: Gemini ile çizilen kokpit görselleri (1449x2576, birebir hizalı). Depoda değil, taslak klasöründe durur:
  temiz.jpg            kol ileri, kapak açık, sekmeler ışıksız, camda Dünya
  3_kol_kapak.jpg      kol geri, kapak kapalı
  10_baslat_bitir / 11_duraklat / 12_devam: kol plakasındaki ve BİTİR plakasındaki yazılar
  13_tuslar_yukari_isikli / 14_tuslar_asagi: sekme düğmeleri
  9_diger_ekranlar.jpg büyük yeşil monitör (diğer ekranlar)
  cam_maskesi.png      pencere camı; duraklar/*.jpeg her durağın manzarası
Hedef: 393x852 noktalık tuval (3x: 1179x2556 piksel). Görsel 0,86 ölçekle küçültülür, yanlardan eşit kırpılır,
durum çubuğunun altından (y = 160 px) başlar; üstü ve altı yumuşakça karanlığa geçer (çizgisiz, dikişsiz).

Çıktılar:
  App/Assets.xcassets/UzayKokpit{Hazir,Calisiyor,Molada}, UzayEkran (sekmeler ışıksız)
  App/Assets.xcassets/UzaySekme0..4 (ışıklı sekme, kenarları yumuşak)
  App/Assets.xcassets/UzayDurak00..28 (pencere camındaki manzara), UzayCamMaske
  App/UzayLayout.swift (bölgeler, nokta cinsinden)

Kullanım: python3 tools/make_uzay_art.py
"""
import json
import os
import unicodedata

import cv2
import numpy as np
from PIL import Image

SRC = "/home/claude/mock/uzay/src/"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "App", "Assets.xcassets")
W, H = 1179, 2556
SCALE = 0.86
OX = -(1449 * SCALE - W) / 2
OY = 160

PLATES = [(78, 356), (356, 600), (600, 848), (848, 1091), (1091, 1372)]
PLATE_Y = (223, 556)
KOL_REGION = (200, 1650, 590, 2230)
KAPAK_REGION = (955, 1850, 1405, 2475)
KOL_TEXT_BOX = (440, 1850, 905, 1980)
BITIR_TEXT_BOX = (740, 2222, 984, 2348)
PLATE_TEXT = {"calisiyor": "11_duraklat.jpg", "molada": "12_devam.jpg", "hazir": "10_baslat_bitir.jpg"}

# ad (haritada) ve görsel dosyası
STOPS = ["DÜNYA", "ULUSLARARASI UZAY İSTASYONU", "AY", "JAMES WEBB TELESKOBU", "MARS", "PHOBOS", "ASTEROİT KUŞAĞI",
         "JÜPİTER", "IO", "EUROPA", "GANYMEDE", "SATÜRN", "ENCELADUS", "TİTAN", "URANÜS", "NEPTÜN", "TRİTON",
         "HALLEY KUYRUKLU YILDIZI", "PLÜTON", "ARROKOTH", "VOYAGER 1", "OORT BULUTU", "PROXİMA CENTAURİ", "SİRİUS",
         "ÜLKER YILDIZ KÜMESİ", "BETELGEUSE", "ORİON BULUTSUSU", "SAMANYOLU'NUN MERKEZİ", "ANDROMEDA GALAKSİSİ"]
BASE_VIEWS = {"DÜNYA": "temiz.jpg", "AY": "5_ay.jpg", "MARS": "6_mars.jpg", "JÜPİTER": "7_jupiter.jpg",
              "SATÜRN": "8_saturn.jpg"}


def load(name):
    im = Image.open(SRC + name).convert("RGB")
    if im.size != (1449, 2576):
        im = im.resize((1449, 2576), Image.LANCZOS)
    return np.asarray(im, np.float32)


def feather_paste(dst, src, box, f=24):
    x0, y0, x1, y1 = box
    m = np.zeros(dst.shape[:2], np.float32)
    m[y0:y1, x0:x1] = 1
    m = cv2.GaussianBlur(m, (0, 0), f / 2)
    dst[:] = dst * (1 - m[..., None]) + src * m[..., None]


def paste_changed(dst, src, ref, box, thr=35, grow=7, f=3):
    x0, y0, x1, y1 = box
    d = np.abs(src[y0:y1, x0:x1] - ref[y0:y1, x0:x1]).sum(2)
    m = cv2.dilate((d > thr).astype(np.uint8), np.ones((grow, grow), np.uint8)).astype(np.float32)
    m = cv2.GaussianBlur(m, (0, 0), f)[..., None]
    dst[y0:y1, x0:x1] = dst[y0:y1, x0:x1] * (1 - m) + src[y0:y1, x0:x1] * m


def tabs_down(dst):
    feather_paste(dst, load("14_tuslar_asagi.jpg"), (PLATES[0][0] - 6, PLATE_Y[0] - 22, PLATES[-1][1] + 2, PLATE_Y[1] + 22),
                  f=14)


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


# Uzatmanın karanlığı ve geçiş ölçüleri (piksel)
DARK = np.array([8, 10, 13], np.float32)
TOP_IN, BOT_IN = 110, 95          # görselin içinde yumuşayan şerit
TOP_SEAM, BOT_SEAM, END = 0.8, 0.55, 0.1


def to_device(img, extend=True):
    sw, sh = round(1449 * SCALE), round(2576 * SCALE)
    small = cv2.resize(img, (sw, sh), interpolation=cv2.INTER_AREA)
    chans = small.shape[2] if small.ndim == 3 else 1
    out = np.zeros((H, W, chans), np.float32) if small.ndim == 3 else np.zeros((H, W), np.float32)
    x0 = int(round(-OX))
    out[OY:OY + sh] = small[:, x0:x0 + W]
    if not extend:
        return out
    # Görsel ekrandan kısa: üstü (durum çubuğunun arkası) ve altı yumuşakça karanlığa geçer.
    # Kenar satırları çoğaltılıp güçlü bulanıklaştırılır (çizgi kalmaz); görselin içinde dikişe yaklaştıkça
    # odak yumuşar ve kararır, böylece birleşme yeri görünmez.
    a = np.ascontiguousarray(small[:, x0:x0 + W])
    rest = H - (OY + sh)
    big = cv2.copyMakeBorder(a, OY, rest, 0, 0, cv2.BORDER_REPLICATE)
    soft = cv2.GaussianBlur(big, (0, 0), sigmaX=35, sigmaY=22)
    y = np.arange(H, dtype=np.float32)
    top_in = slice(OY, OY + TOP_IN)
    bot_in = slice(OY + sh - BOT_IN, OY + sh)
    blur = np.zeros(H, np.float32)
    blur[:OY] = 1
    blur[top_in] = 1 - smooth((y[top_in] - OY) / TOP_IN)
    blur[bot_in] = smooth((y[bot_in] - (OY + sh - BOT_IN)) / BOT_IN)
    blur[OY + sh:] = 1
    light = np.ones(H, np.float32)
    light[:OY] = TOP_SEAM - (TOP_SEAM - END) * smooth((OY - y[:OY]) / OY)
    light[top_in] = TOP_SEAM + (1 - TOP_SEAM) * smooth((y[top_in] - OY) / TOP_IN)
    light[bot_in] = 1 - (1 - BOT_SEAM) * smooth((y[bot_in] - (OY + sh - BOT_IN)) / BOT_IN)
    light[OY + sh:] = BOT_SEAM - (BOT_SEAM - END) * smooth((y[OY + sh:] - (OY + sh)) / rest)
    mixed = big * (1 - blur[:, None, None]) + soft * blur[:, None, None]
    return mixed * light[:, None, None] + DARK * (1 - light[:, None, None])


def pt(box):
    """Görseldeki kutu (piksel) -> tuvaldeki kutu (nokta): x, y, genişlik, yükseklik"""
    x0, y0, x1, y1 = box
    a = (x0 * SCALE + OX) / 3, (y0 * SCALE + OY) / 3
    b = (x1 * SCALE + OX) / 3, (y1 * SCALE + OY) / 3
    return a[0], a[1], b[0] - a[0], b[1] - a[1]


def imageset(name, data, ext):
    d = os.path.join(ASSETS, f"{name}.imageset")
    os.makedirs(d, exist_ok=True)
    for f in os.listdir(d):
        os.remove(os.path.join(d, f))
    fn = f"{name}@3x.{ext}"
    with open(os.path.join(d, fn), "wb") as fh:
        fh.write(data)
    json.dump({"images": [{"idiom": "universal", "scale": "1x"}, {"idiom": "universal", "scale": "2x"},
                          {"idiom": "universal", "filename": fn, "scale": "3x"}],
               "info": {"author": "xcode", "version": 1}}, open(os.path.join(d, "Contents.json"), "w"), indent=2)
    return len(data)


def jpeg(arr, q=80):
    import io
    b = io.BytesIO()
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB").save(b, "JPEG", quality=q, optimize=True,
                                                                       progressive=False)
    return b.getvalue()


def png(rgba):
    import io
    b = io.BytesIO()
    Image.fromarray(np.clip(rgba, 0, 255).astype(np.uint8), "RGBA").save(b, "PNG")
    return b.getvalue()


def cockpit(state):
    clean = load("temiz.jpg")
    b = clean.copy()
    kol_kapak = load("3_kol_kapak.jpg")
    if state != "calisiyor":
        feather_paste(b, kol_kapak, KOL_REGION)
    if state != "molada":
        feather_paste(b, kol_kapak, KAPAK_REGION)
    paste_changed(b, load(PLATE_TEXT[state]), clean, KOL_TEXT_BOX)
    bx = BITIR_TEXT_BOX if state == "molada" else (BITIR_TEXT_BOX[0], BITIR_TEXT_BOX[1], 974, BITIR_TEXT_BOX[3])
    paste_changed(b, load("10_baslat_bitir.jpg"), clean, bx)
    tabs_down(b)
    return to_device(b)


def tab_light(i):
    """Işıklı sekme: renk 13 numaralı görselden, saydamlık yumuşak kenarlı dikdörtgen."""
    up = load("13_tuslar_yukari_isikli.jpg")
    x0, x1 = PLATES[i]
    box = (x0 - 6, PLATE_Y[0] - 22, x1 + 2, PLATE_Y[1] + 22)
    m = np.zeros(up.shape[:2], np.float32)
    m[box[1]:box[3], box[0]:box[2]] = 1
    m = cv2.GaussianBlur(m, (0, 0), 7)
    rgb = to_device(up, extend=False)
    a = to_device(m[..., None].repeat(3, 2), extend=False)[..., 0]
    ys, xs = np.where(a > 0.004)
    bx0, by0, bx1, by1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
    rgba = np.dstack([rgb[by0:by1, bx0:bx1], a[by0:by1, bx0:bx1] * 255])
    return rgba, (bx0 / 3, by0 / 3, (bx1 - bx0) / 3, (by1 - by0) / 3)


def glass():
    m = np.asarray(Image.open(SRC + "cam_maskesi.png").convert("L"), np.float32) / 255
    m = cv2.GaussianBlur(cv2.dilate(m, np.ones((3, 3), np.uint8)), (7, 7), 0)
    a = to_device(m[..., None].repeat(3, 2), extend=False)[..., 0]
    ys, xs = np.where(a > 0.004)
    return a, (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)


def norm(s):
    s = unicodedata.normalize("NFC", s).replace("İ", "i").replace("I", "ı").lower()
    return s.replace("’", "").replace("'", "")


def view_file(name):
    if name in BASE_VIEWS:
        return BASE_VIEWS[name]
    words = norm(name).split()
    for f in os.listdir(SRC + "duraklar"):
        base = norm(os.path.splitext(f)[0])
        if "(eski)" in base:
            continue
        if all(w in base.split() for w in words):
            return "duraklar/" + f
    raise SystemExit("durak görseli yok: " + name)


def swift_rect(r):
    return f"CGRect(x: {r[0]:.1f}, y: {r[1]:.1f}, width: {r[2]:.1f}, height: {r[3]:.1f})"


def main():
    total = 0
    for state, name in (("hazir", "UzayKokpitHazir"), ("calisiyor", "UzayKokpitCalisiyor"), ("molada", "UzayKokpitMolada")):
        total += imageset(name, jpeg(cockpit(state)), "jpg")
    e = load("9_diger_ekranlar.jpg")
    tabs_down(e)
    total += imageset("UzayEkran", jpeg(to_device(e)), "jpg")
    lights = []
    for i in range(5):
        rgba, r = tab_light(i)
        total += imageset(f"UzaySekme{i}", png(rgba), "png")
        lights.append(r)
    a, (gx0, gy0, gx1, gy1) = glass()
    mask = np.dstack([np.full(a.shape + (3,), 255, np.float32), a[..., None] * 255])[gy0:gy1, gx0:gx1]
    total += imageset("UzayCamMaske", png(mask), "png")
    for k, name in enumerate(STOPS):
        dev = to_device(load(view_file(name)), extend=False)
        total += imageset(f"UzayDurak{k:02d}", jpeg(dev[gy0:gy1, gx0:gx1], q=82), "jpg")
    glass_rect = (gx0 / 3, gy0 / 3, (gx1 - gx0) / 3, (gy1 - gy0) / 3)

    regions = {
        "tabs": [pt((x0, PLATE_Y[0], x1, PLATE_Y[1])) for x0, x1 in PLATES],
        "readLeft": pt((273, 635, 638, 703)),
        "readRight": pt((774, 635, 1078, 703)),
        "astronaut": pt((1075, 590, 1200, 745)),
        "crt": pt((400, 1062, 1024, 1488)),
        "leverPlate": pt((405, 1834, 915, 1972)),
        "lever": pt(KOL_REGION),
        "endPlate": pt((710, 2213, 980, 2373)),
        "endButton": pt(KAPAK_REGION),
        "monitor": pt((250, 800, 1200, 2060)),
        "monitorGlass": pt((200, 760, 1250, 2105)),
    }
    out = ["// Bu dosya tools/make_uzay_art.py ile üretilir; elle değiştirmeyin.", "", "import CoreGraphics", "",
           "/// UZAY kokpitinin bölgeleri: 393x852 noktalık tuvalde (iPhone 14 Pro boyu).", "enum UzayLayout {",
           "    static let canvas = CGSize(width: 393, height: 852)",
           f"    /// Pencere camı (UzayDurakNN ve UzayCamMaske bu kutuya çizilir)",
           f"    static let glass = {swift_rect(glass_rect)}",
           "    /// Sekme düğmelerinin dokunma alanları",
           "    static let tabs: [CGRect] = [" + ", ".join(swift_rect(r) for r in regions["tabs"]) + "]",
           "    /// Işıklı sekme resimlerinin (UzaySekmeN) kutuları",
           "    static let tabLights: [CGRect] = [" + ", ".join(swift_rect(r) for r in lights) + "]"]
    for key in ("readLeft", "readRight", "astronaut", "crt", "leverPlate", "lever", "endPlate", "endButton",
                "monitor", "monitorGlass"):
        out.append(f"    static let {key} = {swift_rect(regions[key])}")
    out.append("}")
    open(os.path.join(ROOT, "App", "UzayLayout.swift"), "w").write("\n".join(out) + "\n")
    print("toplam", total // 1024, "KB")


if __name__ == "__main__":
    main()
