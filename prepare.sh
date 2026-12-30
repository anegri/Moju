set -eu
flutter create --empty --org com.anegri --project-name moju --platforms android,ios native
python3 - <<'PY'
from pathlib import Path
p = Path('native/pubspec.yaml')
s = p.read_text()
if '  shared_preferences:' not in s:
    p.write_text(s.replace('dependencies:', 'dependencies:\n  shared_preferences: 2.5.4', 1))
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
