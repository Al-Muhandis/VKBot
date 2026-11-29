unit VKBotLoggerTypes;

{$mode objfpc}{$H+}{$J-}

interface

type
  /// <summary>Уровни логирования</summary>
  TLogLevel = (
    llDebug,    /// Отладочная информация
    llInfo,     /// Информационные сообщения
    llWarning,  /// Предупреждения
    llError,    /// Ошибки
    llFatal     /// Критические ошибки
  );

  /// <summary>Массив уровней логирования</summary>
  TLogLevelArray = array of TLogLevel;

implementation

end.
