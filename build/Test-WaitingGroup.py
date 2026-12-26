#!/usr/bin/env python3
"""Run the native cross-process ordering, hotkey and handoff rules without Windows."""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile


def section(text, name):
    return text.split('// BEGIN ' + name, 1)[1].split('// END ' + name, 1)[0]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    folder = parser.parse_args().source / 'src/cascadia/WindowsTerminal'
    native = (folder / 'WindowEmperor.cpp').read_text(encoding='utf-8-sig')
    if '// BEGIN Waiting order' not in native:
        raise SystemExit('FAIL no shared waiting route in this source')
    selectors = native[native.index('AppHost* WindowEmperor::_waitCursor('):
                       native.index('static TerminalApp::SummonWindowBehavior waitingBehavior(')]
    code = r'''
#include <array>
#include <algorithm>
#include <iostream>
#include <memory>
#include <vector>
#include <cstdint>
using HWND = int;
using DWORD = unsigned;
using LPARAM = int64_t;
using UINT = unsigned;
using ULONGLONG = uint64_t;
''' + section((folder / 'WindowEmperor.h').read_text(), 'Waiting rules') + section(native, 'Waiting order') + r'''
struct AppHost {
    int number, active = 0, waits = 0;
    int64_t stamp = 1;
    explicit AppHost(int n) : number(n) {}
    AppHost* GetWindow() { return this; }
    AppHost* GetHandle() { return this; }
    AppHost& Logic() { return *this; }
    int64_t GetLastActivatedTime() const { return stamp; }
    bool IsActivePaneWaiting() const { return waits & (1 << active); }
    int find(bool before, bool after) const {
        if (!before && !after) return IsActivePaneWaiting() ? active : -1;
        if (before && after) return waits & 1 ? 0 : waits & 2 ? 1 : -1;
        if (before && active == 1 && (waits & 1)) return 0;
        if (after && active == 0 && (waits & 2)) return 1;
        return -1;
    }
    bool HasWaitingPane(bool before, bool after) const { return find(before,after)>=0; }
};
struct WindowEmperor {
    struct WaitTarget { std::shared_ptr<AppHost> host; bool before=false, after=false; };
    std::vector<std::shared_ptr<AppHost>> _windows;
    AppHost* foreground = nullptr;
    AppHost* GetForegroundWindow() const { return foreground; }
    AppHost* _mostRecentWindow() const {
        return _windows.at(_windows.at(0)->stamp < _windows.at(1)->stamp ? 1 : 0).get();
    }
    AppHost* _waitCursor(bool& front) const;
    WaitTarget _waitTarget(Segment part, AppHost* cursor) const;
    uint64_t _waitSnapshot() const;
};
''' + selectors + r'''
// Compare the real hierarchical search against a flat list of 12 panes.
// Each process has two windows, each window has two possible waits.
bool checkLayouts() {
    std::array<WindowEmperor,3> group;
    std::array<WaitPeer,3> peers{};
    for (int i=0; i<6; ++i)
        group[i/2]._windows.push_back(std::make_shared<AppHost>(i));
    for (int start=0; start<12; ++start) {
        for (bool external : {false,true}) {
            for (int mask=0; mask<4096; ++mask) {
                for (int i=0; i<3; ++i) {
                    auto& local = group[i];
                    local.foreground = nullptr;
                    for (auto& host : local._windows) {
                        const bool cursor = host->number == start/2;
                        host->stamp = cursor ? 50 : host->number+1;
                        host->active = cursor ? start%2 : (mask+i)%2;
                        host->waits = (mask >> (host->number*2)) & 3;
                        if(cursor && !external) local.foreground=host.get();
                    }
                    auto bits = local._waitSnapshot();
                    peers[i] = {0,0,bits>>4,static_cast<unsigned>(bits&15),true};
                }
                int expected = -1;
                for (int offset=0; offset<12; ++offset) {
                    int pane=(start+offset+(external?0:1))%12;
                    if(mask & (1<<pane)) { expected=pane; break; }
                }
                auto order=waitingOrder(peers);
                int actual = -1;
                if(!order.empty()) {
                    auto [role,part] = order.front();
                    auto& local = group.at(role);
                    bool front = false;
                    auto hit = local._waitTarget(part,local._waitCursor(front));
                    if(!hit.host) return false;
                    int selected = hit.host->find(hit.before, hit.after);
                    if(selected<0) return false;
                    actual=hit.host->number*2+selected;
                }
                if(expected!=actual) {
                    std::cerr << start << " external=" << external << " mask=" << mask
                              << " expected=" << expected << " actual=" << actual << "\n";
                    return false;
                }
            }
        }
    }
    return true;
}
int main() {
    bool ok = true;
    auto check = [&](bool pass, const char* text) {
        std::cout << (pass ? "PASS " : "FAIL ") << text << "\n";
        ok &= pass;
    };
    check(!validHotkey(-1, 3) && !validHotkey(0, 0) && !validHotkey(3, 3) && validHotkey(2, 3),
          "negative, empty, past end and final index");
    auto order = [](const auto& peers) {
        std::vector<int> result;
        for (auto [role, part] : waitingOrder(peers))
            result.push_back(static_cast<int>(role) * 100 + part);
        return result;
    };
    std::array<WaitPeer, 3> p{};
    for (auto& peer : p) { peer.ready = true; peer.flags = Before | Current | After; }
    p[1].flags |= Front;
    p[2].stamp = 80;
    check(order(p) == std::vector<int>{100+After,200+Whole,Whole,100+Before,100+Current},
          "foreground left continues across right and main before wrapping");
    p[1].flags &= ~Front;
    check(order(p) == std::vector<int>{200+Current,200+After,Whole,100+Whole,200+Before},
          "outside the group returns to most recent active wait first");
    p[2].ready = false;
    p[0].stamp = 10;
    p[0].flags = Front | Current;
    check(order(p) == std::vector<int>{100+Whole,Current}, "silent peer skipped even with a newer stamp");
    p[1].flags = 0;
    check(order(p) == std::vector<int>{Current}, "lone selected wait can be revealed");
    p[0].flags = 0;
    check(order(p).empty(), "no wait");
    p[0].flags = Front;
    check(!returnToTerminal(p), "empty: do not minimize the holder");
    p[0].flags = 0;
    p[1].flags = Front;
    check(!returnToTerminal(p), "empty: do not cover the other role");
    p[1].flags = 0;
    check(returnToTerminal(p), "empty: external app returns to Terminal");
    bool rounds = true;
    for (int first=0; first<3; ++first) {
        int cursor = first * 4;
        for (int i=0; i<24; ++i) {
            for (auto& peer : p) { peer.ready=true; peer.flags=Current; }
            auto& at = p[cursor / 4];
            at.flags |= Front;
            if (cursor%4 < 3) at.flags |= After;
            if (cursor%4 > 0) at.flags |= Before;
            auto [role, part] = waitingOrder(p).at(0);
            cursor = part == After ? cursor + 1 : static_cast<int>(role)*4;
            rounds &= cursor == (first*4+i+1)%12;
        }
    }
    check(rounds, "two full rounds from each role with four waits per process");
    check(checkLayouts(), "98,304 layouts including inactive windows, external return and wrap");
    WaitGrant grant{2, 119, 900};
    check(!grant.accept(1,119,850) && !grant.accept(2,118,850) &&
          !grant.accept(2,119,900) && grant.accept(2,119,899) && !grant.accept(2,119,899),
          "only named peer and current ticket before deadline, at most once");
    return !ok;
}
'''
    with tempfile.TemporaryDirectory() as work:
        exe = Path(work) / 'test'
        subprocess.run([os.environ.get('CXX', 'c++'), '-std=c++20', '-Wall', '-Wextra',
                        '-Werror', '-x', 'c++', '-', '-o', exe], input=code, text=True, check=True)
        subprocess.run([exe], check=True)


if __name__ == '__main__':
    main()
