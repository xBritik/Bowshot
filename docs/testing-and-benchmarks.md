# Tests and benchmarks: where they are and how to run them

A map for a developer who forks Bowshot. Each section says what a suite covers, where it lives, and how to run it. The details are in [development.md](development.md) and [CONTRIBUTING.md](../CONTRIBUTING.md).

## Tests

| Suite | Where | What it covers | Run it |
|---|---|---|---|
| Builder and release tests | [`tests/`](../tests/) | The builder app's build report, build watcher, memory check, install, update check and the publication check (what a release may contain) | `python -m unittest discover -s tests` (the CI release job runs it too) |
| Content check | [`tools/check_content.py`](../tools/check_content.py) | That what is published holds no game file (NSP, NCA, NSO, RomFS, saves, keys, shader and pipeline archives): not a legal clearance | `python tools/check_content.py --staged` |
| Engine and tool tests | [`dm/tools/tests/`](../dm/tools/tests/) | The NSO rewriter, the extraction tools, the docs checks (links, anchors, the symptom index), the performance-test tools | `"$HOME/Library/Application Support/Bowshot/venv/bin/python3" tools/run_tests.py` (it turns a missing file of a game Bowshot does not ship into a skip; see its docstring) |
| Host tests | [`dm/host/tests/`](../dm/host/tests/) | The Horizon host: services, files, input, touch, mods, dirty pages | `make -C dm/host/tests GAME=<id> run` ([development.md](development.md)) |
| Graphics tests | [`dm/gfx/tests/`](../dm/gfx/tests/), [`dm/gfx/tex/tests/`](../dm/gfx/tex/tests/) | NVN, Vulkan and OpenGL on Metal, textures, readback. They need Metal 4 on an Apple-silicon Mac | `make -C dm/gfx/tests GAME=<id> run` |
| Sanitizers and coverage | [`dm/sanitizers/`](../dm/sanitizers/) | ASan, TSan and coverage builds of the host tests | `make -C dm/host/tests GAME=<id> -j8 asan tsan-threads` |

`python tools/check_content.py --staged` and `python -m unittest discover -s tests` are what to run before pushing: there is no CI on pull requests ([CONTRIBUTING.md](../CONTRIBUTING.md#workflow)).

`dm/` follows nxnative: its tests, and most of what is under it, come from upstream and are changed as little as possible, so an engine update merges without a conflict. What Bowshot adds of its own is kept in folders of its own (`dm/tools/perf/`, `dm/mac/`, `launcher/`, `tests/`, `tools/`).

## Benchmarks

| Tool | Where | What it measures |
|---|---|---|
| **Performance test** in the Mac app | `dm/mac/PerfTest.swift`, a game's `perf.tsv` | A fixed route played by itself from a copy of a reference save, with the settings shown: frame rate, frame time, GPU time and memory per segment, as a report ([the performance test in the Mac app](development.md#the-performance-test-in-the-mac-app)) |
| **Comparing builds** | [`dm/tools/perf/perf_versions.py`](../dm/tools/perf/perf_versions.py), [`perf_compare.py`](../dm/tools/perf/perf_compare.py), `perf_common.env` | The same route on older builds with the same settings, and their reports side by side |
| **Picture quality** | [`dm/tools/perf/perf_quality.py`](../dm/tools/perf/perf_quality.py) | How close the pictures of two reports are, frame by frame (SSIM, PSNR, fine detail) |
| **Settings battery** | [`dm/tools/perf/battery/`](../dm/tools/perf/battery/README.md) | Many launcher configurations on one build, with memory pressure, swap and power sampled each second, and a table of medians: how the best settings of Ocarina of Time were found |
| **Benchmark of a host build** | [`scripts/bench.py`](../scripts/bench.py), a game's `bench.tsv` | A scripted route with frame-time percentiles, to compare two hosts or two sets of switches ([a benchmark on the Mac](development.md#a-benchmark-on-the-mac)) |
| **GPU measurement** | `DM_NVN_GPUPROF` and related switches | GPU time by pass ([GPU measurement](development.md#gpu-measurement)) |
| **Build history** | [`docs/builds/`](builds/README.md) | How long each build step took and whether it was reused |

The regression harness `scripts/regress.py`, described in [development.md](development.md#the-regression-harness), compares the merge base with a checkout over several games; it is not in this repository's `scripts/` folder.

## Results

The reports, with their data, are in [perf-reports/](perf-reports/README.md).

## Measuring well

- Plug the Mac in and keep the screen awake (`caffeinate -i`): a run on battery or after a sleep is not comparable, and the report records the power state.
- Quit every game first, and let macOS finish scanning a freshly installed app.
- Measure on one build and one set of reference saves; a rebuild between runs makes them incomparable.
- Three runs of each setting, the median; a difference under 3 to 4 % is noise.
- Run a base configuration at the start and the end of a long battery, or on two days, to see the noise.
