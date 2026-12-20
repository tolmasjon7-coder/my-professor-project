; Inno Setup script: builds english-with-me-setup.exe, which installs the app
; for the current user (no administrator rights needed) and adds Start menu
; and desktop shortcuts and an uninstaller.
; Built in CI: iscc /DAppVersion=1.0.0 windows\installer.iss

#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif

[Setup]
AppId={{2C5A5852-7D22-4B84-B6D3-4211842701B4}
AppName=English with me
AppVersion={#AppVersion}
AppVerName=English with me {#AppVersion}
AppPublisher=English with me
DefaultDirName={localappdata}\Programs\English with me
DefaultGroupName=English with me
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\build\installer
OutputBaseFilename=english-with-me-setup
SetupIconFile=runner\resources\app_icon.ico
UninstallDisplayIcon={app}\english_with_me.exe
UninstallDisplayName=English with me
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Shortcuts:"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\English with me"; Filename: "{app}\english_with_me.exe"
Name: "{autodesktop}\English with me"; Filename: "{app}\english_with_me.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\english_with_me.exe"; Description: "Open English with me now"; Flags: nowait postinstall skipifsilent
