; Instalador de Uso IA: para el usuario actual, sin permisos de administrador.
#ifndef Version
  #define Version "1.1.0"
#endif
[Setup]
AppId={{6B0E6B5B-52C1-4C0E-9E58-7C1F0A1D2E30}
AppName=Uso IA
AppVersion={#Version}
AppPublisher={cm:Editor}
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
; Arranca en ingles y se puede elegir espanol. Al actualizar, propone el idioma con el que se instalo.
ShowLanguageDialog=yes
LanguageDetectionMethod=none
VersionInfoVersion={#Version}

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"

[CustomMessages]
en.Editor=Personal use
es.Editor=Uso personal
en.Inicio=Open Uso IA when I turn on my computer
es.Inicio=Abrir Uso IA cuando prendo la compu
en.Escritorio=Create a desktop shortcut
es.Escritorio=Crear un acceso directo en el escritorio
en.Abrir=Open Uso IA now
es.Abrir=Abrir Uso IA ahora

[Tasks]
Name: "inicio"; Description: "{cm:Inicio}"
Name: "escritorio"; Description: "{cm:Escritorio}"; Flags: unchecked

[Files]
Source: "..\src\UsoIA\bin\Release\net48\UsoIA.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\src\UsoIA\bin\Release\net48\UsoIA.exe.config"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\Uso IA"; Filename: "{app}\UsoIA.exe"
Name: "{autodesktop}\Uso IA"; Filename: "{app}\UsoIA.exe"; Tasks: escritorio

[Registry]
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "UsoIA"; ValueData: """{app}\UsoIA.exe"""; Tasks: inicio

[Run]
Filename: "{app}\UsoIA.exe"; Description: "{cm:Abrir}"; Flags: nowait postinstall skipifsilent

[UninstallRun]
Filename: "{app}\UsoIA.exe"; Parameters: "--cerrar"; RunOnceId: "cerrar"; Flags: runhidden

[UninstallDelete]
Type: filesandordirs; Name: "{userappdata}\UsoIA"
Type: filesandordirs; Name: "{localappdata}\UsoIA"

[Code]
var
  IdiomaAnterior: String;

function InitializeSetup(): Boolean;
begin
  RegQueryStringValue(HKEY_CURRENT_USER, 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{6B0E6B5B-52C1-4C0E-9E58-7C1F0A1D2E30}_is1',
    'Inno Setup: Language', IdiomaAnterior);
  Result := True;
end;

procedure CurStepChanged(Step: TSetupStep);
var
  Datos: String;
begin
  { El widget arranca en el idioma del instalador. Al actualizar se respeta el que ya tenia, salvo que aca se elija otro. }
  Datos := ExpandConstant('{userappdata}\UsoIA');
  if (Step = ssPostInstall) and (not FileExists(Datos + '\config.json') or ((IdiomaAnterior <> '') and (IdiomaAnterior <> ActiveLanguage))) then
  begin
    ForceDirectories(Datos);
    SaveStringToFile(Datos + '\idioma.txt', ActiveLanguage, False);
  end;
end;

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
