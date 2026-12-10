"""Uygulama simgesi (A · piksel kronometre), 1024 x 1024, saydamlıksız PNG.

Çizim tools/icon_art.py içinde; tasarım dosyasındaki "Uygulama simgesi" kartıyla aynı ızgara.
Kullanım: python3 tools/make_icon.py App/Assets.xcassets/AppIcon.appiconset/icon-1024.png
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from icon_art import save_png  # noqa: E402

out = sys.argv[1] if len(sys.argv) > 1 else 'icon-1024.png'
save_png(out)
print('simge yazıldı:', out)
