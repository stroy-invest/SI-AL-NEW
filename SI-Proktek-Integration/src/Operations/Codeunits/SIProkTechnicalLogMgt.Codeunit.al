codeunit 57280 "SI Prok Technical Log Mgt."
{
    Permissions = tabledata "SI Prok Technical API Log" = RIMD;

    procedure WriteIndex(ConnectionCode: Code[50]; Mode: Enum "SI Prok Capture Mode"; ResponseText: Text; Succeeded: Boolean; FailureText: Text)
    var
        Log: Record "SI Prok Technical API Log";
    begin
        Log.Init();
        Log."Received At" := CurrentDateTime();
        Log."Connection Code" := ConnectionCode;
        Log."API Operation" := 'GETPRODUCTIONS';
        Log."Capture Mode" := Mode;
        if Succeeded then
            Log."Processing Status" := Log."Processing Status"::Processed
        else begin
            Log."Processing Status" := Log."Processing Status"::Error;
            if FailureText = '' then
                FailureText := 'Не вдалося обробити GetProductions.';
            Log."Error Message" := CopyStr(FailureText, 1, MaxStrLen(Log."Error Message"));
        end;
        Log.SetRaw(ResponseText);
        Log.Insert(true);
    end;

    procedure GetRetentionDays(ConnectionCode: Code[50]): Integer
    var
        Setup: Record "SI Prok Operations Setup";
    begin
        // Manual cleanup also works for historic profiles without setup.
        // InitValue defines the same default as a newly created setup record.
        if not Setup.Get(ConnectionCode) then
            Setup.Init();
        if Setup."Technical Retention Days" < 1 then
            Error('Термін зберігання технічного журналу має бути не менше одного дня.');
        exit(Setup."Technical Retention Days");
    end;

    procedure GetRetentionCutoff(ConnectionCode: Code[50]): DateTime
    begin
        exit(CreateDateTime(Today - GetRetentionDays(ConnectionCode), 000000T));
    end;

    procedure CleanupByRetention(ConnectionCode: Code[50]): Integer
    begin
        exit(CleanupBefore(ConnectionCode, GetRetentionCutoff(ConnectionCode)));
    end;

    procedure CleanupBefore(ConnectionCode: Code[50]; Cutoff: DateTime): Integer
    var
        Log: Record "SI Prok Technical API Log";
    begin
        if Cutoff = 0DT then
            Error('Не визначено дату очищення технічного журналу.');
        SetProfile(Log, ConnectionCode);
        Log.SetFilter("Received At", '<%1', Cutoff);
        exit(DeleteFiltered(Log));
    end;

    procedure CleanupPeriod(ConnectionCode: Code[50]; DateFrom: Date; DateTo: Date): Integer
    var
        Log: Record "SI Prok Technical API Log";
    begin
        if (DateFrom = 0D) or (DateTo = 0D) or (DateTo < DateFrom) then
            Error('Вкажіть коректний період очищення (дата з / дата по).');
        SetProfile(Log, ConnectionCode);
        Log.SetFilter("Received At", '>=%1&<%2', CreateDateTime(DateFrom, 000000T), CreateDateTime(DateTo + 1, 000000T));
        exit(DeleteFiltered(Log));
    end;

    local procedure SetProfile(var Log: Record "SI Prok Technical API Log"; ConnectionCode: Code[50])
    begin
        if ConnectionCode = '' then
            Error('Виберіть профіль Proktek для очищення.');
        Log.SetCurrentKey("Connection Code", "Received At");
        Log.SetRange("Connection Code", ConnectionCode);
    end;

    local procedure DeleteFiltered(var Log: Record "SI Prok Technical API Log"): Integer
    var
        Deleted: Integer;
    begin
        // The only physical table affected by either cleanup path is 57280.
        // Count actual deleted rows. No commits or business-table side effects.
        if Log.FindSet(true) then
            repeat
                Log.Delete(false);
                Deleted += 1;
            until Log.Next() = 0;
        exit(Deleted);
    end;
}
