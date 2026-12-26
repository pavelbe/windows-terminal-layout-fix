#!/usr/bin/env python3
"""Exercise the actual waiting-pane selectors with fake windows and scrollback."""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile


def body(source, signature, indent=4):
    begin = source.index('{', source.index(signature))
    return source[begin:source.index('\n' + ' ' * indent + '}', begin)] + '\n}'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    root = parser.parse_args().source / 'src/cascadia'
    tab = (root / 'TerminalApp/Tab.cpp').read_text(encoding='utf-8-sig')
    actions = (root / 'TerminalApp/AppActionHandlers.cpp').read_text(encoding='utf-8-sig')
    emperor = (root / 'WindowsTerminal/WindowEmperor.cpp').read_text(encoding='utf-8-sig')
    code = r'''
#include <algorithm>
#include <iostream>
#include <memory>
#include <optional>
#include <vector>
#include <cstdint>
#define ASSERT_UI_THREAD() ((void)0)
namespace gsl { template<class T> T narrow_cast(auto n) { return static_cast<T>(n); } }
namespace til { auto& at(auto& v, size_t i) { return v.at(i); } }
struct Pane {
    bool wait = false;
    bool IsWaitingForUser() const { return wait; }
    struct Control {
        int* top;
        explicit operator bool() const { return top; }
        int BufferHeight() const { return 100; }
        int ViewHeight() const { return 10; }
        void ScrollViewport(int n) const { *top = std::clamp(n, 0, 90); }
    };
    int line = 23;
    Control GetTerminalControl() { return {&line}; }
};
using Ptr = std::shared_ptr<Pane>;
struct Tree {
    std::vector<Ptr> panes;
    Ptr* active;
    void WalkTree(auto visit) { for (auto p : panes) if (visit(p)) break; }
    void FocusPane(Ptr p) { *active = p; }
};
struct Tab {
    Ptr _activePane, _zoomedPane;
    bool _changingActivePane = false;
    Tree tree{ {}, &_activePane };
    Tree* _rootPane = &tree;
    void UpdateZoom(Ptr p) { _zoomedPane = p; }
    Ptr add(bool wait) {
        auto p = std::make_shared<Pane>();
        p->wait = wait;
        if (!_activePane) _activePane = p;
        tree.panes.push_back(p);
        return p;
    }
    Ptr _FindWaitingPane(bool beforeActive, bool afterActive) const ''' + body(tab, 'Tab::_FindWaitingPane(') + r'''
    bool HasWaitingPane(bool beforeActive, bool afterActive) const ''' + body(tab, 'Tab::HasWaitingPane(') + r'''
    bool IsActivePaneWaiting() const ''' + body(tab, 'Tab::IsActivePaneWaiting(') + r'''
    bool FocusWaitingPane(bool beforeActive, bool afterActive) ''' + body(tab, 'Tab::FocusWaitingPane(') + r'''
};
struct Window {
    struct Tabs : std::vector<Tab*> {
        uint32_t Size() const { return size(); }
        Tab* GetAt(uint32_t n) const { return at(n); }
    } _tabs;
    uint32_t index = 0;
    int summons = 0;
    void HandleSummon(auto&) { ++summons; }
    Window* GetWindow(){ return this; }
    Window* GetHandle(){ return this; }
    Window& Logic(){ return *this; }
    std::optional<uint32_t> _GetFocusedTabIndex() const { return index; }
    Tab* _GetTabImpl(Tab* t) const { return t; }
    Tab* _GetFocusedTabImpl() const { return _tabs.GetAt(index); }
    void _SelectTab(uint32_t n){ index=n; }
    std::optional<uint32_t> _FindWaitingTab(bool beforeActive,bool afterActive) const ''' + body(actions, 'TerminalPage::_FindWaitingTab(') + r'''
    bool HasWaitingPane(bool beforeActive,bool afterActive) const ''' + body(actions, 'TerminalPage::HasWaitingPane(') + r'''
    bool IsActivePaneWaiting() const ''' + body(actions, 'TerminalPage::IsActivePaneWaiting(') + r'''
    bool FocusWaitingPane(bool beforeActive,bool afterActive) ''' + body(actions, 'TerminalPage::FocusWaitingPane(') + r'''
    struct Args { void Handled(bool){} };
    void local(Args args = {}) ''' + body(actions, 'TerminalPage::_HandleNextWaitingPane(') + r'''
};
struct Emperor {
    std::vector<std::shared_ptr<Window>> _windows;
    Window* front = nullptr;
    Window* GetForegroundWindow() const { return front; }
    Window* _mostRecentWindow() const { return _windows.at(0).get(); }
    void _assertIsMainThread() const {}
    struct Behavior { void ToggleVisibility(bool){} };
    bool global(Behavior behavior = {}) const ''' + body(emperor, 'bool WindowEmperor::_summonWaitingPane(', 0) + r'''
};
int main(){
    bool ok = true;
    auto check=[&](bool pass, const char* text) {
        std::cout << (pass ? "PASS " : "FAIL ") << text << "\n";
        ok &= pass;
    };
    Tab a,b,c;
    auto p = a.add(true), q = a.add(false), r = b.add(false), other = c.add(false);
    auto left = std::make_shared<Window>(), right = std::make_shared<Window>();
    left->_tabs = {{&a,&b}};
    right->_tabs = {{&c}};
    Emperor e{{left,right},left.get()};
    left->local();
    check(p->line == 90 && q->line == 23, "local sole active request");
    p->line = 24;
    e.global();
    check(p->line == 90, "global sole active request in foreground");
    p->line = 25;
    e.front = nullptr;
    q->wait = true;
    e.global();
    check(p->line == 90 && a._activePane == p && q->line == 23, "return from another program");
    p->line = 26;
    a._zoomedPane = p;
    r->wait = true;
    left->local();
    check(a._activePane == q && a._zoomedPane == q && q->line == 90 && p->line == 26, "next split only, retain zoom");
    left->local();
    check(left->index == 1 && r->line == 90, "next tab");
    e.front = left.get();
    other->wait = true;
    e.global();
    check(other->line == 90 && right->summons == 1 && p->line == 26, "next window before wrap");
    left->local();
    check(left->index == 0 && a._activePane == p && p->line == 90, "local wrap");
    p->wait = q->wait = r->wait = other->wait = false;
    p->line = 27;
    left->local();
    e.global();
    check(p->line == 27 && a._activePane == p, "no waiting pane leaves history alone");
    return !ok;
}
'''
    with tempfile.TemporaryDirectory() as work:
        exe = Path(work) / 'navigation'
        subprocess.run([os.environ.get('CXX', 'c++'), '-std=c++20', '-x', 'c++', '-', '-o', exe],
                       input=code, text=True, check=True)
        return subprocess.run([exe]).returncode


if __name__ == '__main__':
    raise SystemExit(main())
