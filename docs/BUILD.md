Tests: godot --headless --script tests/run_tests.gd (includes the achievement reachability audit, the score rules and the nudge planner: tests/test_achievements.gd, tests/test_score.gd, tests/test_nudge.gd)
Screens: xvfb-run godot --rendering-driver opengl3 --resolution 960x540 --script tests/shoot.gd (PNGs to /tmp/shots)
App Store preview video: xvfb-run -a -s "-screen 0 1920x886x24" godot --path . --rendering-driver opengl3 --resolution 1920x886 --fixed-fps 30 --write-movie /tmp/preview.avi --script tests/movie_preview.gd (real pointer input, 30 fps AVI, about 16 s; nothing is written into the repo)
Web: godot --headless --export-release Web build/web/index.html (single-thread), publish build/web to branch gh-pages.
  The published site also carries the privacy policy: `cp docs/privacy.html build/web/privacy.html` before the gh-pages commit,
  which serves it at https://ahmed-m-elgammal.github.io/puzzle/privacy.html. That URL is what App Store Connect points at.
Android: godot --headless --export-debug Android build/littlelines.apk (needs JDK 17, SDK 34, debug keystore).
