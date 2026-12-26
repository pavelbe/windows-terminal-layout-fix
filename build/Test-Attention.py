#!/usr/bin/env python3
"""Exercise patched TerminalApp logic with synthetic pane and profile inputs.

Run with Python 3 and a C++20 compiler on the prepared source tree. No XAML,
Windows, desktop, clipboard or user data is needed. The real build and manual
checks remain separate.
"""
import argparse
import json
import os
from pathlib import Path
import subprocess
import tempfile


def section(text, start, end):
    first = text.index(start)
    return text[first:text.index(end, first)]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    args = parser.parse_args()
    app = args.source / 'src/cascadia/TerminalApp'
    tab = (app / 'Tab.cpp').read_text(encoding='utf-8-sig')
    actions = (app / 'AppActionHandlers.cpp').read_text(encoding='utf-8-sig')
    selector = section(actions[actions.index('void TerminalPage::_HandleNewTab('):],
                       'if (terminalArgs.Commandline()', 'const auto folder{')
    settings = json.loads((Path(__file__).resolve().parents[1] / 'settings/settings.json').read_text())
    action = next(b['id'] for b in settings['keybindings'] if b['keys'] == 'alt+0')
    command = next(a['command'] for a in settings['actions'] if a['id'] == action)
    profile = next(p for p in settings['profiles']['list'] if p['guid'] == command['profile'])
    if command['action'] != 'newTab' or profile['commandline'] != 'explorer.exe':
        raise SystemExit('Alt+0 must select the Explorer folder profile')
    # Compile the actual decision blocks. Stub only their XAML and WinRT inputs.
    code = r'''
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cwchar>
#include <iostream>
#include <limits>
#include <optional>
#include <string>
#include <utility>
#include <unordered_map>
#include <vector>

namespace til { struct color { uint8_t r, g, b; }; }
''' + section(tab, 'static til::color _ringColor', 'namespace winrt::TerminalApp') + r'''
namespace winrt { using hstring = std::wstring; }
#define _wcsicmp wcscasecmp
''' + section(actions, 'static std::optional<std::wstring> _ExplorerTarget', 'void TerminalPage::_HandleNewTab') + r'''
struct Args {
    std::wstring name, command;
    std::optional<int> index;
    auto Profile() const { return name; }
    auto ProfileIndex() const { return index; }
    auto Commandline() const { return command; }
};
struct Profile {
    std::wstring command;
    explicit operator bool() const { return !command.empty(); }
    const auto& Commandline() const { return command; }
};
const std::wstring guid = L''' + json.dumps(profile['guid']) + r''';
struct Settings {
    Profile GetProfileForArgs(const Args& args) const {
        if (args.name == guid || args.name == L"Explorer: Terminal folder") return {L"explorer.exe"};
        if (args.index == 0) return {L"explorer.exe shell:MyComputerFolder"};
        if (args.name == L"Shell") return {L"cmd.exe"};
        return {};
    }
};
std::optional<std::wstring> checkExplorer(const Args& terminalArgs) {
    Settings _settings;
    ''' + selector + r'''
            return explorerTarget;
        }
    }
    return std::nullopt;
}
struct Pane {
    uint32_t id;
    uint64_t state;
    int reads = 0;
    uint64_t progress = 0;
    std::optional<til::color> color;
    std::optional<til::color> starting;
    bool terminal = true;
    struct Content {
        Pane* p;
        uint64_t TaskbarState() const { return ++p->reads, p->state; }
        uint64_t TaskbarProgress() const { return p->progress; }
        struct ColorRef {
            std::optional<til::color> val;
            explicit operator bool() const { return val.has_value(); }
            til::color Value() const { return val.value(); }
        };
        ColorRef TabColor() const { return {p->starting ? p->starting : p->color}; }
        struct OptionalColor { bool HasValue; til::color Color; };
        OptionalColor ApplicationTabColor() const {
            return {p->color.has_value(), p->color.value_or(til::color{})};
        }
        explicit operator bool() const { return p != nullptr; }
    };
    Content GetContent() { return {this}; }
    Content GetTerminalControl() { return {terminal ? this : nullptr}; }
    std::optional<uint32_t> Id() const { return id; }
    void UpdateVisuals() {}
};
struct Root {
    std::vector<Pane> panes;
    template<class F> void WalkTree(F f) { for (auto& p : panes) f(&p); }
};
using Waiting = std::vector<std::pair<uint32_t, uint64_t>>;
using Frames = std::unordered_map<uint32_t, unsigned>;
auto update(Root* _rootPane, Waiting& _waitingPanes, Frames& _steadyFrames, bool _attentionSeen = false) {
    const auto _focused = [] { return false; };
''' + section(tab[tab.index('void Tab::_UpdateAttention()'):], 'std::vector<std::pair', 'if (_waitingPanes.empty())') + r'''
    return std::pair{ newSignal, hasError };
}
auto update(Root* root, Waiting& waiting) {
    Frames frames;
    return update(root, waiting, frames);
}
int main() {
    bool ok = true;
    auto check = [&](bool pass, const char* label) {
        std::cout << (pass ? "PASS " : "FAIL ") << label << "\n";
        ok &= pass;
    };
    check(checkExplorer({guid}) == L"", "Alt+0 GUID opens the Terminal directory");
    check(checkExplorer({L"Explorer: Terminal folder"}) == L"", "explicit name");
    check(checkExplorer({L"", L"", 0}) == L"shell:MyComputerFolder", "profile index zero");
    check(!checkExplorer({L"Shell"}) && !checkExplorer({L"Unknown"}), "ordinary and missing profile");
    check(!checkExplorer({}) && !checkExplorer({guid, L"override", 0}), "default and command override");
    Root root{ { { 1, 4 }, { 2, 0 } } };
    Waiting waiting;
    check(update(&root, waiting) == std::pair{true, false}, "first pause");
    check(update(&root, waiting) == std::pair{false, false}, "repeat pause");
    check(root.panes[0].reads == 2, "one state read per pane per event");
    root.panes[1].state = 2;
    check(update(&root, waiting) == std::pair{true, true}, "new error");
    std::reverse(root.panes.begin(), root.panes.end());
    check(update(&root, waiting) == std::pair{false, true}, "reorder retains error without flashing");
    root.panes[0].state = 0;
    check(update(&root, waiting) == std::pair{false, false}, "remove error");
    root.panes[1].state = 2;
    check(update(&root, waiting) == std::pair{true, true}, "pause to error");
    check(update(nullptr, waiting) == std::pair{false, false} && waiting.empty(), "detach");
    // The watcher alternates color and advances the same paused ring. A visit
    // freezes the color only. The first off phase after that is a reminder.
    Frames frames;
    Root split{ { { 1, 0 }, { 2, 4 } } };
    auto& pane = split.panes[1];
    auto phase = [&](uint64_t progress, std::optional<til::color> color) {
        pane.progress = progress;
        pane.color = color;
        return update(&split, waiting, frames, true).first;
    };
    constexpr til::color amber{255,179,0}, red{255,59,48}, blue{51,102,204};
    update(&split, waiting, frames);
    check(!phase(25, amber) && !phase(50, blue) && !phase(75, amber) && !phase(100, blue),
          "unseen sibling pulse cannot count as a second reminder");
    check(!phase(25, amber) && !phase(50, amber) && !phase(75, amber) && !phase(100, amber)
          && !phase(25, amber), "visited dialog still animates without a new signal");
    check(phase(50, blue), "unanswered dialog re-arms without dropping paused state");
    check(!phase(75, amber) && !phase(100, blue), "one reminder edge per steady interval");
    for (auto v : {25, 50, 75, 100}) phase(v, red);
    check(phase(50, std::nullopt), "red attention and default project color");
    for (auto v : {25, 50, 75, 100}) phase(v, blue);
    check(!phase(50, std::nullopt), "ordinary progress color change stays quiet");
    pane.starting = blue;
    for (auto v : {25, 50, 75, 100}) phase(v, amber);
    check(phase(50, blue), "pinned --tabColor cannot mask an application reminder");
    pane.starting = amber;
    for (auto v : {25, 50, 75, 100}) phase(v, red);
    check(phase(100, amber), "red reminder on an amber project");
    for (auto v : {25, 50, 75, 100}) phase(v, red);
    phase(49, red);
    check(!phase(100, amber), "an unrelated progress value breaks the marker cycle");
    pane.terminal = false;
    for (auto v : {25, 50, 75, 100}) phase(v, red);
    check(!phase(100, amber), "non-terminal content cannot send a VT reminder");
    bool contrast = true;
    for (int i = 0; i < 256; ++i) {
        const auto g = static_cast<uint8_t>(i);
        const til::color gray{g, g, g};
        const auto color = _ringColor(gray, gray);
        const double s = i / 255.0;
        const auto l = (s <= 0.04045 ? s / 12.92 : std::pow((s + 0.055) / 1.055, 2.4)) + 0.05;
        contrast &= color.r == color.g && color.r == color.b &&
                    ((color.r == 0 && l / 0.05 >= 4.5) || (color.r == 255 && 1.05 / l >= 4.5));
    }
    check(contrast, "contrast >= 4.5 on all 256 grays");
    check(_ringColor({255, 179, 0}, {0, 0, 0}).g == 179, "preserve readable amber");
    return !ok;
}
'''
    with tempfile.TemporaryDirectory() as work:
        exe = Path(work) / 'attention'
        subprocess.run([os.environ.get('CXX', 'c++'), '-std=c++20', '-x', 'c++', '-', '-o', exe],
                       input=code, text=True, check=True)
        return subprocess.run([exe]).returncode


if __name__ == '__main__':
    raise SystemExit(main())
