#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <commdlg.h>
#include <shellapi.h>

#include <filesystem>
#include <fstream>
#include <string>
#include <vector>

static std::wstring quote_arg(const std::wstring &value) {
    std::wstring out = L"\"";
    unsigned slashes = 0;
    for (wchar_t ch : value) {
        if (ch == L'\\') {
            ++slashes;
        } else if (ch == L'"') {
            out.append(slashes * 2 + 1, L'\\');
            out.push_back(ch);
            slashes = 0;
        } else {
            out.append(slashes, L'\\');
            slashes = 0;
            out.push_back(ch);
        }
    }
    out.append(slashes * 2, L'\\');
    out.push_back(L'"');
    return out;
}

static std::wstring env_wide(const wchar_t *name) {
    wchar_t buffer[32768] = {};
    const DWORD length = GetEnvironmentVariableW(name, buffer, 32768);
    if (!length || length >= 32768) return L"";
    return std::wstring(buffer, length);
}

static void write_utf8(const std::filesystem::path &path, const std::wstring &text) {
    const int bytes = WideCharToMultiByte(CP_UTF8, 0, text.c_str(), static_cast<int>(text.size()), nullptr, 0, nullptr, nullptr);
    std::string utf8(static_cast<std::size_t>(bytes), '\0');
    if (bytes > 0) WideCharToMultiByte(CP_UTF8, 0, text.c_str(), static_cast<int>(text.size()), utf8.data(), bytes, nullptr, nullptr);
    std::ofstream out(path, std::ios::binary);
    out.write(utf8.data(), static_cast<std::streamsize>(utf8.size()));
}

int WINAPI wWinMain(HINSTANCE, HINSTANCE, PWSTR, int) {
    int argc = 0;
    LPWSTR *argv = CommandLineToArgvW(GetCommandLineW(), &argc);
    std::wstring iso_arg, data_arg;
    bool widescreen = true, dry_run = false;
    for (int i = 1; argv && i < argc; ++i) {
        const std::wstring a = argv[i];
        if (a == L"--iso" && i + 1 < argc) iso_arg = argv[++i];
        else if (a == L"--data" && i + 1 < argc) data_arg = argv[++i];
        else if (a == L"--no-widescreen") widescreen = false;
        else if (a == L"--dry-run") dry_run = true;
    }
    if (argv) LocalFree(argv);

    std::vector<wchar_t> self(32768, L'\0');
    const DWORD length = GetModuleFileNameW(nullptr, self.data(), static_cast<DWORD>(self.size()));
    if (!length || length >= self.size()) {
        MessageBoxW(nullptr, L"Could not locate the application folder.", L"Ape Escape: Pumped & Primed", MB_OK | MB_ICONERROR);
        return 1;
    }
    const std::filesystem::path game_dir = std::filesystem::path(self.data()).parent_path();

    std::filesystem::path data;
    if (!data_arg.empty()) data = std::filesystem::absolute(data_arg);
    else if (!env_wide(L"RECOMPLAUNCHER_DATA").empty()) data = std::filesystem::absolute(env_wide(L"RECOMPLAUNCHER_DATA"));
    else {
        const std::wstring appdata = env_wide(L"APPDATA");
        if (appdata.empty()) {
            MessageBoxW(nullptr, L"Could not locate your AppData folder.", L"Ape Escape: Pumped & Primed", MB_OK | MB_ICONERROR);
            return 1;
        }
        data = std::filesystem::path(appdata) / L"Ape Escape Pumped and Primed Recomp";
    }
    std::error_code ec;
    std::filesystem::create_directories(data / L"game", ec);
    std::filesystem::create_directories(data / L"textures", ec);
    std::filesystem::create_directories(data / L"states", ec);
    std::filesystem::create_directories(data / L"logs", ec);
    if (ec) {
        MessageBoxW(nullptr, L"Could not create the save folder.", L"Ape Escape: Pumped & Primed", MB_OK | MB_ICONERROR);
        return 1;
    }

    const std::filesystem::path settings = data / L"settings.ini";
    std::filesystem::path iso;
    if (!iso_arg.empty()) iso = std::filesystem::absolute(iso_arg);
    else {
        wchar_t saved[32768] = {};
        GetPrivateProfileStringW(L"launch", L"iso", L"", saved, 32768, settings.c_str());
        if (saved[0] && std::filesystem::is_regular_file(std::filesystem::path(saved), ec)) iso = std::filesystem::path(saved);
    }
    if (iso.empty()) {
        wchar_t picked[32768] = {};
        OPENFILENAMEW dialog{};
        dialog.lStructSize = sizeof(dialog);
        dialog.lpstrFile = picked;
        dialog.nMaxFile = 32768;
        dialog.lpstrFilter = L"PlayStation 2 ISO images (*.iso)\0*.iso\0All files (*.*)\0*.*\0";
        dialog.lpstrTitle = L"Choose your Pumped & Primed ISO made from your own disc dump";
        dialog.Flags = OFN_FILEMUSTEXIST | OFN_PATHMUSTEXIST | OFN_NOCHANGEDIR;
        dialog.lpstrDefExt = L"iso";
        if (!GetOpenFileNameW(&dialog)) return 0;
        iso = std::filesystem::absolute(picked);
    }
    if (!dry_run && !std::filesystem::is_regular_file(iso, ec)) {
        MessageBoxW(nullptr, L"The disc image was not found. Pick it again.", L"Ape Escape: Pumped & Primed", MB_OK | MB_ICONERROR);
        return 1;
    }
    WritePrivateProfileStringW(L"launch", L"iso", iso.c_str(), settings.c_str());

    const std::filesystem::path runner = game_dir / L"ps2run.exe";
    const std::filesystem::path elf = game_dir / L"SLUS_210.96";
    if (!std::filesystem::is_regular_file(runner, ec)) {
        MessageBoxW(nullptr, L"The game runner is missing from this folder. Download a full release or build it with scripts/build-local.sh.",
                    L"Ape Escape: Pumped & Primed", MB_OK | MB_ICONERROR);
        return 1;
    }

    const bool big_picture = env_wide(L"RECOMPLAUNCHER_MODE") == L"bigpicture";
    std::wstring command = quote_arg(runner.wstring()) + L" " + quote_arg(elf.wstring()) + L" --disc " + quote_arg(iso.wstring()) +
                           (big_picture ? L" --fullscreen" : L" --window") + (widescreen ? L" --widescreen" : L"") +
                           L" --game-dir " + quote_arg((data / L"game").wstring()) + L" --quick-dir " + quote_arg(data.wstring()) +
                           L" --memcard " + quote_arg((data / L"memorycard.ps2").wstring());
    if (dry_run) {
        write_utf8(data / L"launch_command.txt", command + L"\n");
        return 0;
    }

    SetEnvironmentVariableW(L"PS2_TEX_OVERRIDES", (data / L"textures").c_str());
    SetEnvironmentVariableW(L"PS2_TEX_HOT_RELOAD", L"1");
    SetEnvironmentVariableW(L"PS2_WINDOW_TITLE", L"Ape Escape: Pumped & Primed");

    std::vector<wchar_t> mutable_command(command.begin(), command.end());
    mutable_command.push_back(L'\0');
    STARTUPINFOW startup{};
    startup.cb = sizeof(startup);
    PROCESS_INFORMATION process{};
    if (!CreateProcessW(runner.c_str(), mutable_command.data(), nullptr, nullptr, FALSE, CREATE_NO_WINDOW, nullptr, game_dir.c_str(),
                        &startup, &process)) {
        MessageBoxW(nullptr, L"Could not start the native game runner.", L"Ape Escape: Pumped & Primed", MB_OK | MB_ICONERROR);
        return 1;
    }
    WaitForSingleObject(process.hProcess, INFINITE);
    DWORD exit_code = 0;
    GetExitCodeProcess(process.hProcess, &exit_code);
    CloseHandle(process.hThread);
    CloseHandle(process.hProcess);
    return static_cast<int>(exit_code);
}
