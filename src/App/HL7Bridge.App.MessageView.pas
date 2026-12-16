unit HL7Bridge.App.MessageView;

{ What the main form shows, without any VCL: the parsed message, the patient
  summary, a path lookup, and helpers to load a sample file. The form calls
  these and displays the results; it holds no parsing logic.

  Not ported from upstream: this unit is original to HL7Bridge. }

interface

uses
  System.SysUtils,
  HL7Bridge.Core.Exceptions,
  HL7Bridge.Core.Message;

type
  { Values exactly as read from the message (decoded once). A part that the
    message does not have is ''. }
  TPatientSummary = record
    ControlId: string;   // MSH.10
    MessageType: string; // MSH.9
    PatientId: string;   // PID.3.1
    FamilyName: string;  // PID.5.1
    GivenName: string;   // PID.5.2
    BirthDate: string;   // PID.7
  end;

  TMessageView = class
  private
    FMessage: THL7Message; // owned by the view, freed in Destroy
    FRoundTrips: Boolean;
    function ValueOrEmpty(const APath: string): string;
  public
    { Parses AText. Raises EHL7Exception if it is not a valid message. }
    constructor Create(const AText: string);
    destructor Destroy; override;
    function Summary: TPatientSummary;
    { Value at a path such as PID.5.1. Raises EHL7Exception if it is not there. }
    function Lookup(const APath: string): string;
    { The parsed message. Owned by the view: do not free it. }
    property ParsedMessage: THL7Message read FMessage;
    { True when writing the parsed message gives back the same segments. }
    property RoundTrips: Boolean read FRoundTrips;
  end;

{ File text for the paste box: segments on separate lines (HL7 files use CR
  alone, which a memo would show as one line). }
function LoadMessageText(const AFileName: string): string;
{ The samples folder, found by walking up from the exe. '' if not found. }
function FindSamplesDir: string;

implementation

uses
  System.IOUtils;

constructor TMessageView.Create(const AText: string);
begin
  inherited Create;
  FMessage := THL7Message.Create(AText);
  // If this raises, Delphi calls Destroy for us, which frees FMessage.
  FRoundTrips := FMessage.ParseMessage(False, True);
end;

destructor TMessageView.Destroy;
begin
  FMessage.Free;
  inherited;
end;

function TMessageView.ValueOrEmpty(const APath: string): string;
begin
  try
    Result := FMessage.GetValue(APath);
  except
    on EHL7Exception do
      Result := ''; // the message simply does not have this part
  end;
end;

function TMessageView.Summary: TPatientSummary;
begin
  Result.ControlId := ValueOrEmpty('MSH.10');
  Result.MessageType := ValueOrEmpty('MSH.9');
  Result.PatientId := ValueOrEmpty('PID.3.1');
  Result.FamilyName := ValueOrEmpty('PID.5.1');
  Result.GivenName := ValueOrEmpty('PID.5.2');
  Result.BirthDate := ValueOrEmpty('PID.7');
end;

function TMessageView.Lookup(const APath: string): string;
begin
  Result := FMessage.GetValue(APath);
end;

function LoadMessageText(const AFileName: string): string;
begin
  Result := TFile.ReadAllText(AFileName, TEncoding.UTF8);
  // One kind of break first, then the memo's own
  Result := StringReplace(Result, #13#10, #13, [rfReplaceAll]);
  Result := StringReplace(Result, #10, #13, [rfReplaceAll]);
  Result := StringReplace(Result, #13, sLineBreak, [rfReplaceAll]);
end;

function FindSamplesDir: string;
var
  Dir, Candidate: string;
  Level: Integer;
begin
  Dir := ExtractFilePath(ParamStr(0));
  for Level := 1 to 8 do
  begin
    Candidate := TPath.Combine(Dir, 'samples');
    if TDirectory.Exists(Candidate) then
      Exit(Candidate);
    Dir := ExtractFilePath(ExcludeTrailingPathDelimiter(Dir));
  end;
  Result := '';
end;

end.
