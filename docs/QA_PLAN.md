# QA plan
Automated: godot --headless --script tests/run_tests.gd (460 checks: content, solver for all levels, puzzle rules, loop, i18n parity, generator, adaptive).
Visual: tests/shoot.gd scripted playthrough to PNGs. Web: loaded in headless Chrome and a touch tap verified.
Manual still needed: real phone touch, Arabic/RTL visual pass, audio on device, long session, save corruption recovery on device, Android build install.
