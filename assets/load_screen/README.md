# Load screen picture

The game shows `load_screen.png` from this folder for 7 seconds at launch
(or until Space, any key or any controller button is pressed).

* Size: **1920 x 1080** pixels (16:9). It is drawn at the screen's own
  resolution, so a 1080p picture stays sharp on the Pi's 1080p screen.
  Other sizes are scaled to fit, keeping their shape (black bars if the
  picture isn't 16:9).
* Format: PNG, named exactly `load_screen.png` (a JPEG named
  `load_screen.jpg` also works if there is no PNG).
* Replace the placeholder file here with yours. The game reads it
  directly, so nothing needs importing.
* The game draws "PRESS SPACE OR ANY BUTTON" along the bottom 60 pixels,
  so keep anything important out of that strip.
