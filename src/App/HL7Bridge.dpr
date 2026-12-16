program HL7Bridge;

uses
  Vcl.Forms,
  HL7Bridge.App.MessageView in 'HL7Bridge.App.MessageView.pas',
  HL7Bridge.App.TreeFiller in 'HL7Bridge.App.TreeFiller.pas',
  HL7Bridge.App.MainForm in 'HL7Bridge.App.MainForm.pas' {MainForm};

{$R *.res}

begin
  {$IFDEF DEBUG}
  ReportMemoryLeaksOnShutdown := True;
  {$ENDIF}
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
