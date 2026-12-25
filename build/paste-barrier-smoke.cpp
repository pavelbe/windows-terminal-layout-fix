// Compile with the same flags as paste-runtime-fixture.cpp. Run in an isolated
// scratch directory. The witness window is never created and the clipboard is never opened.
#include <Windows.h>
#include <filesystem>
#include <iostream>

static bool acceptData;
static int attempts;
static HANDLE fakeSetClipboardData(UINT format, HANDLE data)
{
    ++attempts;
    if (!acceptData || !data)
    {
        return nullptr;
    }
    if (format == CF_BITMAP)
    {
        DeleteObject(data);
    }
    else
    {
        GlobalFree(data);
    }
    return reinterpret_cast<HANDLE>(1);
}

static ULONGLONG advanceTime()
{
    static ULONGLONG now = 0;
    return now += 30000;
}

#define SetClipboardData fakeSetClipboardData
#define GetTickCount64 advanceTime
#define wmain fixtureMain
#include "paste-runtime-fixture.cpp"
#undef wmain
#undef GetTickCount64
#undef SetClipboardData

int wmain()
{
    namespace fs = std::filesystem;
    bool ok = true;
    for (const bool bitmap : { false, true })
    {
        for (int scenario = 0; scenario < 3; ++scenario)
        {
            directory = L"witness-" + std::to_wstring(GetCurrentProcessId()) + L"-" +
                        std::to_wstring(bitmap) + L"-" + std::to_wstring(scenario);
            if (!fs::create_directory(directory))
            {
                return 2;
            }
            bitmapData = bitmap;
            payload = L"synthetic";
            acceptData = scenario == 2;
            attempts = 0;
            if (scenario != 0)
            {
                mark(directory + L"\\release");
            }
            windowProc(nullptr, WM_RENDERFORMAT, bitmap ? CF_BITMAP : CF_UNICODETEXT, 0);
            const auto passed = exists(directory + L"\\requested") &&
                                exists(directory + L"\\rendered") == acceptData &&
                                exists(directory + L"\\render.failed") == !acceptData &&
                                attempts == (scenario == 0 ? 0 : 1);
            std::cout << (passed ? "PASS" : "FAIL") << " bitmap=" << bitmap << " scenario=" << scenario << "\n";
            ok &= passed;
            fs::remove_all(directory);
        }
    }
    return ok ? 0 : 1;
}
