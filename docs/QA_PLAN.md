# QA plan
Automated: godot --headless --script tests/run_tests.gd (460 checks: content, solver for all levels, puzzle rules, loop, i18n parity, generator, adaptive).
Playtest bot: godot --headless --path . res://tests/playtest.tscn plays every puzzle the way a player would (all 111 hand-made levels plus 300 generated ones), then plays the loop itself through Game (unlocks, rewards, save, restart). It prints one line per failure and writes /tmp/playtest_report.json. Runs in about 20 seconds.
Visual: tests/shoot.gd scripted playthrough to PNGs. Web: loaded in headless Chrome and a touch tap verified.
Manual still needed: real phone touch, Arabic/RTL visual pass, audio on device, long session, save corruption recovery on device, Android build install.
