unit HL7Bridge.App.TreeFiller;

{ Shows a parsed message as a tree: segment, field, component, sub-component.
  Empty fields are left out to keep the tree short. Original to HL7Bridge. }

interface

uses
  Vcl.ComCtrls,
  HL7Bridge.Core.Message;

{ Replaces the tree's contents. AMessage stays owned by the caller. }
procedure FillTree(ATree: TTreeView; AMessage: THL7Message);

implementation

uses
  System.SysUtils,
  HL7Bridge.Core.Field,
  HL7Bridge.Core.Component,
  HL7Bridge.Core.SubComponent,
  HL7Bridge.Core.Segment;

procedure AddField(ATree: TTreeView; AParent: TTreeNode; const ALabel: string;
  AField: THL7Field; AIsRepetition: Boolean);
var
  Node, CompNode: TTreeNode;
  Rep, J, K: Integer;
  Comp: THL7Component;
  Sub: THL7SubComponent;
begin
  Node := ATree.Items.AddChild(AParent, ALabel + ' = ' + AField.Value);

  // A repetition is shown on its own; it is not split into repetitions again
  if (not AIsRepetition) and AField.HasRepetitions and (AField.Repetitions.Count > 1) then
  begin
    for Rep := 1 to AField.Repetitions.Count do
      AddField(ATree, Node, Format('%s(%d)', [ALabel, Rep]),
        AField.Repetitions[Rep - 1], True);
    Exit;
  end;

  if AField.IsComponentized then
    for J := 1 to AField.Components.Count do
    begin
      Comp := AField.Components[J - 1]; // Delphi lists are 0-based, HL7 paths 1-based
      if Comp.Value = '' then
        Continue;
      CompNode := ATree.Items.AddChild(Node, Format('%s.%d = %s', [ALabel, J, Comp.Value]));
      if Comp.IsSubComponentized then
        for K := 1 to Comp.SubComponents.Count do
        begin
          Sub := Comp.SubComponents[K - 1];
          if Sub.Value <> '' then
            ATree.Items.AddChild(CompNode,
              Format('%s.%d.%d = %s', [ALabel, J, K, Sub.Value]));
        end;
    end;
end;

procedure FillTree(ATree: TTreeView; AMessage: THL7Message);
var
  Seg: THL7Segment;
  SegNode: TTreeNode;
  I: Integer;
  Field: THL7Field;
begin
  ATree.Items.BeginUpdate;
  try
    ATree.Items.Clear;
    for Seg in AMessage.Segments do
    begin
      SegNode := ATree.Items.AddChild(nil, Seg.Name);
      for I := 1 to Seg.Fields.Count do
      begin
        Field := Seg.FieldAt(I);
        if (Field = nil) or (Field.Value = '') then
          Continue;
        AddField(ATree, SegNode, Format('%s.%d', [Seg.Name, I]), Field, False);
      end;
      SegNode.Expand(False); // show the fields; components stay folded
    end;
  finally
    ATree.Items.EndUpdate;
  end;
end;

end.
