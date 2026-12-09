; Duizendpoot installer (Inno Setup 6). Phase 7 step 7, design §9 Round 8 P7 and P11:
; per-user (no admin) to %LOCALAPPDATA%\Programs\Duizendpoot, Start menu shortcut only,
; optional Start with Windows (unchecked), uninstall keeps the pet save and settings
; (%APPDATA%\Duizendpoot is never touched).
;
; Build: export the release exe first (build\Duizendpoot.exe + the DuizWin release DLL), then
; from the repo root:  ISCC.exe installer\duizendpoot.iss
; Output: dist\Duizendpoot-<version>-setup.exe (git-ignored; goes on GitHub Releases).
; Keep AppVersion in step with project.godot config/version and the export preset versions.

#define AppName "Duizendpoot"
#define AppVersion "0.1.0"
#define AppExe "Duizendpoot.exe"
#define AppDll "duiz_win.windows.template_release.x86_64.dll"
; Same as main.gd RUN_NAME and claim_single_instance()
#define RunName "Duizendpoot"
#define AppMutexName "Duizendpoot.SingleInstance"

[Setup]
; AppId must never change: it ties upgrades and the uninstaller to this app
AppId={{FAA637EA-42A6-4157-AC61-6A9035848444}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=Michael Barnes
AppPublisherURL=https://github.com/QunioSoyez/duizendpoot
AppSupportURL=https://github.com/QunioSoyez/duizendpoot/issues
AppUpdatesURL=https://github.com/QunioSoyez/duizendpoot/releases
AppCopyright=Copyright (c) 2026 Michael Barnes
VersionInfoVersion={#AppVersion}.0
PrivilegesRequired=lowest
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
DisableDirPage=yes
AppMutex={#AppMutexName}
CloseApplications=yes
RestartApplications=no
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\dist
OutputBaseFilename={#AppName}-{#AppVersion}-setup
SetupIconFile=..\art\ui\app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern

[Tasks]
Name: "startup"; Description: "Start {#AppName} when Windows starts"; Flags: unchecked

[Files]
Source: "..\build\{#AppExe}"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\{#AppDll}"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"

[Registry]
; Same value the tray's Start with Windows item writes: the quoted exe path
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "{#RunName}"; ValueData: """{app}\{#AppExe}"""; Tasks: startup

[Run]
Filename: "{app}\{#AppExe}"; Description: "Start {#AppName} now"; Flags: nowait postinstall skipifsilent

[Code]
// Remove Start with Windows on uninstall, whether the installer or the tray item set it.
// The pet save and settings in %APPDATA%\Duizendpoot are left alone on purpose.
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then
    RegDeleteValue(HKEY_CURRENT_USER, 'Software\Microsoft\Windows\CurrentVersion\Run', '{#RunName}');
end;
