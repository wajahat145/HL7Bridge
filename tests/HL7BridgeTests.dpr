program HL7BridgeTests;

{$APPTYPE CONSOLE}
{$STRONGLINKTYPES ON}

uses
  System.SysUtils,
  DUnitX.Loggers.Console,
  DUnitX.Loggers.XML.NUnit,
  DUnitX.TestFramework,
  HL7Bridge.Core.Exceptions in '..\src\Core\HL7Bridge.Core.Exceptions.pas',
  HL7Bridge.Core.Encoding in '..\src\Core\HL7Bridge.Core.Encoding.pas',
  HL7Bridge.Core.Element in '..\src\Core\HL7Bridge.Core.Element.pas',
  HL7Bridge.Core.SubComponent in '..\src\Core\HL7Bridge.Core.SubComponent.pas',
  HL7Bridge.Core.Component in '..\src\Core\HL7Bridge.Core.Component.pas',
  HL7Bridge.Core.Field in '..\src\Core\HL7Bridge.Core.Field.pas',
  HL7Bridge.Core.Segment in '..\src\Core\HL7Bridge.Core.Segment.pas',
  HL7Bridge.Core.MessageHelper in '..\src\Core\HL7Bridge.Core.MessageHelper.pas',
  HL7Bridge.Core.Message in '..\src\Core\HL7Bridge.Core.Message.pas',
  HL7Bridge.Tests.Exceptions in 'HL7Bridge.Tests.Exceptions.pas',
  HL7Bridge.Tests.Encoding in 'HL7Bridge.Tests.Encoding.pas',
  HL7Bridge.Tests.Elements in 'HL7Bridge.Tests.Elements.pas',
  HL7Bridge.Tests.Field in 'HL7Bridge.Tests.Field.pas',
  HL7Bridge.Tests.Segment in 'HL7Bridge.Tests.Segment.pas',
  HL7Bridge.Tests.Message in 'HL7Bridge.Tests.Message.pas',
  HL7Bridge.App.MessageView in '..\src\App\HL7Bridge.App.MessageView.pas',
  HL7Bridge.Tests.MessageView in 'HL7Bridge.Tests.MessageView.pas';

var
  Runner: ITestRunner;
  Results: IRunResults;
  ConsoleLogger: ITestLogger;
  NUnitLogger: ITestLogger;

begin
  ReportMemoryLeaksOnShutdown := True;
  try
    TDUnitX.CheckCommandLine;
    Runner := TDUnitX.CreateRunner;
    Runner.UseRTTI := True;
    Runner.FailsOnNoAsserts := False;

    if TDUnitX.Options.ConsoleMode <> TDunitXConsoleMode.Off then
    begin
      ConsoleLogger := TDUnitXConsoleLogger.Create(
        TDUnitX.Options.ConsoleMode = TDunitXConsoleMode.Quiet);
      Runner.AddLogger(ConsoleLogger);
    end;

    NUnitLogger := TDUnitXXMLNUnitFileLogger.Create(TDUnitX.Options.XMLOutputFile);
    Runner.AddLogger(NUnitLogger);

    Results := Runner.Execute;
    if not Results.AllPassed then
      System.ExitCode := EXIT_ERRORS;

    {$IFNDEF CI}
    if TDUnitX.Options.ExitBehavior = TDUnitXExitBehavior.Pause then
    begin
      System.Write('Done. Press <Enter> to quit.');
      System.Readln;
    end;
    {$ENDIF}
  except
    on E: Exception do
    begin
      System.Writeln(E.ClassName, ': ', E.Message);
      System.ExitCode := EXIT_ERRORS;
    end;
  end;
end.
