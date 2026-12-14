unit HL7Bridge.App.MainForm;

{ Day 1 hello form. Replaced by the paste box and tree view on day 4.
  Forms hold no logic: this handler only sets a caption. }

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls;

type
  TMainForm = class(TForm)
    lblTitle: TLabel;
    lblStatus: TLabel;
    btnHello: TButton;
    procedure btnHelloClick(Sender: TObject);
  end;

var
  MainForm: TMainForm;

implementation

{$R *.dfm}

procedure TMainForm.btnHelloClick(Sender: TObject);
begin
  lblStatus.Caption := 'Hello from Delphi 13. HL7Bridge is alive.';
end;

end.
