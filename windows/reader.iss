#define ReaderName "여백"
#define ReaderExe "MarginsReader.exe"

[Setup]
AppId=MarginsReader.Desktop
AppName={#ReaderName}
AppVersion={#ReaderVersion}
AppPublisher=Margins Reader
AppPublisherURL=https://margins-lounge.haesikryu.workers.dev/download/
VersionInfoVersion={#ReaderVersion}.0
VersionInfoProductName={#ReaderName}
VersionInfoDescription=여백 설치
DefaultDirName={localappdata}\Programs\MarginsReader
DisableDirPage=yes
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64os
ArchitecturesInstallIn64BitMode=x64os
MinVersion=10.0
OutputBaseFilename=MarginsReader-{#ReaderVersion}-windows-x64-setup
Compression=lzma2/normal
SolidCompression=yes
WizardStyle=modern
SetupIconFile=reader.ico
UninstallDisplayIcon={app}\reader.ico
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "korean"; MessagesFile: "compiler:Languages\Korean.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#Payload}\*"; Excludes: "시작하기.txt"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "reader.ico"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{userprograms}\{#ReaderName}"; Filename: "{app}\{#ReaderExe}"; IconFilename: "{app}\reader.ico"
Name: "{userdesktop}\{#ReaderName}"; Filename: "{app}\{#ReaderExe}"; IconFilename: "{app}\reader.ico"; Tasks: desktopicon

[Run]
Filename: "{app}\{#ReaderExe}"; Description: "{cm:LaunchProgram,{#ReaderName}}"; Flags: nowait postinstall skipifsilent
