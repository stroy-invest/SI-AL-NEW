using System.Upgrade;

codeunit 57283 "SI Prok Log Archive Upgrade"
{
    Subtype = Upgrade;
    Permissions = tabledata "SI Prok Raw API Response" = RD,
                  tabledata "SI Prok Technical API Log" = RI,
                  tabledata "SI Prok Operations Setup" = RM;

    trigger OnUpgradePerCompany()
    var
        UpgradeTag: Codeunit "Upgrade Tag";
    begin
        if UpgradeTag.HasUpgradeTag(GetTag()) then
            exit;

        InitializeRetention();
        MoveIndexResponses();
        // New log copy and original row deletion are in the same upgrade
        // transaction. No Commit, no retention cleanup during migration.
        UpgradeTag.SetUpgradeTag(GetTag());
    end;

    local procedure InitializeRetention()
    var
        Setup: Record "SI Prok Operations Setup";
        Defaults: Record "SI Prok Operations Setup";
    begin
        Defaults.Init();
        if Setup.FindSet(true) then
            repeat
                // These fields are new in 1.1.0.22. Initialize existing rows
                // from the same InitValue values as a fresh setup.
                Setup."Technical Cleanup Enabled" := Defaults."Technical Cleanup Enabled";
                Setup."Technical Retention Days" := Defaults."Technical Retention Days";
                Setup."Cleanup Interval Hours" := Defaults."Cleanup Interval Hours";
                Setup.Modify(false);
            until Setup.Next() = 0;
    end;

    local procedure MoveIndexResponses()
    var
        Source: Record "SI Prok Raw API Response";
        Target: Record "SI Prok Technical API Log";
        RawIn: InStream;
        RawOut: OutStream;
    begin
        Source.SetRange("API Operation", 'GETPRODUCTIONS');
        if Source.FindSet(true) then
            repeat
                Clear(Target);
                Target.Init();
                Target."Source Archive Entry No." := Source."Entry No.";
                Target."Connection Code" := Source."Connection Code";
                Target."Received At" := Source."Received At";
                Target."API Operation" := Source."API Operation";
                Target."Capture Mode" := Source."Capture Mode";
                case Source."Processing Status" of
                    Source."Processing Status"::Received:
                        Target."Processing Status" := Target."Processing Status"::Received;
                    Source."Processing Status"::Processed:
                        Target."Processing Status" := Target."Processing Status"::Processed;
                    Source."Processing Status"::Error:
                        Target."Processing Status" := Target."Processing Status"::Error;
                end;
                Target."Error Message" := Source."Error Message";
                // Preserve bytes, including empty/error payloads; no re-encoding.
                Source.CalcFields("Raw JSON");
                if Source."Raw JSON".HasValue() then begin
                    Source."Raw JSON".CreateInStream(RawIn);
                    Target."Raw JSON".CreateOutStream(RawOut);
                    CopyStream(RawOut, RawIn);
                    Clear(RawOut);
                    Clear(RawIn);
                end;
                Target.Insert(false);
                Source.Delete(false);
            until Source.Next() = 0;
    end;

    local procedure GetTag(): Code[250]
    begin
        exit('SI-PROK-TECHNICAL-LOG-SEPARATION-1.1.0.22');
    end;
}
