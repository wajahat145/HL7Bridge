unit HL7Bridge.Tests.Smoke;

{ Proves the DUnitX harness builds, runs and reports. Delete this unit once the
  first real fixture exists (day 2). }

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSmokeTests = class
  public
    [Test]
    procedure Harness_AssertsAndPasses;
  end;

implementation

procedure TSmokeTests.Harness_AssertsAndPasses;
begin
  Assert.AreEqual(4, 2 + 2);
end;

initialization
  TDUnitX.RegisterTestFixture(TSmokeTests);

end.
