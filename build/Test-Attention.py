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
    color = (args.source / 'src/inc/til/color.h').read_text(encoding='utf-8-sig')
    header = (app / 'Tab.h').read_text(encoding='utf-8-sig')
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
#include <chrono>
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

namespace til { struct color {
    uint8_t r, g, b, a = 255;
''' + section(color, 'constexpr color layer_over(', '#ifdef D3DCOLORVALUE_DEFINED') + r'''
}; }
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
namespace TerminalApp { using IPaneContent = Pane::Content; }
namespace Windows::UI { using Color = til::color; }
''' + section(tab, 'static void _readProjectColor(', '    // Method Description:') + r'''
struct Root {
    std::vector<Pane> panes;
    template<class F> void WalkTree(F f) { for (auto& p : panes) f(&p); }
};
using Waiting = std::vector<std::pair<uint32_t, uint64_t>>;
using Frames = std::unordered_map<uint32_t, unsigned>;
''' + section(header, 'struct PaneSignal', 'struct ContentEventTokens') + r'''
struct ContentEvents { PaneSignal signal; };
std::unordered_map<uint32_t, ContentEvents> _contentEvents;
// Substitute string resources and formatting, keeping the native age selector.
#define RS_(s) std::wstring{s}
#define FMT_COMPILE(s) s
namespace til {
    std::wstring hstring_format(const wchar_t*, int64_t n, std::wstring_view unit) {
        return std::to_wstring(n) + L" " + std::wstring(unit);
    }
    std::wstring hstring_format(const wchar_t*, std::wstring_view label, std::wstring_view age) {
        return std::wstring(label) + L": " + std::wstring(age);
    }
}
std::wstring hint()
''' + section(tab[tab.index('hstring Tab::_WaitingHint() const'):], '{', '    // Method Description:') + r'''
PaneSignal::Clock::time_point compactUntil{};
void _SetCompactUntil(PaneSignal::Clock::time_point value) { compactUntil = value; }
bool hidden = false;
void HideIcon(bool value) { hidden = value; }
bool visible = false;
void _SetCompletionVisible(bool value) { visible = value; }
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
    // Compare the composite, including the row behind translucent tabs.
    bool dimmed = true;
    for (int alpha = 0; alpha <= 255; ++alpha) {
        for (int channel = 0; channel <= 255; ++channel) {
            const auto c = static_cast<uint8_t>(channel);
            const auto next = _dimInactiveTab({c, c, c, static_cast<uint8_t>(alpha)});
            for (int row : {0, 46, 255}) {
                const double target = 0.8 * (channel * alpha + row * (255 - alpha));
                const int actual = next.r * next.a + row * (255 - next.a);
                dimmed &= std::abs(actual - target) <= 255 && next.r == next.g && next.g == next.b;
            }
        }
    }
    const auto teal = _dimInactiveTab({13, 148, 136, 77});
    check(dimmed && teal.r == 7 && teal.g == 81 && teal.b == 74 && teal.a == 113,
          "inactive fills are 20% darker over dark, neutral and light rows");
    check(checkExplorer({guid}) == L"", "Alt+0 GUID opens the Terminal directory");
    check(checkExplorer({L"Explorer: Terminal folder"}) == L"", "explicit name");
    check(checkExplorer({L"", L"", 0}) == L"shell:MyComputerFolder", "profile index zero");
    check(!checkExplorer({L"Shell"}) && !checkExplorer({L"Unknown"}), "ordinary and missing profile");
    check(!checkExplorer({}) && !checkExplorer({guid, L"override", 0}), "default and command override");
    Root root{ { { 1, 4 }, { 2, 0 } } };
    Waiting waiting;
    auto& first = _contentEvents[1].signal;
    auto& second = _contentEvents[2].signal;
    check(update(&root, waiting) == std::pair{true, false}, "first pause");
    check(hint() == L"LFWaitingAge: LFLessThanMinute", "tooltip for a new prompt");
    first.since -= std::chrono::minutes{4};
    const auto since = first.since;
    second.completed = true;
    check(update(&root, waiting) == std::pair{false, false}, "repeat pause");
    check(hint() == L"LFWaitingAge: 4 LFMinuteUnit", "elapsed whole minutes on demand");
    check(first.since == since, "repeated progress preserves the original wait time");
    check(second.completed && !visible, "a sibling question masks completion without losing it");
    check(root.panes[0].reads == 2, "one state read per pane per event");
    root.panes[1].state = 2;
    check(update(&root, waiting) == std::pair{true, true}, "new error");
    check(hint() == L"LFErrorAge: LFLessThanMinute", "an error takes priority over an older question");
    check(!second.completed, "new work on the original pane invalidates its old completion");
    std::reverse(root.panes.begin(), root.panes.end());
    check(update(&root, waiting) == std::pair{false, true}, "reorder retains error without flashing");
    root.panes[0].state = 0;
    check(update(&root, waiting) == std::pair{false, false}, "remove error");
    root.panes[1].state = 2;
    check(update(&root, waiting) == std::pair{true, true}, "pause to error");
    check(first.since > since, "transition to an error resets elapsed time");
    check(update(nullptr, waiting) == std::pair{false, false} && waiting.empty(), "detach");
    root.panes[1].state = 1;
    second.completed = true;
    update(&root, waiting);
    check(!visible && second.completed, "ordinary sibling progress masks completion");
    root.panes[1].state = 0;
    update(&root, waiting);
    check(hint().empty(), "no wait time on a quiet tab");
    check(visible, "deferred completion appears as soon as the neighbour is idle");
    update(nullptr, waiting);
    check(!visible, "detached content cannot leave a badge");
    first.SetCompact(true);
    check(update(&root, waiting) == std::pair{false, false} && !visible && hidden && second.completed &&
          compactUntil > PaneSignal::Clock::now() && hint().empty(), "compact masks sibling completion without asking for input");
    const auto oldExpiry = compactUntil;
    first.compactUntil -= std::chrono::seconds{12};
    first.SetCompact(true);
    update(&root, waiting);
    check(compactUntil >= oldExpiry, "repeated compact renews the lease");
    root.panes[0].state = 4;
    check(update(&root, waiting).first && waiting.size() == 1 && compactUntil == first.compactUntil,
          "question retains priority during compact");
    root.panes[0].state = 2;
    check(update(&root, waiting).second, "error during compact");
    root.panes[0].state = 1;
    update(&root, waiting);
    check(waiting.empty() && compactUntil == first.compactUntil && !visible, "work preserves compaction");
    root.panes[0].state = 0;
    second.completed = true;
    first.SetCompact(false);
    update(&root, waiting);
    check(visible && !hidden && compactUntil == PaneSignal::Clock::time_point{}, "end restores deferred sibling completion");
    second.SetCompact(true);
    first.SetCompact(true);
    first.SetCompact(false);
    update(&root, waiting);
    check(!second.completed && compactUntil == second.compactUntil, "independent pane lease, clears own old completion");
    update(nullptr, waiting);
    check(compactUntil == PaneSignal::Clock::time_point{}, "detach clears compact");
    second.compactUntil -= std::chrono::seconds{36};
    update(&root, waiting);
    check(compactUntil == PaneSignal::Clock::time_point{} && !visible, "lost end expires without false completion");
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
    std::optional<til::color> project;
    Pane changing{3, 0};
    const auto observe = [&](uint64_t state, std::optional<til::color> color) {
        changing.state = state;
        changing.color = color;
        _readProjectColor(changing.GetContent(), project);
        return project ? project->g : -1;
    };
    check(observe(0, blue) == blue.g && observe(4, amber) == blue.g,
          "live pause before throttled progress keeps the project color");
    check(observe(0, amber) == amber.g && observe(4, red) == amber.g,
          "real amber project with a red marker");
    check(observe(0, red) == red.g && observe(2, amber) == red.g,
          "real red project survives an error");
    check(observe(0, std::nullopt) == -1 && observe(4, amber) == -1,
          "color reset restores the default theme");
    changing.starting = blue;
    check(observe(0, std::nullopt) == blue.g && observe(4, amber) == blue.g,
          "explicit launch color outranks the marker");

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
    // Compile the actual selected/background decision against synthetic focus and scroll state.
    struct View {
        int top;
        explicit operator bool() const { return true; }
        int BufferHeight() const { return 100; }
        int ViewHeight() const { return 20; }
        int ScrollOffset() const { return top; }
    };
    auto shouldPulse = [](bool selected, bool _attentionSeen, bool _windowActive, bool activeWait,
                          int top, bool _reminderActive, size_t count = 1) {
        const auto _focused = [] { return true; };
        const auto IsActivePaneWaiting = [&]{ return activeWait; };
        const auto GetActiveTerminalControl = [&]{ return View{top}; };
        const std::vector<int> _waitingPanes(count);
''' + section(tab[tab.index('void Tab::_RefreshAttentionPulse()'):], 'auto pulse = !_attentionSeen;', '_SetSignalPulse(pulse);') + r'''
        return pulse;
    };
    check(!shouldPulse(true, false, true, true, 80, false), "steady edge while reading at the bottom");
    check(shouldPulse(true, true, true, true, 79, false), "one row of history resumes the pulse");
    check(shouldPulse(true, true, false, true, 80, false), "selected on the other monitor");
    check(shouldPulse(true, true, true, false, 80, false), "another pane waits");
    check(shouldPulse(true, true, true, true, 80, false, 2), "second simultaneous request stays visible");
    check(shouldPulse(true, true, true, true, 80, true), "focused reminder");
    check(!shouldPulse(false, true, true, false, 80, false), "visited background steady");
    check(shouldPulse(false, false, true, false, 80, false), "unseen background pulses");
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
