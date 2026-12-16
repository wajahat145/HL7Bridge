unit HL7Bridge.App.MainForm;

{ The one form. Forms hold no logic: each handler reads input, calls a routine
  in another unit, and shows the result. }

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Dialogs,
  HL7Bridge.App.MessageView;

type
  TMainForm = class(TForm)
    lblTitle: TLabel;
    lblDisclaimer: TLabel;
    memoInput: TMemo;
    pnlButtons: TPanel;
    btnLoad: TButton;
    btnParse: TButton;
    btnClear: TButton;
    lblStatus: TLabel;
    pnlBody: TPanel;
    tvMessage: TTreeView;
    splitBody: TSplitter;
    pnlRight: TPanel;
    gbPatient: TGroupBox;
    lblControlIdCaption: TLabel;
    lblControlId: TLabel;
    lblTypeCaption: TLabel;
    lblType: TLabel;
    lblPatientIdCaption: TLabel;
    lblPatientId: TLabel;
    lblFamilyCaption: TLabel;
    lblFamily: TLabel;
    lblGivenCaption: TLabel;
    lblGiven: TLabel;
    lblBirthCaption: TLabel;
    lblBirth: TLabel;
    gbPath: TGroupBox;
    edtPath: TEdit;
    btnLookup: TButton;
    lblPathResult: TLabel;
    dlgOpen: TOpenDialog;
    procedure btnLoadClick(Sender: TObject);
    procedure btnParseClick(Sender: TObject);
    procedure btnClearClick(Sender: TObject);
    procedure btnLookupClick(Sender: TObject);
  private
    procedure ShowSummary(const ASummary: TPatientSummary);
    procedure ClearResults;
  end;

var
  MainForm: TMainForm;

implementation

{$R *.dfm}

uses
  System.SysUtils,
  HL7Bridge.Core.Exceptions,
  HL7Bridge.App.TreeFiller;

procedure TMainForm.ShowSummary(const ASummary: TPatientSummary);
begin
  lblControlId.Caption := ASummary.ControlId;
  lblType.Caption := ASummary.MessageType;
  lblPatientId.Caption := ASummary.PatientId;
  lblFamily.Caption := ASummary.FamilyName;
  lblGiven.Caption := ASummary.GivenName;
  lblBirth.Caption := ASummary.BirthDate;
end;

procedure TMainForm.ClearResults;
begin
  tvMessage.Items.Clear;
  ShowSummary(Default(TPatientSummary));
  lblPathResult.Caption := '';
  lblStatus.Caption := '';
end;

procedure TMainForm.btnLoadClick(Sender: TObject);
var
  Dir: string;
begin
  Dir := FindSamplesDir;
  if Dir <> '' then
    dlgOpen.InitialDir := Dir;
  if dlgOpen.Execute then
  begin
    memoInput.Text := LoadMessageText(dlgOpen.FileName);
    ClearResults;
  end;
end;

procedure TMainForm.btnParseClick(Sender: TObject);
var
  View: TMessageView;
begin
  try
    View := TMessageView.Create(memoInput.Text); // freed below; raises EHL7Exception
    try
      FillTree(tvMessage, View.ParsedMessage);
      ShowSummary(View.Summary);
      lblPathResult.Caption := '';
      if View.RoundTrips then
        lblStatus.Caption := Format('Parsed %d segments. Written back: identical.',
          [View.ParsedMessage.SegmentCount])
      else
        lblStatus.Caption := Format('Parsed %d segments. Written back: DIFFERENT.',
          [View.ParsedMessage.SegmentCount]);
    finally
      View.Free;
    end;
  except
    on E: EHL7Exception do
    begin
      ClearResults;
      lblStatus.Caption := 'Not a valid message. Nothing was shown.';
      ShowMessage(E.Message);
    end;
  end;
end;

procedure TMainForm.btnClearClick(Sender: TObject);
begin
  memoInput.Clear;
  ClearResults;
end;

procedure TMainForm.btnLookupClick(Sender: TObject);
var
  View: TMessageView;
begin
  try
    View := TMessageView.Create(memoInput.Text); // freed below; raises EHL7Exception
    try
      lblPathResult.Caption := edtPath.Text + ' = ' + View.Lookup(edtPath.Text);
    finally
      View.Free;
    end;
  except
    on E: EHL7Exception do
      lblPathResult.Caption := E.Message;
  end;
end;

end.
