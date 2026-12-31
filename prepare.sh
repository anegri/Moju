set -eu
flutter create --empty --org com.anegri --project-name moju --platforms android,ios,web native
cp android/MainActivity.kt native/android/app/src/main/kotlin/com/anegri/moju/MainActivity.kt
python3 - <<'PY'
from pathlib import Path
p = Path('native/pubspec.yaml')
s = p.read_text()
if '  shared_preferences:' in s:
    import re
    s=re.sub(r'^  (wakelock_plus|shared_preferences|qr_flutter|web_socket_channel|shelf|shelf_static|shelf_web_socket): .*\n','',s,flags=re.M)
if '  shared_preferences:' not in s:
    p.write_text(s.replace('dependencies:', 'dependencies:\n  wakelock_plus: 1.4.0\n  shared_preferences: 2.5.4\n  qr_flutter: 4.1.0\n  web_socket_channel: ^3.0.3\n  shelf: ^1.4.2\n  shelf_static: ^1.1.3\n  shelf_web_socket: ^3.0.0', 1))
PY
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
cp -R assets/android/. native/android/app/src/main/res/
python3 - <<'PY'
import re, json, shutil
from pathlib import Path
src = Path('lib/version.dart').read_text()
version = re.search(r"appVersion = '([0-9.]+)'", src)[1]
build = re.search(r'buildNumber = (\d+)', src)[1]
pub = Path('native/pubspec.yaml')
pub.write_text(re.sub(r'^version: .*$', f'version: {version}+{build}', pub.read_text(), flags=re.M))
icons = Path('native/ios/Runner/Assets.xcassets/AppIcon.appiconset')
for image in json.loads((icons/'Contents.json').read_text())['images']:
    px = int(float(image['size'].split('x')[0])*int(image['scale'][0]))
    shutil.copyfile(f'assets/ios/{px}.png', icons/image['filename'])
PY
cp assets/icons/xxxhdpi.png native/web/icons/Icon-192.png
cp assets/icons/hdpi.png native/web/favicon.png
cp assets/ios/512.png native/web/icons/Icon-512.png
cp native/web/icons/Icon-512.png native/web/icons/Icon-maskable-512.png
cp native/web/icons/Icon-192.png native/web/icons/Icon-maskable-192.png
python3 - <<'PY'
from pathlib import Path
for p in [Path('native/web/index.html'),Path('native/web/manifest.json')]:
    p.write_text(p.read_text().replace('A new Flutter project.', 'Moju • Deux voix, un seul mot !').replace('moju','Moju').replace('#0175C2','#0066C4'))
PY
mkdir -p native/bin
cp server.dart native/bin/
python3 - <<'PY'
from pathlib import Path
from shutil import which,copyfile
font = Path(which('flutter')).resolve().parent/'cache/artifacts/material_fonts'
for name in ['Roboto-Regular.ttf','Roboto_LICENSE.txt']:
    copyfile(font/name,Path('native/assets')/name)
p = Path('native/pubspec.yaml')
s=p.read_text()
if 'family: Roboto' not in s:
    p.write_text(s.replace('    - assets/OFL.txt','    - assets/OFL.txt\n    - assets/Roboto_LICENSE.txt').replace('    - family: Lilita','    - family: Roboto\n      fonts:\n        - asset: assets/Roboto-Regular.ttf\n    - family: Lilita'))
PY
mkdir -p native/assets/guest
cp guest/index.html guest/app.js guest/style.css native/assets/guest/
python3 - <<'PY'
from pathlib import Path
p=Path('native/pubspec.yaml')
s=p.read_text()
if '    - assets/guest/' not in s:
    p.write_text(s.replace('    - assets/pico.png','    - assets/pico.png\n    - assets/guest/\n    - assets/Lilita.ttf'))
PY
