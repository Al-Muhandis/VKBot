{$mode objfpc}{$H+}{$J-}
/// <summary>
/// Модуль системы логирования для VKBotFramework.
/// Поддерживает консоль, файлы и системный журнал (TEventLog).
/// </summary>
unit VKBotLogger;

interface

uses
  Classes, SysUtils, VKBotLoggerTypes, eventlog
  ;

type
  /// <summary>Интерфейс логгера</summary>
  IVKLogger = interface
    ['{A1B2C3D4-E5F6-7890-ABCD-EF1234567890}']
    /// <summary>Основной метод логирования</summary>
    procedure Log(const aLevel: TLogLevel; const aMessage: string);

    /// <summary>Удобные методы для каждого уровня</summary>
    procedure Debug(const aMessage: string);
    procedure Info(const aMessage: string);
    procedure Warning(const aMessage: string);
    procedure Error(const aMessage: string);
    procedure Fatal(const aMessage: string);

    /// <summary>Проверка, будет ли сообщение данного уровня записано</summary>
    function IsEnabled(aLevel: TLogLevel): Boolean;

    function GetMinLevel: TLogLevel;
    procedure SetMinLevel(const Value: TLogLevel);

    /// <summary>Минимальный уровень для вывода</summary>
    property MinLevel: TLogLevel read GetMinLevel write SetMinLevel;
  end;

  /// <summary>Базовый абстрактный класс логгера</summary>

  { TVKCustomLogger }

  TVKCustomLogger = class(TInterfacedObject, IVKLogger)
  private
    FMinLevel: TLogLevel;
    FPrefix: string;
    FEnabled: Boolean;
  protected
    /// <summary>Форматирует сообщение перед записью</summary>
    function FormatMessage(const aLevel: TLogLevel; const aMessage: string): string; virtual;
    /// <summary>Преобразует уровень в строку</summary>
    function LevelToString(aLevel: TLogLevel): string; virtual;
    /// <summary>Получает временную метку</summary>
    function GetTimestamp: string; virtual;
    /// <summary>Абстрактный метод записи</summary>
    procedure DoWrite(const aLevel: TLogLevel; const aFormattedMessage: string); virtual; abstract;

    property Prefix: string read FPrefix write FPrefix;
    property Enabled: Boolean read FEnabled write FEnabled; 
  protected
    function GetMinLevel: TLogLevel; virtual;
    procedure SetMinLevel(const Value: TLogLevel); virtual;
  public
    constructor Create(aMinLevel: TLogLevel = llInfo; const aPrefix: string = '[VKBot]');

    // IVKLogger
    procedure Log(const aLevel: TLogLevel; const aMessage: string); virtual;
    procedure Debug(const aMessage: string); virtual;
    procedure Info(const aMessage: string); virtual;
    procedure Warning(const aMessage: string); virtual;
    procedure Error(const aMessage: string); virtual;
    procedure Fatal(const aMessage: string); virtual;
    function IsEnabled(aLevel: TLogLevel): Boolean; virtual;

    property MinLevel: TLogLevel read GetMinLevel write SetMinLevel;
  end;

  /// <summary>Логгер в консоль (WriteLn)</summary>
  TVKConsoleLogger = class(TVKCustomLogger)
  protected
    procedure DoWrite(const aLevel: TLogLevel; const aFormattedMessage: string); override;
  end;

  /// <summary>Логгер в файл</summary>
  TVKFileLogger = class(TVKCustomLogger)
  private
    FFileName: string;
    FLogFile: TextFile;
    FSyncAfterWrite: Boolean;
    procedure OpenFile;
    procedure CloseFile;
  protected
    procedure DoWrite(const aLevel: TLogLevel; const aFormattedMessage: string); override;
  public
    constructor Create(const aFileName: string; aMinLevel: TLogLevel = llInfo;
                      const aPrefix: string = '[VKBot]'; aSyncAfterWrite: Boolean = True);
    destructor Destroy; override;

    property FileName: string read FFileName;
    property SyncAfterWrite: Boolean read FSyncAfterWrite write FSyncAfterWrite;
  end;

  /// <summary>Логгер через системный TEventLog (Lazarus)</summary>
  /// <remarks>Работает на Windows (Event Log) и Linux (syslog)</remarks>
  TVKEventLogLogger = class(TVKCustomLogger)
  private
    FEventLog: TEventLog;
    FSource: string;
    FLogName: string;
    procedure InitEventLog;
    function LevelToEventType(aLevel: TLogLevel): TEventType;
  protected
    procedure DoWrite(const aLevel: TLogLevel; const aFormattedMessage: string); override;
  public
    constructor Create(const aSource: string; const aLogName: string = '';
                      aMinLevel: TLogLevel = llInfo; const aPrefix: string = '[VKBot]');
    destructor Destroy; override;

    property EventLog: TEventLog read FEventLog;
    property Source: string read FSource;
    property LogName: string read FLogName;
  end;

  /// <summary>Композитный логгер: пишет в несколько целевых логгеров</summary>

  { TVKCompositeLogger }

  TVKCompositeLogger = class(TVKCustomLogger)
  private
    FLoggers: TInterfaceList;
    function GetCount: Integer;
    function GetLoggers(const Index: Integer): IVKLogger;
  protected
    procedure DoWrite(const aLevel: TLogLevel; const aFormattedMessage: string); override;
    function GetMinLevel: TLogLevel; override;
    procedure SetMinLevel(const Value: TLogLevel); override;
  public
    constructor Create(aMinLevel: TLogLevel = llInfo; const aPrefix: string = '[VKBot]');
    destructor Destroy; override;

    /// <summary>Добавить логгер в цепочку</summary>
    procedure AddLogger(const aLogger: IVKLogger);
    /// <summary>Удалить логгер из цепочки</summary>
    procedure RemoveLogger(const aLogger: IVKLogger);
    /// <summary>Очистить все логгеры</summary>
    procedure ClearLoggers;

    property Count: Integer read GetCount;
    property Loggers[const Index: Integer]: IVKLogger read GetLoggers;
  end;

/// <summary>Фабричный метод: создаёт консольный логгер</summary>
function CreateConsoleLogger(aMinLevel: TLogLevel = llInfo;
                            const aPrefix: string = '[VKBot]'): IVKLogger;

/// <summary>Фабричный метод: создаёт файловый логгер</summary>
function CreateFileLogger(const aFileName: string; aMinLevel: TLogLevel = llInfo;
                         const aPrefix: string = '[VKBot]';
                         aSyncAfterWrite: Boolean = True): IVKLogger;

/// <summary>Фабричный метод: создаёт EventLog логгер</summary>
function CreateEventLogLogger(const aSource: string; const aLogName: string = '';
                             aMinLevel: TLogLevel = llInfo;
                             const aPrefix: string = '[VKBot]'): IVKLogger;

implementation

{ ============================================================================ }
{ TVKCustomLogger                                                              }
{ ============================================================================ }

constructor TVKCustomLogger.Create(aMinLevel: TLogLevel; const aPrefix: string);
begin
  inherited Create;
  FMinLevel := aMinLevel;
  FPrefix := aPrefix;
  FEnabled := True;
end;

function TVKCustomLogger.GetMinLevel: TLogLevel;
begin
  Result := FMinLevel;
end;

procedure TVKCustomLogger.SetMinLevel(const Value: TLogLevel);
begin
  FMinLevel := Value;
end;

function TVKCustomLogger.IsEnabled(aLevel: TLogLevel): Boolean;
begin
  Result := FEnabled and (Ord(aLevel) >= Ord(FMinLevel));
end;

function TVKCustomLogger.LevelToString(aLevel: TLogLevel): string;
begin
  case aLevel of
    llDebug:   Result := 'DEBUG';
    llInfo:    Result := 'INFO';
    llWarning: Result := 'WARN';
    llError:   Result := 'ERROR';
    llFatal:   Result := 'FATAL';
  else
    Result := 'UNKNOWN';
  end;
end;

function TVKCustomLogger.GetTimestamp: string;
begin
  Result := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now);
end;

function TVKCustomLogger.FormatMessage(const aLevel: TLogLevel; const aMessage: string): string;
begin
  Result := Format('%s [%s] %s %s',
                   [GetTimestamp, LevelToString(aLevel), FPrefix, aMessage]);
end;

procedure TVKCustomLogger.Log(const aLevel: TLogLevel; const aMessage: string);
begin
  if not FEnabled then Exit;
  if not IsEnabled(aLevel) then Exit;

  DoWrite(aLevel, FormatMessage(aLevel, aMessage));
end;

procedure TVKCustomLogger.Debug(const aMessage: string);
begin
  Log(llDebug, aMessage);
end;

procedure TVKCustomLogger.Info(const aMessage: string);
begin
  Log(llInfo, aMessage);
end;

procedure TVKCustomLogger.Warning(const aMessage: string);
begin
  Log(llWarning, aMessage);
end;

procedure TVKCustomLogger.Error(const aMessage: string);
begin
  Log(llError, aMessage);
end;

procedure TVKCustomLogger.Fatal(const aMessage: string);
begin
  Log(llFatal, aMessage);
end;

{ ============================================================================ }
{ TVKConsoleLogger                                                             }
{ ============================================================================ }

procedure TVKConsoleLogger.DoWrite(const aLevel: TLogLevel; const aFormattedMessage: string);
begin
  // WriteLn безопасен для многопоточности в простых сценариях,
  // но для продакшена лучше использовать файловый или EventLog логгер
  WriteLn(aFormattedMessage);
  // Для Windows-консоли можно добавить цвет (опционально)
  {$IFDEF WINDOWS}
  // Здесь можно добавить SetConsoleTextAttribute при необходимости
  {$ENDIF}
end;

{ ============================================================================ }
{ TVKEventLogLogger (Lazarus TEventLog)                                        }
{ ============================================================================ }

{$IFDEF LCL}
constructor TVKEventLogLogger.Create(const aSource: string; const aLogName: string;
                                    aMinLevel: TLogLevel; const aPrefix: string);
begin
  inherited Create(aMinLevel, aPrefix);
  FSource := aSource;
  FLogName := aLogName;
  InitEventLog;
end;

destructor TVKEventLogLogger.Destroy;
begin
  FEventLog.Free;
  inherited;
end;

procedure TVKEventLogLogger.InitEventLog;
begin
  FEventLog := TEventLog.Create(nil);
  try
    FEventLog.Source := FSource;
    if FLogName <> '' then
      FEventLog.LogName := FLogName
    else
      // Автоопределение: Application для пользовательских событий
      FEventLog.LogName := 'Application';

    // Регистрация источника, если нужно (Windows)
    {$IFDEF MSWINDOWS}
    if not FEventLog.SourceExists(FSource) then
      FEventLog.RegisterEventSource(FSource, FEventLog.LogName);
    {$ENDIF}
  except
    // Если TEventLog не поддерживается платформой, игнорируем
    FreeAndNil(FEventLog);
  end;
end;

function TVKEventLogLogger.LevelToEventType(aLevel: TLogLevel): TEventType;
begin
  case aLevel of
    llDebug, llInfo:    Result := etInformation;
    llWarning:          Result := etWarning;
    llError, llFatal:   Result := etError;
  else
    Result := etInformation;
  end;
end;

procedure TVKEventLogLogger.DoWrite(const aLevel: TLogLevel; const aFormattedMessage: string);
begin
  if not Assigned(FEventLog) then Exit;

  try
    // TEventLog.Report принимает: EventType, EventID, Category, Message
    // EventID: используем код уровня для фильтрации
    FEventLog.Report(
      LevelToEventType(aLevel),
      Ord(aLevel),  // EventID = код уровня
      0,            // Category
      aFormattedMessage
    );
  except
    // Если запись в EventLog не удалась, можно добавить fallback
    // но чтобы избежать рекурсии, просто игнорируем
  end;
end;
{$ELSE}
// Заглушки для компиляции без LCL
constructor TVKEventLogLogger.Create(const aSource: string; const aLogName: string;
                                    aMinLevel: TLogLevel; const aPrefix: string);
begin
  inherited Create(aMinLevel, aPrefix);
  // Без LCL TEventLog недоступен - логгер будет неактивен
  Enabled := False;
end;

destructor TVKEventLogLogger.Destroy;
begin
  inherited;
end;

procedure TVKEventLogLogger.DoWrite(const aLevel: TLogLevel; const aFormattedMessage: string);
begin
  // Без LCL ничего не делаем
  // Можно добавить fallback на консоль при необходимости:
  // WriteLn('[EventLog fallback] ', aFormattedMessage);
end;
{$ENDIF}

{ ============================================================================ }
{ TVKCompositeLogger                                                           }
{ ============================================================================ }

constructor TVKCompositeLogger.Create(aMinLevel: TLogLevel; const aPrefix: string);
begin
  inherited Create(aMinLevel, aPrefix);
  FLoggers := TInterfaceList.Create;
end;

destructor TVKCompositeLogger.Destroy;
begin
  // Не освобождаем логгеры — они управляются внешним кодом
  FLoggers.Free;
  inherited;
end;

procedure TVKCompositeLogger.AddLogger(const aLogger: IVKLogger);
begin
  if Assigned(aLogger) then
  begin
    // Проверяем, что логгер ещё не добавлен (сравниваем по интерфейсу)
    if FLoggers.IndexOf(IUnknown(aLogger)) < 0 then
      FLoggers.Add(aLogger);
  end;
end;

procedure TVKCompositeLogger.RemoveLogger(const aLogger: IVKLogger);
begin
  if Assigned(aLogger) then
    FLoggers.Remove(IUnknown(aLogger));
end;

procedure TVKCompositeLogger.ClearLoggers;
begin
  FLoggers.Clear;
end;

procedure TVKCompositeLogger.DoWrite(const aLevel: TLogLevel; const aFormattedMessage: string);
var
  i: Integer;
  Logger: IVKLogger;
begin
  for i := 0 to FLoggers.Count - 1 do
  begin
    // Безопасное приведение IUnknown -> IVKLogger для FreePascal
    Logger := IVKLogger(PInterface(FLoggers.Items[i])^);
    if Assigned(Logger) then
      Logger.Log(aLevel, aFormattedMessage);
  end;
end;

function TVKCompositeLogger.GetMinLevel: TLogLevel;
var
  i: Integer;
  Logger: IVKLogger;
  Min: TLogLevel;
begin
  Result := llFatal;
  for i := 0 to FLoggers.Count - 1 do
  begin
    Logger := IVKLogger(PInterface(FLoggers.List[i])^);
    if Assigned(Logger) then
    begin
      Min := Logger.MinLevel;
      if Ord(Min) < Ord(Result) then
        Result := Min;
    end;
  end;
end;

procedure TVKCompositeLogger.SetMinLevel(const Value: TLogLevel);
var
  i: Integer;
  Logger: IVKLogger;
begin
  for i := 0 to FLoggers.Count - 1 do
  begin
    Logger := IVKLogger(PInterface(FLoggers.List[i])^);
    if Assigned(Logger) then
      Logger.MinLevel := Value;
  end;
  inherited SetMinLevel(Value);
end;

{ ============================================================================ }
{ Factory Functions                                                            }
{ ============================================================================ }

function CreateConsoleLogger(aMinLevel: TLogLevel; const aPrefix: string): IVKLogger;
begin
  Result := TVKConsoleLogger.Create(aMinLevel, aPrefix);
end;

function CreateFileLogger(const aFileName: string; aMinLevel: TLogLevel;
                         const aPrefix: string; aSyncAfterWrite: Boolean): IVKLogger;
begin
  Result := TVKFileLogger.Create(aFileName, aMinLevel, aPrefix, aSyncAfterWrite);
end;

function CreateEventLogLogger(const aSource: string; const aLogName: string;
                             aMinLevel: TLogLevel; const aPrefix: string): IVKLogger;
begin
  Result := TVKEventLogLogger.Create(aSource, aLogName, aMinLevel, aPrefix);
end;

end.
