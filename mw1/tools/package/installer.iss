; MechWarrior 1 Remake's Windows installer for players: Inno Setup (jrsoftware.org, free), built by
; mw1\tools\package\package.cmd from the package folder it has just zipped, so the Setup and the zip hold the same
; files:
;   iscc /DAppVersion=<mw1-vX.Y.Z> /DFileVersion=<vX.Y.Z> /DDist=<the package folder> /O<out dir> mw1\tools\package\installer.iss
; Out: Mech1-Remake-Setup-<vX.Y.Z>.exe, beside Mech1-Remake-<vX.Y.Z>-win64.zip (the zip stays: the launcher
; installs MW1 from it, never from the Setup). Releases before 1.2.1 were MW1-Remake-Setup-<mw1-vX.Y.Z>.exe, the name
; released copies' updates ask for: a byte copy under it rides on every release (tools/package/old_names.txt).
; It installs to Program Files\MechWarrior 1 Remake with a Start-menu shortcut (a desktop one ticked by default) and
; an uninstaller. Its own AppId, folder, shortcut names and uninstall entry, none shared with MechWarrior 3
; Rebuild's or Pirate's Moon Rebuild's installers, so the three install, upgrade and uninstall apart. The game writes
; in its folder only install\ (MechWarrior (1989)'s files, from 1.2.1: the Remake's game folder L, kit DESIGN.md,
; Where a game lives); the player's settings, saves and the paths to the games live in
; %APPDATA%\BattleTech\MechWarrior 1 Remake (MicroProse's before 1.1.0), which the uninstaller leaves alone. No file of any game is in the
; installer. PM's own tools\windows\installer.iss is left as it is, so merges from mech3-pm-re never meet this file.

#ifndef AppVersion
  #define AppVersion "dev"
#endif
#ifndef FileVersion
  #define FileVersion AppVersion
#endif
#ifndef Dist
  #error Give /DDist=<the package folder> (package.cmd does).
#endif

[Setup]
; The same AppId every version: a new installer upgrades the old install in place. MW1's own (MW3's and PM's are
; their installers' own).
AppId={{C33F5AC5-1EFA-4952-81EA-A76A9A48AF28}
AppName=MechWarrior 1 Remake
AppVersion={#AppVersion}
AppVerName=MechWarrior 1 Remake {#AppVersion}
AppPublisher=MechWarrior 1 Remake (a fan project)
AppComments=A fan remake of MechWarrior (1989) on the MechWarrior 3 rebuild's engine; it needs your own copies of MechWarrior, MechWarrior 3 and Pirate's Moon.
DefaultDirName={autopf}\MechWarrior 1 Remake
; The folder page every time, an upgrade's too (the default hides it there), offering the folder already installed
; to.
DisableDirPage=no
DefaultGroupName=MechWarrior 1 Remake
DisableProgramGroupPage=yes
; Program Files needs administrator rights; a player without them can pick "only for me" (the user's own Programs
; folder) in the first dialog.
PrivilegesRequired=admin
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
SetupIconFile=mw1.ico
UninstallDisplayIcon={app}\mw1.exe
UninstallDisplayName=MechWarrior 1 Remake
OutputBaseFilename=Mech1-Remake-Setup-{#FileVersion}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
#if FileExists(AddBackslash(Dist) + "LICENSE.txt")
LicenseFile={#Dist}\LICENSE.txt
#endif

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Dirs]
; MechWarrior (1989)'s files, which every user's start copies or downloads into it: for all users every user may
; write it (the game loads no code from it). Uninstall removes it only when empty: the files the game put there keep
; it (docs/upgrade-audit.md, 2).
Name: "{app}\install"; Permissions: users-modify; Check: IsAdminInstallMode

[Files]
Source: "{#Dist}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\MechWarrior 1 Remake"; Filename: "{app}\mw1.exe"; WorkingDir: "{app}"
Name: "{autoprograms}\MechWarrior 1 Remake - Read me"; Filename: "{app}\README.txt"
Name: "{autodesktop}\MechWarrior 1 Remake"; Filename: "{app}\mw1.exe"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\mw1.exe"; Description: "{cm:LaunchProgram,MechWarrior 1 Remake}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
; Only what the installer put in {app} (its install\ only when empty); %APPDATA%\BattleTech\MechWarrior 1 Remake stays.
Type: dirifempty; Name: "{app}"

[Messages]
UninstalledAll=%1 was removed from your computer.%n%nYour settings and saved games, and where your games are installed, are kept in %APPDATA%\BattleTech\MechWarrior 1 Remake. Delete that folder to remove them too.

[Code]
{ From mech3-re's tools/windows/installer.iss (the shared pieces, 2026-11-28), as it is. }
{ One copy per AppId: Inno reads only this run's own registry root (HKA), so a run the other way (for everyone when it
  is installed for just this user, or the reverse) would install a second copy with a second Apps entry. Refused with
  plain words (a box, unless silent; always logged) while that copy's folder is there. True: refused, stop. }
function RefuseOtherScope(const Game, KeyName: String): Boolean;
var
  Key, Dir, Now_, Then_: String;
  Found: Boolean;
begin
  Result := False;
  Key := 'Software\Microsoft\Windows\CurrentVersion\Uninstall\' + KeyName;
  if IsAdminInstallMode then
    Found := RegQueryStringValue(HKCU, Key, 'Inno Setup: App Path', Dir)
  else begin
    Found := IsWin64 and RegQueryStringValue(HKLM64, Key, 'Inno Setup: App Path', Dir);
    if not Found then Found := RegQueryStringValue(HKLM32, Key, 'Inno Setup: App Path', Dir);
  end;
  if not Found or (Dir = '') then exit;
  Dir := RemoveBackslashUnlessRoot(Dir);
  if IsAdminInstallMode then begin
    Then_ := 'just you';
    Now_ := 'everyone on this computer';
  end else begin
    Then_ := 'everyone on this computer';
    Now_ := 'just you';
  end;
  if not DirExists(Dir) then begin
    Log(Game + ' Setup: a registration for ' + Then_ + ' names ' + Dir + ', which is not there: not a copy, installed for ' + Now_);
    exit;
  end;
  Log(Game + ' Setup: already installed for ' + Then_ + ' in ' + Dir + ': this run for ' + Now_ + ' refused');
  if not WizardSilent then
    MsgBox(Game + ' is already installed for ' + Then_ + ', in ' + Dir + '.' + #13#10#13#10 +
           'Uninstall it first (Settings, Apps), or run this Setup again and install it for ' + Then_ + '.', mbError, MB_OK);
  Result := True;
end;

function InitializeSetup(): Boolean;
begin
  Result := not RefuseOtherScope('MechWarrior 1 Remake', '{C33F5AC5-1EFA-4952-81EA-A76A9A48AF28}_is1');
end;

// The game folder's mark (the kit's game_location, key mw1), as MechWarrior 3's Setup writes its own (2026-11-29): in an
// install for everyone the Setup's folder is the administrators', so a player's first start could not write it there,
// only log "game folder not marked" at every start. (// comments here: a { } comment ends at the first brace.)
const
  GameKey = 'mw1';
  Mark = 'rebuild-game-folder.txt';
  MarkWords = '# A game''s folder, made by a rebuild''s launcher or the game''s setup: its program and its game files.';

function MarkFolder(const Dir: String): Boolean;
var
  Lines: TArrayOfString;
begin
  SetArrayLength(Lines, 2);
  Lines[0] := MarkWords;
  Lines[1] := 'game=' + GameKey;
  Result := SaveStringsToUTF8FileWithoutBOM(AddBackslash(Dir) + Mark, Lines, False);
end;

// What a stopped unpack or copy of a Remake before 1.2.2 left beside install\ (install.unpacking, install.copying, in
// {app} where a player cannot remove it): cleared when it holds the mark those runs wrote first, else left (2026-11-29).
procedure ClearOldStage(const Dir: String);
begin
  if not DirExists(Dir) then exit;
  if not FileExists(AddBackslash(Dir) + 'mw3-launcher-unpacked.txt') then begin
    Log('MechWarrior 1 Remake Setup: ' + Dir + ' has no mark of ours: left');
    exit;
  end;
  if DelTree(Dir, True, True, True) then Log('MechWarrior 1 Remake Setup: an earlier stopped copy removed: ' + Dir)
  else Log('MechWarrior 1 Remake Setup: an earlier stopped copy could not be removed: ' + Dir);
end;

procedure ClearOldStages(const App: String);
begin
  ClearOldStage(AddBackslash(App) + 'install.unpacking');
  ClearOldStage(AddBackslash(App) + 'install.copying');
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  App: String;
begin
  if CurStep <> ssPostInstall then exit;
  App := RemoveBackslash(ExpandConstant('{app}'));
  if not FileExists(AddBackslash(App) + 'mw1.exe') then begin
    Log('MechWarrior 1 Remake Setup: no mw1.exe in ' + App + ': the game folder not marked');
    exit;
  end;
  if MarkFolder(App) then Log('MechWarrior 1 Remake Setup: the game folder marked: ' + App)
  else Log('MechWarrior 1 Remake Setup: the game folder could not be marked: ' + App);
  ClearOldStages(App);
end;

// The folder left with only its mark: removed with it. Anything else there (the game files in install\): the folder
// and its mark stay, still this game's.
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  App: String;
begin
  if CurUninstallStep <> usPostUninstall then exit;
  App := RemoveBackslash(ExpandConstant('{app}'));
  if not DirExists(App) or not FileExists(AddBackslash(App) + Mark) then exit;
  ClearOldStages(App);
  if not DeleteFile(AddBackslash(App) + Mark) then exit;
  if RemoveDir(App) then exit;
  MarkFolder(App);
end;
