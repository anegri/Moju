set -eu
flutter create --empty --org com.anegri --project-name moju --platforms android,ios native
cp lib/*.dart native/lib/
mkdir -p native/test
cp test/*.dart native/test/
python3 - <<'PY'
from pathlib import Path
import plistlib
p = Path('native/ios/Runner/Info.plist')
data = plistlib.loads(p.read_bytes())
data['NSLocalNetworkUsageDescription'] = 'Moju relie les joueurs de votre table sur le même réseau Wi-Fi.'
p.write_bytes(plistlib.dumps(data))
p = Path('native/android/app/src/main/AndroidManifest.xml')
s = p.read_text()
if 'android.permission.INTERNET' not in s:
    s = s.replace('<application', '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)
p.write_text(s)
PY
mkdir -p native/assets
cp assets/Lilita.ttf assets/pico.png assets/OFL.txt native/assets/
for icon in assets/icons/*.png; do
  density=$(basename "$icon" .png)
  cp "$icon" "native/android/app/src/main/res/mipmap-$density/ic_launcher.png"
done
python3 - <<'PY'
from pathlib import Path
p = Path('native/pubspec.yaml')
s = p.read_text()
if 'assets/pico.png' not in s:
    p.write_text(s.replace('\nflutter:\n','''
flutter:
  assets:
    - assets/pico.png
    - assets/OFL.txt
  fonts:
    - family: Lilita
      fonts:
        - asset: assets/Lilita.ttf
'''))
p = Path('native/android/app/src/main/AndroidManifest.xml')
p.write_text(p.read_text().replace('android:label="moju"', 'android:label="Moju"'))
PY
