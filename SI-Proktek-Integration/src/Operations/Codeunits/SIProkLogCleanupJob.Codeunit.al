codeunit 57281 "SI Prok Log Cleanup Job"
{
    TableNo = "Job Queue Entry";

    trigger OnRun()
    var
        Setup: Record "SI Prok Operations Setup";
        LogMgt: Codeunit "SI Prok Technical Log Mgt.";
        ConnectionCode: Code[50];
    begin
        if (Rec."Parameter String" = '') or (StrLen(Rec."Parameter String") > MaxStrLen(ConnectionCode)) then
            Error('Job Queue очищення Proktek: Parameter String має містити код профілю.');
        ConnectionCode := CopyStr(Rec."Parameter String", 1, MaxStrLen(ConnectionCode));
        if not Setup.Get(ConnectionCode) then
            exit;
        if not Setup."Technical Cleanup Enabled" then
            exit;

        // Cleanup is independent from the sync job and calls no MES API.
        LogMgt.CleanupByRetention(ConnectionCode);
    end;
}
