object MainForm: TMainForm
  Left = 0
  Top = 0
  Caption = 'HL7Bridge'
  ClientHeight = 640
  ClientWidth = 900
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  TextHeight = 15
  object lblTitle: TLabel
    Left = 12
    Top = 8
    Caption = 'HL7Bridge: paste an HL7 v2 message'
    Font.Height = -16
    Font.Style = [fsBold]
    ParentFont = False
  end
  object lblDisclaimer: TLabel
    Left = 12
    Top = 30
    Caption = 'Learning port of Efferent HL7-V2 (MIT). Invented sample data only. Not a medical device.'
  end
  object memoInput: TMemo
    Left = 0
    Top = 52
    Width = 900
    Height = 170
    Align = alTop
    Font.Name = 'Consolas'
    Font.Height = -12
    ScrollBars = ssBoth
    TabOrder = 0
    WordWrap = False
  end
  object pnlButtons: TPanel
    Left = 0
    Top = 222
    Width = 900
    Height = 40
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 1
    object lblStatus: TLabel
      Left = 340
      Top = 12
      Caption = ''
    end
    object btnLoad: TButton
      Left = 12
      Top = 6
      Width = 100
      Height = 28
      Caption = 'Load file...'
      TabOrder = 0
      OnClick = btnLoadClick
    end
    object btnParse: TButton
      Left = 118
      Top = 6
      Width = 100
      Height = 28
      Caption = 'Parse'
      TabOrder = 1
      OnClick = btnParseClick
    end
    object btnClear: TButton
      Left = 224
      Top = 6
      Width = 100
      Height = 28
      Caption = 'Clear'
      TabOrder = 2
      OnClick = btnClearClick
    end
  end
  object pnlBody: TPanel
    Left = 0
    Top = 262
    Width = 900
    Height = 378
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 2
    object tvMessage: TTreeView
      Left = 0
      Top = 0
      Width = 480
      Height = 378
      Align = alLeft
      Indent = 19
      ReadOnly = True
      TabOrder = 0
    end
    object splitBody: TSplitter
      Left = 480
      Top = 0
      Width = 5
      Height = 378
    end
    object pnlRight: TPanel
      Left = 485
      Top = 0
      Width = 415
      Height = 378
      Align = alClient
      BevelOuter = bvNone
      TabOrder = 2
      object gbPatient: TGroupBox
        Left = 8
        Top = 0
        Width = 400
        Height = 190
        Caption = ' Message and patient '
        TabOrder = 0
        object lblControlIdCaption: TLabel
          Left = 12
          Top = 24
          Caption = 'MSH.10 control id'
        end
        object lblControlId: TLabel
          Left = 160
          Top = 24
          Caption = ''
          Font.Style = [fsBold]
        end
        object lblTypeCaption: TLabel
          Left = 12
          Top = 50
          Caption = 'MSH.9 message type'
        end
        object lblType: TLabel
          Left = 160
          Top = 50
          Caption = ''
          Font.Style = [fsBold]
        end
        object lblPatientIdCaption: TLabel
          Left = 12
          Top = 76
          Caption = 'PID.3 patient id'
        end
        object lblPatientId: TLabel
          Left = 160
          Top = 76
          Caption = ''
          Font.Style = [fsBold]
        end
        object lblFamilyCaption: TLabel
          Left = 12
          Top = 102
          Caption = 'PID.5.1 family name'
        end
        object lblFamily: TLabel
          Left = 160
          Top = 102
          Caption = ''
          Font.Style = [fsBold]
        end
        object lblGivenCaption: TLabel
          Left = 12
          Top = 128
          Caption = 'PID.5.2 given name'
        end
        object lblGiven: TLabel
          Left = 160
          Top = 128
          Caption = ''
          Font.Style = [fsBold]
        end
        object lblBirthCaption: TLabel
          Left = 12
          Top = 154
          Caption = 'PID.7 birth date'
        end
        object lblBirth: TLabel
          Left = 160
          Top = 154
          Caption = ''
          Font.Style = [fsBold]
        end
      end
      object gbPath: TGroupBox
        Left = 8
        Top = 200
        Width = 400
        Height = 110
        Caption = ' Read a value by path (for example PID.5.1) '
        TabOrder = 1
        object lblPathResult: TLabel
          Left = 12
          Top = 74
          Caption = ''
        end
        object edtPath: TEdit
          Left = 12
          Top = 30
          Width = 200
          Height = 23
          TabOrder = 0
          Text = 'PID.5.1'
        end
        object btnLookup: TButton
          Left = 224
          Top = 28
          Width = 100
          Height = 28
          Caption = 'Read'
          TabOrder = 1
          OnClick = btnLookupClick
        end
      end
    end
  end
  object dlgOpen: TOpenDialog
    Filter = 'HL7 files (*.hl7)|*.hl7|All files (*.*)|*.*'
    Left = 840
    Top = 8
  end
end
