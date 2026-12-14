object MainForm: TMainForm
  Left = 0
  Top = 0
  Caption = 'HL7Bridge'
  ClientHeight = 160
  ClientWidth = 440
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  TextHeight = 15
  object lblTitle: TLabel
    Left = 24
    Top = 24
    Width = 92
    Height = 25
    Caption = 'HL7Bridge'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -19
    Font.Name = 'Segoe UI'
    Font.Style = [fsBold]
    ParentFont = False
  end
  object lblStatus: TLabel
    Left = 24
    Top = 108
    Width = 3
    Height = 15
  end
  object btnHello: TButton
    Left = 24
    Top = 64
    Width = 120
    Height = 29
    Caption = 'Say hello'
    TabOrder = 0
    OnClick = btnHelloClick
  end
end
