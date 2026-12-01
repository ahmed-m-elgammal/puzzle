Tests: godot --headless --script tests/run_tests.gd
Screens: xvfb-run godot --rendering-driver opengl3 --resolution 960x540 --script tests/shoot.gd (PNGs to /tmp/shots)
Web: godot --headless --export-release Web build/web/index.html (single-thread), publish build/web to branch gh-pages.
Android: godot --headless --export-debug Android build/littlelines.apk (needs JDK 17, SDK 34, debug keystore).
