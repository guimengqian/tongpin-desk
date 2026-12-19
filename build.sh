#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=12.0
app="$PWD/build/比格工位.app"
execdir="$app/Contents/MacOS"
resdir="$app/Contents/Resources"
rm -rf "$app"
mkdir -p "$execdir" "$resdir" build/objects build/BeagleDesk.iconset
cflags=(-std=c++17 -fobjc-arc -O2 -Wall -Wextra -Wno-unused-parameter -ISources)
base=(Sources/Characters.mm Sources/TaskEngine.mm Sources/Art.mm Sources/WorkArt.mm Sources/PlayArt.mm Sources/Commands.mm Sources/PressCopy.mm Sources/VisitCore.mm Sources/NearbyVisits.mm)
frameworks=(-framework Cocoa -framework CoreGraphics -framework ImageIO -framework Security -framework MultipeerConnectivity)
for src in "${base[@]}" Sources/PlayHUD.mm Sources/PressDesk.mm Sources/TaskPanel.mm Sources/VisitPanel.mm Sources/VisitStage.mm Sources/CoWorkDesk.mm Sources/DeskInput.mm Sources/main.mm Tests/check.mm Tests/tasks.mm Tests/visits.mm Tests/visit-panel.mm Tests/cowork.mm Tests/cowork-app.mm; do
    clang++ "${cflags[@]}" -c "$src" -o "build/objects/${src:t:r}.o"
done
baseobjs=()
for src in "${base[@]}"; do baseobjs+=("build/objects/${src:t:r}.o"); done
clang++ "${baseobjs[@]}" build/objects/check.o "${frameworks[@]}" -o build/check
for name in DeskArt Characters; do
    /usr/bin/rsync -a --delete "Resources/$name/" "$resdir/$name/"
done
build/check icons "$PWD/build/BeagleDesk.iconset"
iconutil -c icns build/BeagleDesk.iconset -o "$resdir/BeagleDesk.icns"
clang++ "${baseobjs[@]}" build/objects/{PlayHUD,PressDesk,TaskPanel,VisitPanel,VisitStage,CoWorkDesk,DeskInput,main}.o "${frameworks[@]}" -o "$execdir/BeagleDesk"
clang++ build/objects/{TaskEngine,tasks}.o "${frameworks[@]}" -o build/tasks
build/tasks
clang++ build/objects/{VisitCore,visits}.o "${frameworks[@]}" -o build/visits
build/visits
clang++ build/objects/{Characters,VisitCore,NearbyVisits,VisitPanel,VisitStage,visit-panel}.o "${frameworks[@]}" -o build/visit-panel
build/visit-panel "$PWD/build/visit-review"
clang++ build/objects/{CoWorkDesk,cowork}.o "${frameworks[@]}" -o build/cowork
build/cowork
clang++ "${baseobjs[@]}" build/objects/{PlayHUD,PressDesk,TaskPanel,VisitPanel,VisitStage,CoWorkDesk,DeskInput,cowork-app}.o "${frameworks[@]}" -o build/cowork-app
build/cowork-app
cp Info.plist "$app/Contents/Info.plist"
/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --strict "$app"
