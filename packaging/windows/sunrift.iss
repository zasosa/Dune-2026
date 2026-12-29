; Sunrift setup for Windows. Built by .github/workflows/build.yml:
;   ISCC /DVersion=0.1.0 /DPackage=<folder> /DOutput=<folder> sunrift.iss
#ifndef Version
  #define Version "0.1.0"
#endif
[Setup]
AppId={{6C0B9E1E-5D0A-4B7A-9C1D-5A4E52494654}
AppName=Sunrift
AppVersion={#Version}
AppPublisher=Sunrift
AppPublisherURL=https://github.com/zasosa/Dune-2026
DefaultDirName={autopf}\Sunrift
DefaultGroupName=Sunrift
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
LicenseFile={#Package}\LICENSE-GPL.txt
SetupIconFile=sunrift.ico
UninstallDisplayIcon={app}\Sunrift.exe
OutputDir={#Output}
OutputBaseFilename=Sunrift-{#Version}-windows-setup
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
[Tasks]
Name: desktopicon; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"
[InstallDelete]
Type: filesandordirs; Name: "{app}\SunriftData"
[Files]
Source: "{#Package}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
[Icons]
Name: "{autoprograms}\Sunrift"; Filename: "{app}\Sunrift.exe"
Name: "{autodesktop}\Sunrift"; Filename: "{app}\Sunrift.exe"; Tasks: desktopicon
[Run]
Filename: "{app}\Sunrift.exe"; Description: "{cm:LaunchProgram,Sunrift}"; Flags: nowait postinstall skipifsilent
