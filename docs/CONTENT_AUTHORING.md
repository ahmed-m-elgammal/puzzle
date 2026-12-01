# Content authoring
Edit tools/gen_content.py (levels, items) and tools/gen_data.py (projects, residents), then run them. Note: flex flags on level item rewards were added to the JSON directly; add them to the generator before regenerating, or they are lost.
Strings: edit tools/gen_i18n.py (en and ar), run it, keep key parity (tests/test_i18n.gd checks it).
Every level must pass the solver: run tests/run_tests.gd.
