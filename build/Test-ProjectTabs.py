#!/usr/bin/env python3
"""Compile the project-label helpers straight from the prepared Terminal sources."""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    folder = parser.parse_args().source / "src/cascadia/TerminalApp"
    source = (folder / "Tab.cpp").read_text(encoding="utf-8-sig")
    if "// BEGIN LF project labels" not in source:
        raise SystemExit("FAIL project label helpers missing")
    functions = source.split("// BEGIN LF project labels", 1)[1].split("// END LF project labels", 1)[0]
    code = r'''
#include <string_view>
#include <cassert>
#include <iostream>
using namespace std::literals;
''' + functions + r'''
int main()
{
    assert(_projectFolder(L"/home/user/Projects/atlas") == L"atlas");
    assert(_projectFolder(L"/home/user/Projects/atlas-site/src/public") == L"atlas-site");
    assert(_projectFolder(L"/home/user/Projects/atlas-desk/") == L"atlas-desk");
    assert(_projectFolder(L"/home/user/Projects/Мой проект/app") == L"Мой проект");
    assert(_projectFolder(L"/home/user/tools/src") == L"tools");
    assert(_projectFolder(L"/home/user/.claude") == L".claude");
    assert(_projectFolder(L"C:\\Projects\\atlas\\dist") == L"atlas");
    assert(_projectFolder(L"\\\\wsl.localhost\\Ubuntu\\home\\user\\Projects\\atlas\\app") == L"atlas");
    assert(_projectFolder(L"/home/user").empty());
    assert(_projectFolder(L"/home/user/Projects/").empty());
    assert(_projectFolder(L"C:\\Windows\\System32").empty());
    assert(_projectFolder(L"not a path").empty());
    assert(_projectFolder(L"").empty());
    assert(_projectFolder(L"/home/user/Projects/../unexpected").empty());
    assert(_projectFolder(L"/home/user/Projects/a\nb").empty());
    assert(_projectFolder(L"/home/user/Projects/a\u202eb").empty());
    assert(_projectFolder(L"/home/user/Projects/x\u200by").empty());
    assert(_projectTail(L"atlas") == L"");
    assert(_projectTail(L"atlas-site") == L"-site");
    assert(_projectTail(L"atlas-desk") == L"-desk");
    assert(_projectTail(L"many-parts-fix") == L"-fix");
    assert(_projectTail(L"no-verylongtail").empty());
    std::cout << "PASS 22 project label and suffix cases\n";
}
'''
    with tempfile.TemporaryDirectory() as tmp:
        binary = Path(tmp) / "labels"
        subprocess.run([os.environ.get("CXX", "c++"), "-std=c++20", "-Wall", "-Wextra", "-Werror",
                        "-x", "c++", "-", "-o", binary], input=code, text=True, check=True)
        subprocess.run([binary], check=True)


if __name__ == "__main__":
    main()
