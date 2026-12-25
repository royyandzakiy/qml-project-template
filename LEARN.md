# Learn with this repo

How to use it: go through the steps in order. Read the files listed for a step, do its exercise, then go to the next one.

## Step 1: A core without Qt, a viewmodel, a QML module, and a test at each layer

**What you learn:**

- Three layers with one direction. QML knows the viewmodel, the viewmodel knows the core, and the core knows nothing about Qt.
- A viewmodel: a small `QObject` with properties and signals that turns plain C++ into something QML can bind to.
- A QML module as a CMake target, so that types are registered at build time and mistakes show up before the app runs.
- The right test tool per layer: GoogleTest for the core, QtTest for the viewmodel, Qt Quick Test for the QML.
- One pinned formatter version. Another major version of clang-format lays out some code differently, so the targets stop instead of rewriting files.

**Read these files, in this order:**

1. `src/core/counter.hpp`, `src/core/counter.cpp` and `src/core/CMakeLists.txt`: the logic. The target doesn't link Qt, so a Qt include in here fails to compile.
2. `test/test_counter.cpp`: the core tested without a window or an event loop.
3. `src/viewmodels/counter_view_model.hpp` and `.cpp`: `QML_ELEMENT`, two `Q_PROPERTY` lines and one signal that both use.
4. `test/test_counter_view_model.cpp`: checks that the signal is sent, because without it the screen would keep the old value.
5. `qml/CMakeLists.txt`: `qt_add_qml_module` with the QML files and the viewmodel sources.
6. `qml/Main.qml` and `qml/components/CounterCard.qml`: the card has properties and signals only. It doesn't know the viewmodel, so it can be tested alone.
7. `test/qml/tst_counter_card.qml` and `test/qml/tst_main_window.qml`: the card alone, then the whole window.
8. `src/main.cpp`: start the app and load the module, nothing else.
9. `cmake/format.cmake` and `cmake/check_clang_format_version.cmake`: how CMake finds clang-format 21, and what happens with another version.

**Run it:**

From a Visual Studio developer shell, with `VCPKG_ROOT` set to your own vcpkg folder. The first configure builds Qt, about an hour. Later ones take it from the cache.

```sh
cmake --preset clang-cl-debug -D BUILD_TESTING=ON
cmake --build --preset clang-cl-debug
ctest --preset test-clang-cl-debug
python -m pip install clang-format==21.1.8
cmake --build --preset clang-cl-debug --target format-check
```

**Exercise:** Add a "decrement" action through all layers, with a rule in the core that the count never goes below zero. Start with a failing test in `test/test_counter.cpp`, then the core, then the viewmodel with its test, then a button in `CounterCard.qml` with a `decrementClicked()` signal and a test in `tst_counter_card.qml`. You know it works when each of the three test programs has a new test that passes, and when `countChanged` is not sent for a decrement at zero. Notice where the rule lives: if you had to write it in QML or in the viewmodel, a layer is doing the work of another.

**Going further:**

- Qt docs, "Overview - QML and C++ Integration": https://doc.qt.io/qt-6/qtqml-cppintegration-overview.html
- Qt docs, "Qt Quick Test": https://doc.qt.io/qt-6/qtquicktest-index.html

## Step 2: A GUI app tested without a screen, and a cache that spares the Qt build

**What you learn:**

- Qt picks how it draws at run time, with a platform plugin. `offscreen` draws into memory, so a window opens, renders and takes clicks on a server without a screen.
- vcpkg builds Qt as DLLs on Windows and as static libraries on Linux. A static program can't load a plugin from a folder. Each plugin it needs must be linked in, and a missing one shows up only at run time: "plugin not found".
- CMake can find the QML plugins for you. `qt_import_qml_plugins` reads the imports in the `.qml` files. Called on the library with the QML files, it passes the plugins on to every program that links the library.
- A binary cache keeps each built package under a hash of everything that went into it. The first build of Qt takes hours, the next ones a few minutes. Save the cache right after the configure step, or a failed test throws the hours away.
- Big static programs need memory to link. Several links at once can end with a killed linker and no clear message.

**Read these files, in this order:**

1. `CMakePresets.json`, the preset `test-clang-linux-debug`: one variable, `QT_QPA_PLATFORM`.
2. The end of `qml/CMakeLists.txt`: the QML plugins of a static Qt.
3. `test/CMakeLists.txt`: the `offscreen` plugin for the two Qt test programs, and `QtTest`, which only the test files import.
4. `scripts/setup-ubuntu.sh`: one script for your computer, a container and CI.
5. `.github/workflows/build-and-test.yml`, job `linux`: restore, configure, save, and only then build and test.

**Run it:**

On Ubuntu 24.04, also in WSL or a container. The first configure builds Qt, which can take hours.

```sh
bash scripts/setup-ubuntu.sh
export VCPKG_ROOT=$HOME/vcpkg
cmake --preset clang-linux-debug -D BUILD_TESTING=ON
cmake --build --preset clang-linux-debug
ctest --preset test-clang-linux-debug
```

**Exercise:** Remove the call of `qt_import_qml_plugins` and build again on Linux. The build passes. Run the tests, and read the message of `qml_tests`. Then put it back. You know it works when you can say why the compiler and the linker had nothing to complain about.

**Going further:**

- Qt docs, "Qt Platform Abstraction": https://doc.qt.io/qt-6/qpa.html
- Qt docs, "qt_import_qml_plugins": https://doc.qt.io/qt-6/qt-import-qml-plugins.html
- Microsoft docs, "vcpkg binary caching": https://learn.microsoft.com/vcpkg/users/binarycaching
