#import <AppKit/AppKit.h>

#include <cerrno>
#include <cstdio>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <spawn.h>
#include <string>
#include <sys/wait.h>
#include <unistd.h>
#include <vector>

extern char **environ;

static std::string env_str(const char *name) {
    const char *v = std::getenv(name);
    return v ? v : "";
}

int main(int argc, char **argv) {
    @autoreleasepool {
        std::string iso_arg, data_arg;
        bool widescreen = true, dry_run = false;
        for (int i = 1; i < argc; ++i) {
            const std::string a = argv[i];
            if (a == "--iso" && i + 1 < argc) iso_arg = argv[++i];
            else if (a == "--data" && i + 1 < argc) data_arg = argv[++i];
            else if (a == "--no-widescreen") widescreen = false;
            else if (a == "--dry-run") dry_run = true;
            else if (a == "--help" || a == "-h") {
                std::printf("usage: ApeEscapePumpedAndPrimed [--iso FILE.iso] [--data DIR] [--no-widescreen] [--dry-run]\n");
                return 0;
            }
        }

        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        [NSApp activateIgnoringOtherApps:YES];

        const std::filesystem::path self = std::filesystem::absolute(argv[0]);
        const std::filesystem::path game_dir = self.parent_path().parent_path() / "Resources" / "Game";
        const std::filesystem::path runner = game_dir / "ps2run";
        const std::filesystem::path elf = game_dir / "SLUS_210.96";

        std::filesystem::path data;
        if (!data_arg.empty()) data = std::filesystem::absolute(data_arg);
        else if (!env_str("RECOMPLAUNCHER_DATA").empty()) data = std::filesystem::absolute(env_str("RECOMPLAUNCHER_DATA"));
        else {
            const char *home = std::getenv("HOME");
            if (!home) return 2;
            data = std::filesystem::path(home) / "Library" / "Application Support" / "Ape Escape Pumped and Primed Recomp";
        }
        std::error_code ec;
        std::filesystem::create_directories(data / "game", ec);
        std::filesystem::create_directories(data / "textures", ec);
        std::filesystem::create_directories(data / "states", ec);
        std::filesystem::create_directories(data / "logs", ec);

        std::filesystem::path iso;
        if (!iso_arg.empty()) iso = std::filesystem::absolute(iso_arg);
        else {
            std::ifstream in(data / "iso_path.txt");
            std::string line;
            if (in && std::getline(in, line) && !line.empty()) {
                std::filesystem::path saved(line);
                if (std::filesystem::is_regular_file(saved, ec)) iso = saved;
            }
        }
        if (iso.empty()) {
            NSOpenPanel *panel = [NSOpenPanel openPanel];
            panel.canChooseFiles = YES;
            panel.canChooseDirectories = NO;
            panel.allowsMultipleSelection = NO;
            panel.title = @"Choose your Pumped & Primed disc image";
            panel.message = @"Select an ISO image made from your own PlayStation 2 disc dump (USA, SLUS-21096).";
            panel.prompt = @"Play";
            panel.allowedFileTypes = @[@"iso"];
            if ([panel runModal] != NSModalResponseOK || panel.URL == nil) return 0;
            iso = std::filesystem::absolute(panel.URL.path.UTF8String);
        }
        if (!dry_run && !std::filesystem::is_regular_file(iso, ec)) {
            NSAlert *alert = [[NSAlert alloc] init];
            alert.messageText = @"Ape Escape: Pumped & Primed Recomp";
            alert.informativeText = @"The disc image was not found. Pick it again.";
            [alert runModal];
            return 1;
        }
        {
            std::ofstream out(data / "iso_path.txt");
            out << iso.string() << "\n";
        }
        if (!std::filesystem::is_regular_file(runner, ec)) {
            NSAlert *alert = [[NSAlert alloc] init];
            alert.messageText = @"Ape Escape: Pumped & Primed Recomp";
            alert.informativeText = @"The game runner is missing from this app. Build it with scripts/build-local.sh or download a full release.";
            [alert runModal];
            return 1;
        }

        const bool big_picture = env_str("RECOMPLAUNCHER_MODE") == "bigpicture";
        std::vector<std::string> args = {runner.string(), elf.string(), "--disc", iso.string(),
                                         big_picture ? "--fullscreen" : "--window"};
        if (widescreen) args.push_back("--widescreen");
        args.insert(args.end(), {"--game-dir", (data / "game").string(), "--quick-dir", data.string(), "--memcard",
                                 (data / "memorycard.ps2").string()});
        if (dry_run) {
            for (std::size_t i = 0; i < args.size(); ++i) std::printf("%s%s", i ? " " : "", args[i].c_str());
            std::printf("\n");
            return 0;
        }

        setenv("PS2_TEX_OVERRIDES", (data / "textures").c_str(), 0);
        setenv("PS2_TEX_HOT_RELOAD", "1", 0);
        setenv("PS2_WINDOW_TITLE", "Ape Escape: Pumped & Primed", 0);

        std::vector<char *> raw;
        raw.reserve(args.size() + 1);
        for (auto &arg : args) raw.push_back(arg.data());
        raw.push_back(nullptr);

        pid_t child = 0;
        const int spawn_result = posix_spawn(&child, runner.c_str(), nullptr, nullptr, raw.data(), environ);
        if (spawn_result != 0) {
            NSAlert *alert = [[NSAlert alloc] init];
            alert.messageText = @"Ape Escape: Pumped & Primed Recomp";
            alert.informativeText = [NSString stringWithFormat:@"Could not start the game runner (error %d).", spawn_result];
            [alert runModal];
            return 1;
        }
        int status = 0;
        while (waitpid(child, &status, 0) < 0) {
            if (errno == EINTR) continue;
            return 1;
        }
        if (WIFEXITED(status)) return WEXITSTATUS(status);
        return 1;
    }
}
