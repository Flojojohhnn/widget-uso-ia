; Instalador de Uso IA: para el usuario actual, sin permisos de administrador.
#ifndef Version
  #define Version "1.0.0"
#endif
[Setup]
AppId={{6B0E6B5B-52C1-4C0E-9E58-7C1F0A1D2E30}
AppName=Uso IA
AppVersion={#Version}
AppPublisher=Uso personal
DefaultDirName={localappdata}\Programs\UsoIA
DisableProgramGroupPage=yes
DisableDirPage=yes
PrivilegesRequired=lowest
MinVersion=10.0.18362
OutputDir=..\dist
OutputBaseFilename=UsoIA-Instalador
SetupIconFile=..\src\UsoIA\UsoIA.ico
UninstallDisplayIcon={app}\UsoIA.exe
WizardStyle=modern
Compression=lzma2/max
SolidCompression=yes
CloseApplications=no
VersionInfoVersion={#Version}

[Languages]
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "inicio"; Description: "Abrir Uso IA cuando prendo la compu"
Name: "escritorio"; Description: "Crear un acceso directo en el escritorio"; Flags: unchecked

[Files]
Source: "..\src\UsoIA\bin\Release\net48\UsoIA.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\src\UsoIA\bin\Release\net48\UsoIA.exe.config"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\Uso IA"; Filename: "{app}\UsoIA.exe"
Name: "{autodesktop}\Uso IA"; Filename: "{app}\UsoIA.exe"; Tasks: escritorio

[Registry]
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "UsoIA"; ValueData: """{app}\UsoIA.exe"""; Tasks: inicio

[Run]
Filename: "{app}\UsoIA.exe"; Description: "Abrir Uso IA ahora"; Flags: nowait postinstall skipifsilent

[UninstallRun]
Filename: "{app}\UsoIA.exe"; Parameters: "--cerrar"; RunOnceId: "cerrar"; Flags: runhidden

[UninstallDelete]
Type: filesandordirs; Name: "{userappdata}\UsoIA"
Type: filesandordirs; Name: "{localappdata}\UsoIA"

[Code]
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  R: Integer;
begin
  { Si ya estaba instalado y abierto, se le pide que se cierre antes de reemplazarlo. }
  if FileExists(ExpandConstant('{app}\UsoIA.exe')) then
    Exec(ExpandConstant('{app}\UsoIA.exe'), '--cerrar', '', SW_HIDE, ewWaitUntilTerminated, R);
  Result := '';
end;

procedure CurUninstallStepChanged(Step: TUninstallStep);
begin
  if Step = usPostUninstall then
    RegDeleteValue(HKEY_CURRENT_USER, 'Software\Microsoft\Windows\CurrentVersion\Run', 'UsoIA');
end;
