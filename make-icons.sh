#!/bin/sh
# Regenerate the committed PNG files after editing Pico's vector artwork.
set -eu
inkscape assets/pico.svg -o assets/pico.png
for pair in mdpi:48 hdpi:72 xhdpi:96 xxhdpi:144 xxxhdpi:192; do
  convert assets/pico.png -resize 924 -gravity center -background '#ffca28' -extent 1024x1024 -alpha remove -resize "${pair#*:}" "assets/icons/${pair%:*}.png"
done
convert assets/pico.png -resize 248 -gravity center -background none -extent 432x432 assets/android/drawable-xxxhdpi/pico_foreground.png
for size in 20 29 40 58 60 76 80 87 120 152 167 180 512 1024; do
  convert assets/pico.png -resize 910 -gravity center -background '#ffca28' -extent 1024x1024 -resize "$size" "PNG24:assets/ios/$size.png"
done
