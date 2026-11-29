// The Remake's release files, as its packaging names them (mw1/tools/package) and its update asks for them: from 1.2.1
// Mech1-Remake-v{version}-*, {version} the tag's X.Y.Z (re-setup-kit's release_file_name). Released copies ask for the
// old MW1-Remake-{tag}-* names, which every release still carries as byte copies (tools/package/old_names.txt).
#pragma once

namespace mw1 {

struct ReleaseFiles {
  const char *setup, *zip, *mac, *linux_appimage;
};
inline constexpr ReleaseFiles kReleaseFiles = {"Mech1-Remake-Setup-v{version}.exe", "Mech1-Remake-v{version}-win64.zip",
                                               "Mech1-Remake-v{version}-mac.dmg", "Mech1-Remake-v{version}-x86_64.AppImage"};

}  // namespace mw1
