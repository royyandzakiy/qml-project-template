# qml-project-template

Starter for Qt 6 / QML desktop apps in C++23, built with CMake presets and vcpkg. I use it as the base for new QML tools: copy it, rename `project()`, and start adding screens.

| Counter tab (C++ viewmodel) | 3D Viewer tab (Qt Quick 3D) |
|---|---|
| ![Counter tab](docs/screenshot-counter.png) | ![3D viewer tab](docs/screenshot-3d.png) |

Screenshots taken with Spix (`takeScreenshot`) driving the `clang-cl-e2e` build.

## What it does

- **Qt-free core, QML on top** - app logic in `src/core/` (plain C++, builds and tests without Qt), `QML_ELEMENT` viewmodels in `src/viewmodels/`, UI in `qml/` as a static `App` QML module
- **Two example tabs** - a counter driven by a C++ viewmodel, and a Qt Quick 3D viewer (drag to orbit, wheel or buttons to zoom, auto-rotate)
- **Tests at every layer** - GTest for `core`, QtTest for viewmodels, Qt Quick Test for QML components, and [Spix](https://github.com/faaxm/spix) E2E where a Python script clicks through the running app
- **Runs straight from the build** - windeployqt + `qt.conf` after every build; `cmake --install` and cpack give a self-contained zip
- **Same tooling in any editor** - clangd, clang-format, clang-tidy, qmlformat and qmllint, all driven from CMake targets (see [EDITOR_SETUP.md](EDITOR_SETUP.md))

## Architecture

Dependencies only point downward: QML knows the viewmodels, the viewmodels know `core`, and `core` knows nothing about Qt (its CMake target has no Qt link and AUTOMOC is off, so an accidental `#include <QString>` fails to compile).

```mermaid
flowchart TB
    subgraph exe["qt_qml_simple_hello (src/main.cpp)"]
        main["QQmlApplicationEngine<br/>loadFromModule(App, Main)"]
    end

    subgraph qml["App QML module (qml/, static lib app_qml)"]
        mainqml["Main.qml<br/>TabBar + StackLayout"]
        card["components/CounterCard.qml"]
        viewer["components/ModelViewer.qml"]
    end

    subgraph vm["src/viewmodels/ (compiled into app_qml)"]
        cvm["CounterViewModel<br/>QML_ELEMENT, Q_PROPERTY count/label"]
    end

    subgraph core["src/core/ (app_core, no Qt)"]
        counter["core::Counter"]
    end

    qt["Qt 6.8 from vcpkg<br/>Quick, QuickControls2, Quick3D"]

    main -->|"Q_IMPORT_QML_PLUGIN(AppPlugin)"| mainqml
    mainqml --> card
    mainqml --> viewer
    mainqml -->|"creates"| cvm
    cvm --> counter
    viewer -->|"View3D, OrbitCameraController"| qt
    mainqml --> qt
```

A click on the counter tab goes through every layer and comes back as a property binding:

```mermaid
sequenceDiagram
    actor User
    participant Card as CounterCard.qml
    participant Main as Main.qml
    participant VM as CounterViewModel (C++)
    participant Core as core::Counter

    User->>Card: click "Click me"
    Card->>Main: incrementClicked()
    Main->>VM: counter.increment()
    VM->>Core: increment()
    VM-->>Main: emit countChanged()
    Main->>VM: read label
    VM->>Core: label()
    Core-->>VM: "Clicked once"
    VM-->>Card: label binding updates
    Card-->>User: shows "Clicked once"
```

## Requirements

- CMake 3.28+ and Ninja
- Windows: Visual Studio 2022 (MSVC toolset + Windows SDK) and LLVM clang-cl. Configure from a *Developer PowerShell for VS 2022*
- vcpkg (`C:/vcpkg`, `VCPKG_ROOT`, or PATH). Qt 6.8.3 comes from it; the first configure builds Qt from source (~1h), later ones restore it from vcpkg's binary cache
- Python 3 for the E2E test
- Tested on: Windows 11 with clang-cl (`clang-cl-debug`, `clang-cl-release`, `clang-cl-e2e`), Ubuntu 24.04 with clang 21 (`clang-linux-debug`)

`scripts/setup-windows.ps1` (or `scripts/setup-ubuntu.sh`) installs the toolchain.

## Quick start

```bash
git clone https://github.com/royyandzakiy/qml-project-template.git
cd qml-project-template
cmake --preset clang-cl-debug -D BUILD_TESTING=ON
cmake --build --preset clang-cl-debug
ctest --preset test-clang-cl-debug
```

The app ends up in `bin/clang-cl-debug/qt_qml_simple_hello.exe`. Other presets worth knowing:

| Preset | What it's for |
|--------|---------------|
| `clang-cl-release` | Release build; `cpack --config build/clang-cl-release/CPackConfig.cmake` zips it |
| `clang-cl-e2e` | Debug + Spix server, also runs the Python E2E (test builds only, it opens an automation port) |
| `msvc-*`, `clang-linux-*`, `gcc-linux-*`, `appleclang-*` | Other toolchains (`cmake --list-presets`) |

Build options (ccache, PCH, sanitizers, clang-tidy, Tracy, ...) live in `project_options.cmake`.

## Build, test, ship

```mermaid
flowchart LR
    preset["cmake --preset &lt;p&gt;"] --> vcpkg["vcpkg manifest install<br/>Qt, fmt (+ anyrpc for e2e)<br/>first run ~1h, then cached"]
    vcpkg --> build["cmake --build"]
    build --> deploy["windeployqt + qt.conf<br/>into bin/&lt;p&gt;/"]
    deploy --> run["run the app<br/>from bin/&lt;p&gt;/"]

    build --> ctest["ctest --preset test-&lt;p&gt;"]
    ctest --> t1["unit_tests<br/>GTest on core"]
    ctest --> t2["viewmodel_tests<br/>QtTest"]
    ctest --> t3["qml_tests<br/>Qt Quick Test"]
    ctest --> t4["e2e_counter<br/>Python + Spix<br/>(clang-cl-e2e only)"]

    build --> install["cmake --install<br/>windeployqt + vcpkg DLLs + qt.conf"]
    install --> zip["cpack ZIP<br/>(release)"]
```

CI (`.github/workflows/build-and-test.yml`) runs the same presets on Windows: `clang-cl-debug`, `clang-cl-release` (plus the zip) and `clang-cl-e2e`. A second job runs `clang-linux-debug` on Ubuntu.

## Formatting

`cmake --build --preset <preset> --target format-check` checks C++ and QML, and `--target format` rewrites them. clang-format is pinned to major version 21 (`python -m pip install clang-format==21.1.8`). With another version both targets stop with a message and leave the C++ files alone.

## Learning steps

Each step is a git tag with a lesson in [LEARN.md](LEARN.md).

| Tag | What it adds |
|---|---|
| `step-01` | Core, viewmodel and QML module with a test at each layer, and one pinned formatter version |
| `step-02` | A Linux job: tests without a screen, a static Qt, and a cache that spares the Qt build |

## Starting a new project from it

1. Rename `project()` in `CMakeLists.txt`, swap `resources/app.ico`, set `version.txt`.
2. New `.qml` files go into `QML_FILES` in `qml/CMakeLists.txt`; C++ types that QML uses go into `SOURCES` there.
3. Logic that doesn't need Qt goes into `src/core/`, with GTest tests next to the others in `test/`.

## Limitations

- Verified: Windows with clang-cl, and Linux with clang (`clang-linux-debug` in an Ubuntu 24.04 container, tests without a screen). The macOS presets have not been run.
- On Linux vcpkg builds Qt as static libraries. The test programs are about 1 GB each in a debug build, so link one at a time on a computer with little memory: `-D CMAKE_JOB_POOLS=link=1 -D CMAKE_JOB_POOL_LINK=link`.
- The app has no install rule for the Qt runtime on Linux. With the static Qt it is one program. Check the LGPL terms before you give that program to others.
- MinGW isn't supported (vcpkg's Qt on MinGW triplets is too fragile).
- Every extra Qt module (e.g. `qtserialport`) means another long vcpkg build, once.
- Extracting the release zip into a very deep folder breaks QML plugin loading (Windows' 260-character path limit).

More notes in [DEVELOPMENT.md](DEVELOPMENT.md) and [CHANGELOG.md](CHANGELOG.md). Built on top of my [cpp-project-template](https://github.com/royyandzakiy/cpp-project-template).

## Clean clone check

24 December 2026, at step 1, from a new `git clone` in an empty folder: Windows 11 with `clang-cl-release` builds, 5 of 5 tests pass, and `cpack` makes the zip.

## Extend it

| To add | Change |
|---|---|
| A screen | A `.qml` file in `qml/`, its name in `QML_FILES` in `qml/CMakeLists.txt`, a tab in `qml/Main.qml`, and a `tst_<name>.qml` in `test/qml/` |
| Logic | A class in `src/core/`, its name in `src/core/CMakeLists.txt`, and a test file in `test/CMakeLists.txt` |
| Something C++ that QML can use | A `QML_ELEMENT` class in `src/viewmodels/`, its files under `SOURCES` in `qml/CMakeLists.txt`, and a test like `test/test_counter_view_model.cpp` |
| A Qt module | `vcpkg.json`, `_qt_components` in `project_dependencies.cmake`, and the target that links it |
| A click test through the whole app | A method in `test/e2e/test_counter_e2e.py`, with the `objectName` of each item it uses |
| Your own names | `project()` in `CMakeLists.txt`, `version.txt`, `resources/app.ico` |

## License

MIT - see [LICENSE](LICENSE).
