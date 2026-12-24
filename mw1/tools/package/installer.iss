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

; The AppId (without braces): /DMw1AppId= replaces it only for the Windows install checks (Setup twins), so a check
; never touches a real install's registration.
#ifndef Mw1AppId
  #define Mw1AppId "C33F5AC5-1EFA-4952-81EA-A76A9A48AF28"
#endif
; Inno's AppId spells a leading { as {{; the registration's key name ([Code]).
#define Mw1AppIdSetting "{{" + Mw1AppId + "}"
#define Mw1KeyName "{" + Mw1AppId + "}_is1"

[Setup]
; The same AppId every version: a new installer upgrades the old install in place. MW1's own (MW3's and PM's are
; their installers' own).
AppId={#Mw1AppIdSetting}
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
; Not append (Inno's default): an update's list would keep every earlier Setup's entries. What this list then lacks is
; removed by [Code], RemoveEarlierFiles and RemoveOurLeftovers (mw1/docs/RELEASING.md, Uninstalling).
UninstallLogMode=overwrite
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
Name: "{app}\install"; Permissions: users-modify; Flags: uninsneveruninstall; Check: IsAdminInstallMode

[Files]
; Never portable: the zip's portable.txt (and any user-data) stays out of the Setup (rekit/portable.h).
; The program last and no [InstallDelete], so a Setup stopped part way (a shutdown) leaves the old game, which updates
; again (mw1/docs/RELEASING.md, A Setup stopped part way). A file a version drops goes in RemoveEarlierFiles, by name.
Source: "{#Dist}\*"; DestDir: "{app}"; Excludes: "\portable.txt,\user-data,\mw1.exe"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#Dist}\mw1.exe"; DestDir: "{app}"; Flags: ignoreversion
; The files earlier Setups installed, by name and sum, for an old install with no record ([Code], ClearOldInstall).
Source: "known-files.txt"; DestDir: "{tmp}"; Flags: dontcopy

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
  Result := not RefuseOtherScope('MechWarrior 1 Remake', '{#Mw1KeyName}');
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

// --- From mech3-re's tools/windows/installer.iss, as they are (the shared pieces, 2026-11-28; the old-installs pass,
// 2026-11-29). ---
var
  Notes: String;

procedure Say(const S: String);
begin
  Log('MechWarrior 1 Remake Setup: ' + S);
end;

// Said in the log and on the finish page.
procedure Note(const S: String);
begin
  Say(S);
  if Notes <> '' then Notes := Notes + #13#10#13#10;
  Notes := Notes + S;
end;

// A UTF-8 file's text, decoded by Windows (LoadStringFromFile's bytes through the ANSI code page lose every letter
// outside it). False (Text '') when the file can't be read or isn't UTF-8; a BOM is dropped.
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
  N := MultiByteToWideChar(65001, 8, Raw, Length(Raw), Text, 0);  // CP_UTF8, MB_ERR_INVALID_CHARS
  if N <= 0 then exit;
  SetLength(Text, N);
  if MultiByteToWideChar(65001, 8, Raw, Length(Raw), Text, N) <> N then begin
    Text := '';
    exit;
  end;
  if Ord(Text[1]) = $FEFF then Delete(Text, 1, 1);
  Result := True;
end;

// S without spaces, tabs and line ends at either end, by index (Inno's Trim takes text through the ANSI code page).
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

// A segment Windows reads as the folder itself or its parent: only dots, spaces and tabs, or empty.
function DotsOnly(const Part: String): Boolean;
var
  I: Integer;
begin
  Result := True;
  for I := 1 to Length(Part) do
    if (Part[I] <> '.') and (Part[I] <> ' ') and (Part[I] <> #9) then Result := False;
end;

// A record's path that stays inside its folder: relative ('/' made '\'), no drive, UNC, leading separator, ':' or
// dots-only segment.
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

// Dir holds nothing but our mark.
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

// Old installs no uninstaller points to (re-kit docs/plan-old-installs.md; the kit's clear_old_installs at the
// game's start is the same rule). A folder is cleared only when it is not this install's, not a registered
// InstallLocation of this AppId, a real folder (never a link or junction), and holds Inno's unins000.dat or .exe: a
// zip copy, our mark alone or the player's folder never qualifies. Only what we shipped there goes, each file only
// while its SHA-256 is the one we shipped: the lines of its rebuild-files.sha256, else (a Setup before mw1-v1.2.0,
// which wrote no record) known-files.txt beside this script (every name and sum an earlier zip held). Never a file in
// install\ or mods\ (the player's). A changed file stays and is said on the finish page; a folder cleared whole is
// said in the log only.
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
#if Mw1AppId == "C33F5AC5-1EFA-4952-81EA-A76A9A48AF28"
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

function IsOldInstall(const Dir: String): Boolean;
begin
  Result := DirExists(Dir) and (CompareText(Dir, RemoveBackslash(ExpandConstant('{app}'))) <> 0) and
            not IsRegisteredAt(Dir, '{#Mw1KeyName}') and
            not IsRegisteredAt(Dir, '{C33F5AC5-1EFA-4952-81EA-A76A9A48AF28}_is1') and
            not IsLinkOrJunction(Dir) and
            (FileExists(AddBackslash(Dir) + 'unins000.dat') or FileExists(AddBackslash(Dir) + 'unins000.exe'));
end;

// install\ and mods\: never followed.
function PlayersPart(const Rel: String): Boolean;
var
  First: String;
begin
  First := Rel;
  if Pos('\', First) > 0 then First := Copy(First, 1, Pos('\', First) - 1);
  Result := (CompareText(First, 'install') = 0) or (CompareText(First, 'mods') = 0);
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

procedure ClearOldInstall(const Dir: String);
var
  Text, Rel, Sum, Kept: String;
  Lines, Done: TStringList;
  I, Gone, Stayed, Refused: Integer;
  ByTable: Boolean;
begin
  if not IsOldInstall(Dir) then exit;
  Gone := 0;
  Stayed := 0;
  Refused := 0;
  Kept := '';
  // A record there that can't be read (no rights, or not UTF-8): left, never taken for a record-less release.
  if FileExists(AddBackslash(Dir) + 'rebuild-files.sha256') and not ReadUtf8File(AddBackslash(Dir) + 'rebuild-files.sha256', Text) then begin
    Note('The earlier ' + 'MechWarrior 1 Remake' + ' folder ' + Dir + ' could not be read; it was left there.');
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
    Note('The earlier MechWarrior 1 Remake folder ' + Dir + ' can''t be cleared without an administrator; the game will try again at its next start.');
    exit;
  end;
  if not ByTable then DeleteFile(AddBackslash(Dir) + 'rebuild-files.sha256');
  DeleteFile(AddBackslash(Dir) + 'unins000.exe');
  DeleteFile(AddBackslash(Dir) + 'unins000.dat');
  DeleteFile(AddBackslash(Dir) + 'unins000.msg');
  // The mark goes only with the folder: one still holding anything keeps it (the game's start finds the folder by it).
  if not HoldsAnything(Dir) or (OnlyMarkLeft(Dir) and MarkedForUs(Dir) and DeleteFile(AddBackslash(Dir) + Mark)) then RemoveDir(Dir);
  if ByTable then Say(Dir + ': by name and sum, no record');
  if not DirExists(Dir) then Say('The earlier MechWarrior 1 Remake folder ' + Dir + ' was removed (' + IntToStr(Gone) + ' files).')
  else if Stayed > 0 then begin
    if Stayed > 5 then Kept := Kept + ', and ' + IntToStr(Stayed - 5) + ' more';
    Note('The earlier MechWarrior 1 Remake folder ' + Dir + ' was cleared; these files in it were changed since and stayed: ' + Kept + '.');
  end else
    Note('The earlier MechWarrior 1 Remake folder ' + Dir + ' was cleared; what is left in it is yours and stayed.');
end;

// The folders an earlier Setup of ours used: the one default so far, in both scopes (the other scope's copy, or this
// one's when this install went elsewhere).
procedure ClearOldInstalls();
var
  P: String;
  K: Integer;
begin
  for K := 0 to 2 do begin
    case K of 0: P := OldParent('pf64'); 1: P := OldParent('pf32'); else P := OldParent('userpf'); end;
    if P <> '' then ClearOldInstall(P + '\' + 'MechWarrior 1 Remake');
  end;
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  if (CurPageID = wpFinished) and (Notes <> '') then
    WizardForm.FinishedLabel.Caption := WizardForm.FinishedLabel.Caption + #13#10#13#10 + Notes;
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

// --- A Setup stopped part way (mw1/docs/RELEASING.md); the same in every game's Setup but the folders and files named. ---
// Inno's name for a file it is writing: is-<5 to 10 letters and digits>.tmp.
function StoppedName(const Name: String): Boolean;
var
  I: Integer;
begin
  Result := False;
  if (Length(Name) < 12) or (Length(Name) > 17) or (Copy(Name, 1, 3) <> 'is-') or (Copy(Name, Length(Name) - 3, 4) <> '.tmp') then exit;
  for I := 4 to Length(Name) - 4 do
    if not (((Name[I] >= '0') and (Name[I] <= '9')) or ((Name[I] >= 'A') and (Name[I] <= 'Z'))) then exit;
  Result := True;
end;

procedure RemoveStoppedIn(const Dir: String; Deep: Boolean);
var
  F: TFindRec;
begin
  if not FindFirst(Dir + '\*', F) then exit;
  try
    repeat
      if F.Attributes and FILE_ATTRIBUTE_REPARSE_POINT <> 0 then continue;
      if F.Attributes and FILE_ATTRIBUTE_DIRECTORY <> 0 then begin
        if Deep and (F.Name <> '.') and (F.Name <> '..') then RemoveStoppedIn(Dir + '\' + F.Name, True);
      end else if StoppedName(F.Name) then begin
        if DeleteFile(Dir + '\' + F.Name) then Say('a stopped Setup''s file removed: ' + Dir + '\' + F.Name)
        else Say('a stopped Setup''s file could not be removed: ' + Dir + '\' + F.Name);
      end;
    until not FindNext(F);
  finally
    FindClose(F);
  end;
end;

// The program's own folders, never install\ or another the player fills.
procedure RemoveStoppedFiles();
var
  App: String;
begin
  App := RemoveBackslash(ExpandConstant('{app}'));
  RemoveStoppedIn(App, False);
  RemoveStoppedIn(App + '\mw1data', True);
  RemoveStoppedIn(App + '\assets', True);
  RemoveStoppedIn(App + '\licenses', True);
end;

// A stopped first install's uninstaller has an empty list (Inno fills it last): it can't run, and Inno would put a
// second one beside it. Before an install only; a list there whose size can't be read is a good one.
procedure RemoveDeadUninstaller();
var
  Un: String;
  ListSize: Integer;
begin
  Un := RemoveBackslash(ExpandConstant('{app}')) + '\unins000';
  if not FileExists(Un + '.exe') then exit;
  if FileExists(Un + '.dat') and (not FileSize(Un + '.dat', ListSize) or (ListSize <> 0)) then exit;
  if not DeleteFile(Un + '.exe') then exit;
  DeleteFile(Un + '.dat');
  Say('a stopped Setup''s uninstaller without its list removed');
end;

// Files earlier versions shipped and this one doesn't, each by its exact name: once this version is all in, and by the
// uninstaller. Not the programs 1.0.6 also had (mw3.exe and its like): one here now may be another game's.
procedure RemoveEarlierFiles();
var
  App: String;
begin
  App := RemoveBackslash(ExpandConstant('{app}')) + '\';
  DeleteFile(App + 'licenses\SDL3-3.4.12\LICENSE.txt');
  RemoveDir(App + 'licenses\SDL3-3.4.12');
  DeleteFile(App + 'assets\launcher\plate.png');
  DeleteFile(App + 'mw1data\music\combat-7101.ogg');
  DeleteFile(App + 'mw1data\music\combat-7102.ogg');
  DeleteFile(App + 'mw1data\music\combat-7106.ogg');
  DeleteFile(App + 'mw1data\music\menu-theme.ogg');
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  App: String;
begin
  if CurStep = ssInstall then begin
    RemoveStoppedFiles();
    RemoveDeadUninstaller();
  end;
  if CurStep <> ssPostInstall then exit;
  App := RemoveBackslash(ExpandConstant('{app}'));
  if not FileExists(AddBackslash(App) + 'mw1.exe') then begin
    Log('MechWarrior 1 Remake Setup: no mw1.exe in ' + App + ': the game folder not marked');
    exit;
  end;
  RemoveEarlierFiles();
  if MarkFolder(App) then Log('MechWarrior 1 Remake Setup: the game folder marked: ' + App)
  else Log('MechWarrior 1 Remake Setup: the game folder could not be marked: ' + App);
  ClearOldStages(App);
  ClearOldInstalls();
end;

// Folders of the package's left empty: Inno removes only those its last Setup made. One holding a player's file stays.
procedure RemoveEmptyIn(const Dir: String);
var
  F: TFindRec;
begin
  if IsLinkOrJunction(Dir) then exit;
  if FindFirst(Dir + '\*', F) then
    try
      repeat
        if (F.Attributes and FILE_ATTRIBUTE_DIRECTORY <> 0) and (F.Name <> '.') and (F.Name <> '..') then RemoveEmptyIn(Dir + '\' + F.Name);
      until not FindNext(F);
    finally
      FindClose(F);
    end;
  RemoveDir(Dir);
end;

// What the uninstaller's list may lack (UninstallLogMode): the folders, and a desktop shortcut to this copy an earlier
// Setup made and the last one was told not to. install\ is the player's: only when empty,
// and never a link.
procedure RemoveOurLeftovers();
var
  App, Link: String;
  Shell: Variant;
begin
  App := RemoveBackslash(ExpandConstant('{app}'));
  RemoveEmptyIn(App + '\assets');
  RemoveEmptyIn(App + '\licenses');
  RemoveEmptyIn(App + '\mw1data');
  if not IsLinkOrJunction(App + '\install') then RemoveDir(App + '\install');
  Link := ExpandConstant('{autodesktop}') + '\MechWarrior 1 Remake.lnk';
  if not FileExists(Link) then exit;
  try
    Shell := CreateOleObject('WScript.Shell');
    if CompareText(Shell.CreateShortcut(Link).TargetPath, App + '\mw1.exe') = 0 then DeleteFile(Link);
  except
    Say(Link + ' could not be read: ' + GetExceptionMessage);
  end;
end;

// The mark goes with the folder. With a player's file left in it (the game files in install\) the mark stays: the
// folder is still this game's.
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  App: String;
begin
  if CurUninstallStep = usUninstall then begin
    RemoveStoppedFiles();
    RemoveEarlierFiles();
    ClearOldStages(RemoveBackslash(ExpandConstant('{app}')));
  end;
  if CurUninstallStep <> usPostUninstall then exit;
  RemoveOurLeftovers();
  App := RemoveBackslash(ExpandConstant('{app}'));
  if not DirExists(App) then exit;
  DeleteFile(App + '\' + Mark);
  if not RemoveDir(App) then MarkFolder(App);
end;
