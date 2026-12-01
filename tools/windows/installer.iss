; The Windows installer for players (docs/windows.md, Packaging): Inno Setup
; (jrsoftware.org, free), built by tools\windows\package.cmd from the
; package folder it has just made:
;   iscc /DAppVersion=<git describe> /DDist=<the package folder> /O<out dir> tools\windows\installer.iss
; It installs into the family folder (the kit's DESIGN.md, Where a game lives; 2026-11-29, as MechWarrior 3 alone):
; <family root>\Pirate's Moon, by default %LOCALAPPDATA%\Programs\BattleTech\Pirate's Moon (only for me) or
; %ProgramFiles%\BattleTech\Pirate's Moon (all users), with a Start-menu shortcut (a desktop one ticked by default) and
; an uninstaller; the game files it copies go in that folder's install\, its converted movies and a disc's music
; beside them. Releases before pm-v1.4.3 installed to Program Files\Pirate's Moon Rebuild: [Code] moves that copy.
; The player's settings, pilots and saves live in %APPDATA%\BattleTech\Pirate's Moon, which the uninstaller leaves
; alone. No file of the original game is in the installer.

#ifndef AppVersion
  #define AppVersion "dev"
#endif
#ifndef Dist
  #error Give /DDist=<the package folder> (package.cmd does).
#endif
#ifndef FileVersion
  ; the file name's version: the tag without its pm- (package.cmd's /DFileVersion; 2026-11-28, Mech3-PM-Setup-v1.4.3.exe)
  #define FileVersion AppVersion
#endif

; The AppId (without braces): /DPmAppId= replaces it only for the Windows install checks, so a check never touches a
; player's own registration.
#ifndef PmAppId
  #define PmAppId "797310CA-3FB8-4FBB-8D21-47E588714765"
#endif
; Inno's AppId spells a leading { as {{; the registration's key name ([Code]).
#define PmAppIdSetting "{{" + PmAppId + "}"
#define PmKeyName "{" + PmAppId + "}_is1"

[Setup]
; The same AppId every version: a new installer upgrades the old install, in place or into the family folder ([Code]).
AppId={#PmAppIdSetting}
AppName=Pirate's Moon Rebuild
AppVersion={#AppVersion}
AppVerName=Pirate's Moon Rebuild {#AppVersion}
AppPublisher=Pirate's Moon Rebuild (a fan project)
AppComments=A rebuild of MechWarrior 3: Pirate's Moon's program; it needs your own copy of the game.
DefaultDirName={code:PmDir}
; The folder [Code] gives, never Inno's own memory of the last one: an old default moves (PmDir).
UsePreviousAppDir=no
; The folder page every time, an upgrade's too (the default hides it there),
; offering the folder already installed to.
DisableDirPage=no
DefaultGroupName=Pirate's Moon Rebuild
DisableProgramGroupPage=yes
; Only for me by default (the user's own Programs folder), all users an option; an install keeps its own mode
; (UsePreviousPrivileges: every release before pm-v1.4.3 was for all users by default), and a run the other way while
; installed one way is refused (RefuseOtherScope).
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog commandline
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
SetupIconFile=mw3.ico
UninstallDisplayIcon={app}\mw3pm.exe
UninstallDisplayName=Pirate's Moon Rebuild
OutputBaseFilename=Mech3-PM-Setup-{#FileVersion}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
#if FileExists(AddBackslash(Dist) + "LICENSE.txt")
LicenseFile={#Dist}\LICENSE.txt
#endif

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
; Never portable: the zip's portable.txt (and any user-data) stays out of the Setup (rekit/portable.h).
Source: "{#Dist}\*"; DestDir: "{app}"; Excludes: "\portable.txt,\user-data"; Flags: ignoreversion recursesubdirs createallsubdirs
; The files earlier Setups installed, by name and sum, for an old install with no record ([Code], ClearOldInstall).
Source: "..\package\known-files.txt"; DestDir: "{tmp}"; Flags: dontcopy

[Dirs]
; The game files' folder, the converted movies and a disc's music (media_dir): for all users every user's start writes
; them, so every user may (the game loads no code from them; docs/upgrade-audit.md). Uninstall removes each only when
; empty: what the game wrote there keeps it, and an empty one is not left behind.
Name: "{app}\install"; Permissions: users-modify; Check: IsAdminInstallMode
Name: "{app}\video"; Permissions: users-modify; Check: IsAdminInstallMode
Name: "{app}\music"; Permissions: users-modify; Check: IsAdminInstallMode

[Icons]
; The launcher is the shortcut, named for the game; mw3.exe is installed
; and starts alone too, but has no shortcut (2026-11-02; launcher.md).
Name: "{autoprograms}\Pirate's Moon"; Filename: "{app}\mw3pm.exe"; WorkingDir: "{app}"
Name: "{autoprograms}\Pirate's Moon Rebuild - Read me"; Filename: "{app}\README.txt"
Name: "{autodesktop}\Pirate's Moon"; Filename: "{app}\mw3pm.exe"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\mw3pm.exe"; Description: "{cm:LaunchProgram,Pirate's Moon}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
; Only what the installer put in {app} (install\, video\ and music\ only when empty); %APPDATA%\BattleTech\Pirate's
; Moon stays.
Type: dirifempty; Name: "{app}"

[Messages]
UninstalledAll=%1 was removed from your computer.%n%nYour settings, pilots and saved games are kept in %APPDATA%\BattleTech\Pirate's Moon, and the game files copied from your disc or download in the install folder beside where the game was. Delete those folders to remove them too.

[Code]
// The family folder (the kit's DESIGN.md, Where a game lives; 2026-11-29, MechWarrior 3 alone's [Code] for Pirate's
// Moon). Every release before pm-v1.4.3 installed to Program Files\Pirate's Moon Rebuild (or the user's Programs
// folder's, only for me), under this same AppId. One copy and one registration stay:
// - run silently with no /DIR (an earlier kit's in-game update, which restarts the old path): installed in place;
// - in a folder the player picked: installed in place;
// - in the old default, run by the player or by an update's /DIR into the family folder: that copy's own uninstaller
//   runs first (its files only; its folder goes only when empty, and earlier releases wrote nothing else there), then
//   this one installs into the family folder, its shortcuts made again and taskbar pins to the old program pointed
//   here. Those releases carry no list of their files (rebuild-files.sha256 from pm-v1.4.3), so their uninstaller is
//   the one sure way; a copy with a list and no uninstaller is cleaned by the list instead, file by sum (ClearOldInstall).
const
  OldDefaultName = 'Pirate''s Moon Rebuild';
  GameName = 'Pirate''s Moon';
  GameKey = 'pm';
  Program_ = 'mw3pm.exe';
  Mark = 'rebuild-game-folder.txt';
  MarkWords = '# A game''s folder, made by a rebuild''s launcher or the game''s setup: its program and its game files.';
  RootRecord = '{userappdata}\BattleTech\battletech-root.txt';
var
  OwnPrev: String;      { the earlier copy's folder (its mode is this run's: UsePreviousPrivileges) }
  OldGone: Boolean;     { the earlier copy in its old default was removed by its uninstaller before this install }
  Installed: Boolean;   { this install's files are in (ssPostInstall) }
  Notes: String;

procedure Say(const S: String);
begin
  Log('Pirate''s Moon Setup: ' + S);
end;

procedure Note(const S: String);
begin
  Say(S);
  if Notes <> '' then Notes := Notes + #13#10#13#10;
  Notes := Notes + S;
end;

{ --- Two self-contained pieces every game's Setup shares (2026-11-28: the same in MW3, PM, MW1 Rebuild, Inception,
  Revenge); copy them as they are. --- }

{ A UTF-8 file's text (the kit writes its records UTF-8 without a BOM). LoadStringFromFile hands over the bytes as an
  AnsiString, and UTF8Decode took them through the ANSI code page first, so every letter outside it became "?". Here
  Windows decodes the bytes themselves. False (Text '') when the file can't be read or isn't UTF-8; a BOM is dropped. }
function MultiByteToWideChar(CodePage, Flags: Cardinal; const Src: AnsiString; SrcLen: Integer; Dst: String; DstLen: Integer): Integer;
  external 'MultiByteToWideChar@kernel32.dll stdcall';

function ReadUtf8File(const Path: String; var Text: String): Boolean;
var
  Raw: AnsiString;
  N: Integer;
begin
  Text := '';
  Result := False;
  if not LoadStringFromFile(Path, Raw) then exit;
  if Length(Raw) = 0 then begin
    Result := True;
    exit;
  end;
  N := MultiByteToWideChar(65001, 8, Raw, Length(Raw), Text, 0);  { CP_UTF8, MB_ERR_INVALID_CHARS }
  if N <= 0 then exit;
  SetLength(Text, N);
  if MultiByteToWideChar(65001, 8, Raw, Length(Raw), Text, N) <> N then begin
    Text := '';
    exit;
  end;
  if Ord(Text[1]) = $FEFF then Delete(Text, 1, 1);
  Result := True;
end;

{ S without spaces, tabs and line ends at either end, by index: Inno's Trim takes text through the ANSI code page, so a
  path's letters outside it became '?' (bt dev 2, case 3c). Use it, never Trim, on anything that can hold a path. }
function TrimText(const S: String): String;
var
  A, B: Integer;
begin
  A := 1;
  B := Length(S);
  while (A <= B) and ((S[A] = ' ') or (S[A] = #9) or (S[A] = #13) or (S[A] = #10)) do A := A + 1;
  while (B >= A) and ((S[B] = ' ') or (S[B] = #9) or (S[B] = #13) or (S[B] = #10)) do B := B - 1;
  Result := Copy(S, A, B - A + 1);
end;

{ Whether Dir is a whole folder path Windows takes: a drive's (X:\...) or a share's (\\server\share...), no control
  character and none of < > " | ? *, and no colon past the drive's. }
function UsableFolderPath(const Dir: String): Boolean;
var
  I: Integer;
  C: Char;
begin
  Result := False;
  if Length(Dir) < 3 then exit;
  { Each character compared as itself: Pos(C, '...') takes a Char through the ANSI code page, so a letter outside it
    (日, Cyrillic on a Western one) became '?' and matched (bt dev 2, case 3c). }
  C := Dir[1];
  if not (((Copy(Dir, 2, 2) = ':\') and (((Ord(C) >= Ord('A')) and (Ord(C) <= Ord('Z'))) or ((Ord(C) >= Ord('a')) and (Ord(C) <= Ord('z'))))) or
          (Copy(Dir, 1, 2) = '\\')) then exit;
  for I := 1 to Length(Dir) do begin
    C := Dir[I];
    if (Ord(C) < 32) or (C = '<') or (C = '>') or (C = '"') or (C = '|') or (C = '?') or (C = '*') or ((C = ':') and (I <> 2)) then exit;
  end;
  Result := True;
end;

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

{ --- end of the shared pieces --- }

{ An earlier Setup's default folder: Pirate's Moon Rebuild under Program Files, Program Files (x86) or the user's
  Programs folder (the kit's UpdateSource::old_defaults reads the same three). }
function IsOldDefault(const Dir: String): Boolean;
var
  Up: String;
begin
  Up := ExtractFileDir(Dir);
  Result := (Dir <> '') and (CompareText(ExtractFileName(Dir), OldDefaultName) = 0) and
            ((CompareText(Up, ExpandConstant('{commonpf64}')) = 0) or (CompareText(Up, ExpandConstant('{commonpf32}')) = 0) or
             (CompareText(Up, ExpandConstant('{userpf}')) = 0));
end;

function InitializeSetup(): Boolean;
begin
  Result := not RefuseOtherScope(GameName, '{#PmKeyName}');
  if not Result then exit;
  if not RegQueryStringValue(HKA, 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{#PmKeyName}', 'Inno Setup: App Path', OwnPrev) then
    OwnPrev := '';
  OwnPrev := RemoveBackslashUnlessRoot(OwnPrev);
  if OwnPrev <> '' then Say('the earlier copy''s folder: ' + OwnPrev) else Say('no earlier copy');
end;

{ The recorded family folder, or '' (none, unreadable, or the other install mode's: an only-for-me install never
  defaults into an all-users folder, nor an all-users one into a user's). }
function RecordedRoot(): String;
var
  Text: String;
  Lines: TStringList;
  I: Integer;
  Root, Scope: String;
begin
  Result := '';
  if not FileExists(ExpandConstant(RootRecord)) then exit;
  if not ReadUtf8File(ExpandConstant(RootRecord), Text) then begin
    Say('the family folder record ' + ExpandConstant(RootRecord) + ' could not be read as UTF-8 text: the default folder is used');
    exit;
  end;
  Lines := TStringList.Create;
  try
    Lines.Text := Text;
    for I := 0 to Lines.Count - 1 do begin
      if Pos('root=', Lines[I]) = 1 then Root := TrimText(Copy(Lines[I], 6, MaxInt));
      if Pos('scope=', Lines[I]) = 1 then Scope := TrimText(Copy(Lines[I], 7, MaxInt));
    end;
  finally
    Lines.Free;
  end;
  if Root = '' then exit;
  if not UsableFolderPath(Root) then begin
    Say('the recorded family folder "' + Root + '" is not a folder Windows takes: the default folder is used');
    exit;
  end;
  if ((Scope = 'all') and not IsAdminInstallMode) or ((Scope = 'user') and IsAdminInstallMode) then begin
    Say('the recorded family folder ' + Root + ' is for ' + Scope + ' users: not this install mode''s');
    exit;
  end;
  Result := RemoveBackslash(Root);
end;

function PmDir(Param: String): String;
var
  Root: String;
begin
  if (OwnPrev <> '') and (WizardSilent or not IsOldDefault(OwnPrev)) then begin
    Result := OwnPrev;
    if WizardSilent and IsOldDefault(OwnPrev) then Say('run silently over the earlier copy: installed in place, ' + OwnPrev);
    exit;
  end;
  Root := RecordedRoot();
  if Root = '' then Root := ExpandConstant('{autopf}\BattleTech') else Say('the recorded family folder: ' + Root);
  Result := AddBackslash(Root) + GameName;
  if OwnPrev <> '' then Say('the earlier copy is in its old default, ' + OwnPrev + ': it moves to ' + Result);
end;

function MarkedForUs(const Dir: String): Boolean;
var
  Lines: TArrayOfString;
  I: Integer;
begin
  Result := False;
  if not LoadStringsFromFile(AddBackslash(Dir) + Mark, Lines) then exit;
  for I := 0 to GetArrayLength(Lines) - 1 do
    if TrimText(Lines[I]) = 'game=' + GameKey then Result := True;
end;

{ Dir holds nothing but our mark (no file or folder besides it). }
function OnlyMarkLeft(const Dir: String): Boolean;
var
  F: TFindRec;
begin
  Result := True;
  if FindFirst(AddBackslash(Dir) + '*', F) then
    try
      repeat
        if (F.Name <> '.') and (F.Name <> '..') and (CompareText(F.Name, Mark) <> 0) then begin
          Result := False;
          break;
        end;
      until not FindNext(F);
    finally
      FindClose(F);
    end;
end;

function HoldsAnything(const Dir: String): Boolean;
var
  F: TFindRec;
begin
  Result := False;
  if not FindFirst(AddBackslash(Dir) + '*', F) then exit;
  try
    repeat
      if (F.Name <> '.') and (F.Name <> '..') then Result := True;
    until Result or not FindNext(F);
  finally
    FindClose(F);
  end;
end;

{ Never into a folder holding someone else's files: the original game's own folder may be called Pirate's Moon. }
function NextButtonClick(CurPageID: Integer): Boolean;
var
  Dir: String;
begin
  Result := True;
  if CurPageID <> wpSelectDir then exit;
  Dir := RemoveBackslashUnlessRoot(WizardDirValue());
  if (CompareText(Dir, OwnPrev) = 0) or MarkedForUs(Dir) or not HoldsAnything(Dir) then exit;
  { Logged, and a box a silent run (/SUPPRESSMSGBOXES) answers itself: a plain MsgBox waited for ever under /VERYSILENT
    with /DIR at such a folder (bt dev 2, case 7a). Result False ends that run with an error. }
  Say('refused: ' + Dir + ' already holds files that are not this game''s');
  SuppressibleMsgBox(Dir + ' already holds files that are not this game''s (perhaps the original Pirate''s Moon). Pick another folder, or an empty one; ' +
                     ExpandConstant('{autopf}\BattleTech\') + GameName + ' is the usual one.', mbError, MB_OK, IDOK);
  Result := False;
end;

{ Moving out of the old default: the earlier copy's own uninstaller first (after it, the same AppId registers here). }
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Un: String;
  Code, I: Integer;
begin
  Result := '';
  OldGone := False;
  if (OwnPrev = '') or not IsOldDefault(OwnPrev) or (CompareText(RemoveBackslashUnlessRoot(WizardDirValue()), OwnPrev) = 0) then exit;
  Un := AddBackslash(OwnPrev) + 'unins000.exe';
  if not FileExists(Un) then begin
    Say('the earlier copy in ' + OwnPrev + ' has no uninstaller: its files are removed by its list after this install');
    exit;
  end;
  Say('removing the earlier copy from its old default: ' + Un);
  Exec(Un, '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART', '', SW_HIDE, ewWaitUntilTerminated, Code);
  { Inno's uninstaller goes on from a copy of itself: waited for until its registration and unins000.exe are gone. }
  for I := 1 to 240 do begin
    if not RegKeyExists(HKA, 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{#PmKeyName}') and not FileExists(Un) then break;
    Sleep(250);
  end;
  if RegKeyExists(HKA, 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{#PmKeyName}') then begin
    Result := 'The earlier Pirate''s Moon Rebuild in ' + OwnPrev + ' could not be removed. Uninstall it in Settings, Apps, then run this Setup again.';
    exit;
  end;
  Sleep(1000);
  OldGone := True;
  if DirExists(OwnPrev) then Say(OwnPrev + ' still holds files that were not the program''s: left there')
  else Say('the earlier copy was removed; ' + OwnPrev + ' is gone');
end;

{ A shortcut pointed elsewhere only when it goes exactly to From. }
procedure Repoint(const Lnk, From, To_: String);
var
  Shell, S: Variant;
begin
  if not FileExists(Lnk) then exit;
  try
    Shell := CreateOleObject('WScript.Shell');
    S := Shell.CreateShortcut(Lnk);
    if CompareText(S.TargetPath, From) <> 0 then exit;
    S.TargetPath := To_;
    S.WorkingDirectory := ExtractFileDir(To_);
    S.Save;
    Say('shortcut ' + Lnk + ' now goes to ' + To_);
  except
    Say('shortcut ' + Lnk + ' could not be changed: ' + GetExceptionMessage);
  end;
end;

procedure RepointPins(const From, To_: String);
var
  Dir: String;
  F: TFindRec;
begin
  Dir := ExpandConstant('{userappdata}\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar');
  if FindFirst(Dir + '\*.lnk', F) then begin
    try
      repeat
        Repoint(Dir + '\' + F.Name, From, To_);
      until not FindNext(F);
    finally
      FindClose(F);
    end;
  end;
end;

{ A segment Windows reads as the folder itself or its parent: made only of dots, spaces and tabs (".", "..", "...",
  ". .", "..<tab>": Win32 drops a segment's trailing dots and spaces), or empty. }
function DotsOnly(const Part: String): Boolean;
var
  I: Integer;
begin
  Result := True;
  for I := 1 to Length(Part) do
    if (Part[I] <> '.') and (Part[I] <> ' ') and (Part[I] <> #9) then Result := False;
end;

{ A path from rebuild-files.sha256 that stays inside its folder: relative ('/' made '\'), no drive, UNC or leading
  separator, no ':' anywhere (a drive or an alternate stream), no segment of dots alone (DotsOnly). The list is in a folder others may have
  written (an all-users copy), so a crafted line never reaches outside it; a refused one is logged as skipped. }
function SafeRel(var Rel: String): Boolean;
var
  Rest, Part: String;
  I: Integer;
begin
  StringChangeEx(Rel, '/', '\', True);
  Result := (Rel <> '') and (Rel[1] <> '\') and (Pos(':', Rel) = 0);
  Rest := Rel + '\';
  while Result and (Rest <> '') do begin
    I := Pos('\', Rest);
    Part := Copy(Rest, 1, I - 1);
    Rest := Copy(Rest, I + 1, MaxInt);
    if DotsOnly(Part) then Result := False;
  end;
  if not Result then Say('skipped a line of rebuild-files.sha256 that leaves its folder: ' + Rel);
end;

// Old installs no uninstaller points to (re-setup-kit docs/plan-old-installs.md; the kit's clear_old_installs at the
// game's start is the same rule). A folder is cleared only when it is not this install's, not a registered
// InstallLocation of its AppId, a real folder (never a link or junction), and holds Inno's unins000.dat or .exe: a
// zip copy, our mark alone or the player's folder never qualifies. Only what we shipped there goes, each file only while
// its SHA-256 is the one we shipped: the lines of its rebuild-files.sha256, else (a Setup from before the record, MW3
// before pm-v1.4.0) the known-files table (tools/package/known-files.txt: every name and sum any earlier zip held). Never a
// file in install\, music\ or video\ (the player's game files, rips and movies). A changed or unknown file stays and is
// said on the finish page; a folder cleared whole is said in the log only.
function IsLinkOrJunction(const Dir: String): Boolean;
var
  F: TFindRec;
begin
  Result := True;
  if not FindFirst(RemoveBackslash(Dir), F) then exit;
  try
    Result := (F.Attributes and $400) <> 0;  // FILE_ATTRIBUTE_REPARSE_POINT
  finally
    FindClose(F);
  end;
end;

function IsRegisteredAt(const Dir, KeyName: String): Boolean;
var
  Key, Loc: String;
begin
  Key := 'Software\Microsoft\Windows\CurrentVersion\Uninstall\' + KeyName;
  Result := False;
  if RegQueryStringValue(HKCU, Key, 'InstallLocation', Loc) and (CompareText(RemoveBackslash(Loc), Dir) = 0) then Result := True;
  if RegQueryStringValue(HKLM32, Key, 'InstallLocation', Loc) and (CompareText(RemoveBackslash(Loc), Dir) = 0) then Result := True;
  if IsWin64 and RegQueryStringValue(HKLM64, Key, 'InstallLocation', Loc) and (CompareText(RemoveBackslash(Loc), Dir) = 0) then Result := True;
end;

// Where earlier Setups' folders are looked for: Program Files (64- and 32-bit) or the user's Programs ('pf64', 'pf32',
// 'userpf'). A Setup twin (a stand-in AppId) looks only under /DOldInstallsRoot=<scratch>\<kind>, and nowhere
// without it, so a check never touches a real install; '' is none.
function OldParent(const Kind: String): String;
begin
#if PmAppId == "797310CA-3FB8-4FBB-8D21-47E588714765"
  if Kind = 'pf64' then Result := ExpandConstant('{commonpf64}')
  else if Kind = 'pf32' then Result := ExpandConstant('{commonpf32}')
  else Result := ExpandConstant('{userpf}');
#else
  #ifdef OldInstallsRoot
  Result := '{#OldInstallsRoot}\' + Kind;
  #else
  Result := '';
  #endif
#endif
end;

// Proven: the folder this AppId's own registration named before this install (its Setup's, uninstaller or not).
function IsOldInstall(const Dir: String; Proven: Boolean): Boolean;
begin
  Result := DirExists(Dir) and (CompareText(Dir, RemoveBackslash(ExpandConstant('{app}'))) <> 0) and
            not IsRegisteredAt(Dir, '{#PmKeyName}') and
            not IsRegisteredAt(Dir, '{797310CA-3FB8-4FBB-8D21-47E588714765}_is1') and
            not IsLinkOrJunction(Dir) and
            (Proven or FileExists(AddBackslash(Dir) + 'unins000.dat') or FileExists(AddBackslash(Dir) + 'unins000.exe'));
end;

// install\, music\, video\: never followed.
function PlayersPart(const Rel: String): Boolean;
var
  First: String;
begin
  First := Rel;
  if Pos('\', First) > 0 then First := Copy(First, 1, Pos('\', First) - 1);
  Result := (CompareText(First, 'install') = 0) or (CompareText(First, 'music') = 0) or (CompareText(First, 'video') = 0);
end;

function SumOf(const Path: String): String;
begin
  Result := '';
  try
    Result := Lowercase(GetSHA256OfFile(Path));
  except
    Result := '';
  end;
end;

// Rel in Dir when its sum is Sum: 1 removed (then the folders it leaves empty), 2 ours but not removable (no rights),
// 0 not ours, not there, or reached through a link (never followed).
function RemoveIfOurs(const Dir, Rel, Sum: String): Integer;
var
  Path, Up: String;
begin
  Result := 0;
  Path := AddBackslash(Dir) + Rel;
  if not FileExists(Path) or IsLinkOrJunction(Path) then exit;
  Up := ExtractFileDir(Path);
  while Length(Up) > Length(Dir) do begin
    if IsLinkOrJunction(Up) then begin
      Say(Rel + ': reached through a link, not followed');
      exit;
    end;
    Up := ExtractFileDir(Up);
  end;
  if SumOf(Path) <> Lowercase(Sum) then exit;
  if not DeleteFile(Path) then begin
    Result := 2;
    exit;
  end;
  Result := 1;
  Up := ExtractFileDir(Path);
  while (Length(Up) > Length(Dir)) and RemoveDir(Up) do Up := ExtractFileDir(Up);
end;

procedure ClearOldInstall(const Dir: String; Proven: Boolean);
var
  Text, Rel, Sum, Kept: String;
  Lines, Done: TStringList;
  I, Gone, Stayed, Refused: Integer;
  ByTable: Boolean;
begin
  if not IsOldInstall(Dir, Proven) then exit;
  Gone := 0;
  Stayed := 0;
  Refused := 0;
  Kept := '';
  // A record there that can't be read (no rights, or not UTF-8): left, never taken for a record-less release.
  if FileExists(AddBackslash(Dir) + 'rebuild-files.sha256') and not ReadUtf8File(AddBackslash(Dir) + 'rebuild-files.sha256', Text) then begin
    Note('The earlier ' + GameName + ' folder ' + Dir + ' could not be read; it was left there.');
    exit;
  end;
  ByTable := not FileExists(AddBackslash(Dir) + 'rebuild-files.sha256');
  if ByTable then begin
    ExtractTemporaryFile('known-files.txt');
    if not ReadUtf8File(ExpandConstant('{tmp}\known-files.txt'), Text) then begin
      Say('the known-files table could not be read: ' + Dir + ' left there');
      exit;
    end;
  end else
    ReadUtf8File(AddBackslash(Dir) + 'rebuild-files.sha256', Text);
  Lines := TStringList.Create;
  Done := TStringList.Create;
  try
    Lines.Text := Text;
    for I := 0 to Lines.Count - 1 do begin
      if (Length(Lines[I]) < 67) or (Lines[I][1] = '#') then continue;
      Sum := Copy(Lines[I], 1, 64);
      Rel := TrimText(Copy(Lines[I], 66, MaxInt));  // "<64 hex>  <path>"
      if (Rel <> '') and (Rel[1] = '*') then Rel := Copy(Rel, 2, MaxInt);
      if (Rel = '') or not SafeRel(Rel) then continue;
      if PlayersPart(Rel) then begin
        Say(Rel + ': in the player''s folders, never removed');
        continue;
      end;
      if Done.IndexOf(Lowercase(Rel)) >= 0 then continue;
      case RemoveIfOurs(Dir, Rel, Sum) of
        1: begin
             Gone := Gone + 1;
             Done.Add(Lowercase(Rel));
           end;
        2: begin
             Refused := Refused + 1;
             Done.Add(Lowercase(Rel));
           end;
      end;
    end;
    // What we shipped that is still there (changed since): said. The table lists a name once per sum, so a file is
    // kept only when none of its sums matched.
    for I := 0 to Lines.Count - 1 do begin
      if (Length(Lines[I]) < 67) or (Lines[I][1] = '#') then continue;
      Rel := TrimText(Copy(Lines[I], 66, MaxInt));
      if (Rel <> '') and (Rel[1] = '*') then Rel := Copy(Rel, 2, MaxInt);
      if (Rel = '') or not SafeRel(Rel) or PlayersPart(Rel) or (Done.IndexOf(Lowercase(Rel)) >= 0) then continue;
      if FileExists(AddBackslash(Dir) + Rel) then begin
        Done.Add(Lowercase(Rel));
        Stayed := Stayed + 1;
        if Stayed <= 5 then begin
          if Kept <> '' then Kept := Kept + ', ';
          Kept := Kept + Rel;
        end;
      end;
    end;
  finally
    Lines.Free;
    Done.Free;
  end;
  if Refused > 0 then begin
    // The record, unins000.* and the mark stay, so the game's start finds the folder and tries again.
    Note('The earlier ' + GameName + ' folder ' + Dir + ' can''t be cleared without an administrator; the game will try again at its next start.');
    exit;
  end;
  if not ByTable then DeleteFile(AddBackslash(Dir) + 'rebuild-files.sha256');
  DeleteFile(AddBackslash(Dir) + 'unins000.exe');
  DeleteFile(AddBackslash(Dir) + 'unins000.dat');
  DeleteFile(AddBackslash(Dir) + 'unins000.msg');
  // The mark goes only with the folder: one still holding anything keeps it (the game's start and TidyOldDefault find
  // the folder by it; bt dev 2, cases 6 and 9).
  if not HoldsAnything(Dir) or (OnlyMarkLeft(Dir) and MarkedForUs(Dir) and DeleteFile(AddBackslash(Dir) + Mark)) then RemoveDir(Dir);
  if ByTable then Say(Dir + ': by name and sum, no record');
  if not DirExists(Dir) then Say('The earlier ' + GameName + ' folder ' + Dir + ' was removed (' + IntToStr(Gone) + ' files).')
  else if Stayed > 0 then begin
    if Stayed > 5 then Kept := Kept + ', and ' + IntToStr(Stayed - 5) + ' more';
    Note('The earlier ' + GameName + ' folder ' + Dir + ' was cleared; these files in it were changed since and stayed: ' + Kept + '.');
  end else
    Note('The earlier ' + GameName + ' folder ' + Dir + ' was cleared; what is left in it is yours and stayed.');
end;

// An earlier Setup's default folder, by OldParent (IsOldDefault's three places, or a twin's stand-ins).
function IsOldPlace(const Dir: String): Boolean;
var
  K: Integer;
  P: String;
begin
  Result := False;
  if CompareText(ExtractFileName(Dir), OldDefaultName) <> 0 then exit;
  for K := 0 to 2 do begin
    case K of 0: P := OldParent('pf64'); 1: P := OldParent('pf32'); else P := OldParent('userpf'); end;
    if (P <> '') and (CompareText(ExtractFileDir(Dir), P) = 0) then Result := True;
  end;
end;

// The folders an earlier Setup of ours used, both scopes: the old default and the family's.
procedure ClearOldInstalls();
var
  P: String;
  K: Integer;
begin
  for K := 0 to 2 do begin
    case K of 0: P := OldParent('pf64'); 1: P := OldParent('pf32'); else P := OldParent('userpf'); end;
    if P <> '' then ClearOldInstall(P + '\' + OldDefaultName, False);
  end;
  P := OldParent('pf64');
  if P <> '' then ClearOldInstall(P + '\BattleTech\' + GameName, False);
  P := OldParent('userpf');
  if P <> '' then ClearOldInstall(P + '\BattleTech\' + GameName, False);
end;

function MarkFolder(const Dir: String): Boolean;
var
  Lines: TArrayOfString;
begin
  SetArrayLength(Lines, 2);
  Lines[0] := MarkWords;
  Lines[1] := 'game=' + GameKey;
  Result := SaveStringsToUTF8FileWithoutBOM(AddBackslash(Dir) + Mark, Lines, False);
end;

{ The folder above this game's is the family's from now on: the default for every game and the launcher. Not for a
  copy left in place in its old default (Program Files would become the family folder). }
procedure WriteRoot();
var
  Lines: TArrayOfString;
  Path, Tmp, Scope: String;
begin
  if IsOldDefault(RemoveBackslash(ExpandConstant('{app}'))) then begin
    Say('installed in place in the old default: the family folder not recorded');
    exit;
  end;
  Path := ExpandConstant(RootRecord);
  Tmp := Path + '.tmp';
  if IsAdminInstallMode then Scope := 'all' else Scope := 'user';
  SetArrayLength(Lines, 4);
  Lines[0] := 'root=' + ExtractFileDir(RemoveBackslash(ExpandConstant('{app}')));
  Lines[1] := 'scope=' + Scope;
  Lines[2] := 'by=' + GameKey;
  Lines[3] := 'at=' + GetDateTimeString('yyyy/mm/dd', '-', ':');
  ForceDirectories(ExtractFileDir(Path));
  if SaveStringsToUTF8FileWithoutBOM(Tmp, Lines, False) and (not FileExists(Path) or DeleteFile(Path)) and RenameFile(Tmp, Path) then
    Say('the family folder recorded: ' + Lines[0] + ' (' + Scope + ')')
  else
    Say('the family folder could not be recorded in ' + Path);
end;

function HasProgram(const Dir: String): Boolean;
begin
  Result := FileExists(AddBackslash(Dir) + Program_);
end;

{ An earlier copy's folder in an old default (docs/upgrade-audit.md, gap 6), at every run: its empty folders removed,
  then its mark and the folder once nothing else is left. The game moves its own files out of it at its next start, but
  a user can't remove an all-users folder: this run can. Never the folder this run installed into, one still holding a
  program or an uninstaller, or one not marked for this game. }
procedure TidyOldDefault(const Dir: String);
var
  F: TFindRec;
  Kept: String;
begin
  if not DirExists(Dir) or not MarkedForUs(Dir) or (CompareText(Dir, RemoveBackslash(ExpandConstant('{app}'))) = 0) then exit;
  if FileExists(AddBackslash(Dir) + 'unins000.exe') or HasProgram(Dir) then exit;
  Kept := '';
  if FindFirst(AddBackslash(Dir) + '*', F) then
    try
      repeat
        if (F.Name = '.') or (F.Name = '..') or (CompareText(F.Name, Mark) = 0) then continue;
        if ((F.Attributes and FILE_ATTRIBUTE_DIRECTORY) <> 0) and ((F.Attributes and $400) = 0) and RemoveDir(AddBackslash(Dir) + F.Name) then
          continue;
        if Kept = '' then Kept := F.Name;
      until not FindNext(F);
    finally
      FindClose(F);
    end;
  if Kept <> '' then begin
    Say(Dir + ', an earlier copy''s folder, still holds ' + Kept + ': left there (the game moves its own files out at its next start)');
    exit;
  end;
  if DeleteFile(AddBackslash(Dir) + Mark) and RemoveDir(Dir) then Say('an earlier copy''s empty folder removed: ' + Dir)
  else Say('an earlier copy''s empty folder could not be removed: ' + Dir);
end;

procedure TidyOldDefaults();
begin
  TidyOldDefault(ExpandConstant('{commonpf64}\') + OldDefaultName);
  TidyOldDefault(ExpandConstant('{commonpf32}\') + OldDefaultName);
  TidyOldDefault(ExpandConstant('{userpf}\') + OldDefaultName);
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  App: String;
begin
  if CurStep <> ssPostInstall then exit;
  Installed := True;
  App := RemoveBackslash(ExpandConstant('{app}'));
  if not FileExists(AddBackslash(App) + Program_) then begin
    Say('this install has no ' + Program_ + ' in ' + App + ': nothing more done');
    exit;
  end;
  if MarkFolder(App) then Say('the game folder marked: ' + App) else Say('the game folder could not be marked: ' + App);
  WriteRoot();
  // The earlier copy with no uninstaller left: cleared by its record (IsOldPlace: IsOldDefault's places, or a twin's).
  if (OwnPrev <> '') and (CompareText(OwnPrev, App) <> 0) and not OldGone and DirExists(OwnPrev) and IsOldPlace(OwnPrev) then
    ClearOldInstall(OwnPrev, True);
  if (OwnPrev <> '') and IsOldDefault(OwnPrev) and (CompareText(OwnPrev, App) <> 0) then begin
    RepointPins(OwnPrev + '\' + Program_, AddBackslash(App) + Program_);
    Say('the earlier copy moved: ' + OwnPrev + ' -> ' + App);
  end;
  ClearOldInstalls();
  TidyOldDefaults();
end;

{ The earlier copy removed and this one not installed (cancelled, or failed after PrepareToInstall): said plainly, as
  nothing of the player's was touched. }
procedure DeinitializeSetup();
var
  S: String;
begin
  if not OldGone or Installed then exit;
  S := 'The earlier Pirate''s Moon Rebuild was removed, but the new one was not installed. Your settings, pilots and saved games ' +
       'in ' + ExpandConstant('{userappdata}') + '\BattleTech\Pirate''s Moon are kept. Run this Setup again to finish.';
  Say(S);
  if not WizardSilent then MsgBox(S, mbInformation, MB_OK);
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  if (CurPageID = wpFinished) and (Notes <> '') then
    WizardForm.FinishedLabel.Caption := WizardForm.FinishedLabel.Caption + #13#10#13#10 + Notes;
end;

{ The folder left with only its mark (no game files copied into it): removed with it. }
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  App: String;
begin
  if CurUninstallStep <> usPostUninstall then exit;
  App := RemoveBackslash(ExpandConstant('{app}'));
  if not DirExists(App) or not FileExists(AddBackslash(App) + Mark) then exit;
  { Anything besides the mark (the copied game files in install\): the folder and its mark stay, still this game's. }
  if not DeleteFile(AddBackslash(App) + Mark) then exit;
  if RemoveDir(App) then exit;
  MarkFolder(App);
end;
