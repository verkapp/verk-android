# Verk pour Android

L'app Android de [Verk](../verk) : mêmes tâches, profils et synchronisation Git que l'app desktop.

L'icône reprend le monogramme « v. » de Verk desktop (`verk/build/icon/appicon.svg`) :
icône adaptative en vecteurs (`android/app/src/main/res/drawable/ic_launcher_*.xml`) et
PNG hérités exportés depuis le SVG, par exemple avec
`rsvg-convert -w 192 -h 192 appicon.svg -o mipmap-xxxhdpi/ic_launcher.png`.
