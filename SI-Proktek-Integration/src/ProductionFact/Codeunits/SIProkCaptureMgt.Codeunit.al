codeunit 57094 "SI Prok Capture Mgt."
{
    procedure Capture(DateFrom: Date; DateTo: Date; ConnectionCode: Code[50]; var Imported: Integer; var Existing: Integer; var Failed: Integer)
    var
        Conflicts: Integer;
    begin
        // Retain the established Test entry point and its error counter.
        CaptureWithMode(DateFrom, DateTo, ConnectionCode, Enum::"SI Prok Capture Mode"::Normal,
            Imported, Existing, Conflicts, Failed);
        Failed += Conflicts;
    end;

    procedure CaptureWithMode(DateFrom: Date; DateTo: Date; ConnectionCode: Code[50]; Mode: Enum "SI Prok Capture Mode"; var Imported: Integer; var Existing: Integer; var Conflicts: Integer; var Failed: Integer)
    var
        Pending: Integer;
    begin
        CaptureWithModeAndPending(DateFrom, DateTo, ConnectionCode, Mode, Imported, Existing, Conflicts, Failed, Pending);
    end;

    procedure CaptureWithModeAndPending(DateFrom: Date; DateTo: Date; ConnectionCode: Code[50]; Mode: Enum "SI Prok Capture Mode"; var Imported: Integer; var Existing: Integer; var Conflicts: Integer; var Failed: Integer; var Pending: Integer)
    begin
        CaptureInternal(DateFrom, DateTo, ConnectionCode, Mode, false, false, Imported, Existing, Conflicts, Failed, Pending);
    end;

    procedure CaptureRefresh(DateFrom: Date; DateTo: Date; ConnectionCode: Code[50]; var Imported: Integer; var Existing: Integer; var Conflicts: Integer; var Failed: Integer)
    var
        Pending: Integer;
    begin
        CaptureRefreshAndPending(DateFrom, DateTo, ConnectionCode, Imported, Existing, Conflicts, Failed, Pending);
    end;

    procedure CaptureRefreshAndPending(DateFrom: Date; DateTo: Date; ConnectionCode: Code[50]; var Imported: Integer; var Existing: Integer; var Conflicts: Integer; var Failed: Integer; var Pending: Integer)
    begin
        CaptureInternal(DateFrom, DateTo, ConnectionCode, Enum::"SI Prok Capture Mode"::Normal, true, false, Imported, Existing, Conflicts, Failed, Pending);
    end;

    // Only the scheduled sync extends the requested date range with durable
    // pending UUIDs. Explicit date-range UI requests retain their filter.
    procedure CaptureScheduled(DateFrom: Date; DateTo: Date; ConnectionCode: Code[50]; var Imported: Integer; var Existing: Integer; var Conflicts: Integer; var Failed: Integer; var Pending: Integer)
    begin
        CaptureInternal(DateFrom, DateTo, ConnectionCode, Enum::"SI Prok Capture Mode"::Normal, false, true, Imported, Existing, Conflicts, Failed, Pending);
    end;

    // Retrieve only the Production UUID selected by the user. The original
    // archived Material Config is used to retain historical hopper identity.
    // This does not call GetProductions or the normal intake worker.
    procedure FetchDetailForActualization(Fact: Record "SI Prok Production Fact"; Original: Record "SI Prok Raw API Response"; var Archive: Record "SI Prok Raw API Response")
    var
        Connection: Record "SI Prok Connection";
        Config: Record "SI Prok Raw API Response";
        ProviderContext: Codeunit "SI EDS Provider Context";
        ExportMgt: Codeunit "SI Prok Production Export Mgt.";
        ScopeToken: Guid;
        EntCodes: Dictionary of [Text, Text];
        MaterialUuids: Dictionary of [Text, Text];
        MaterialNames: Dictionary of [Text, Text];
        FailureText: Text;
        UuidText: Text;
    begin
        Fact.TestField("Connection Code");
        if (Fact."Capture Mode" <> Fact."Capture Mode"::Normal) or IsNullGuid(Fact."Production UUID") then
            Error('Некоректний виробничий факт для актуалізації.');
        if (Original."Production Fact Entry No." <> Fact."Entry No.") or
           (Original."Connection Code" <> Fact."Connection Code") or
           (Original."Capture Mode" <> Fact."Capture Mode") or
           (UpperCase(Original."API Operation") <> 'GETPRODUCTIONDETAILS') then
            Error('Первинний архів не відповідає факту.');
        if not Config.Get(Original."Config Archive Entry No.") then
            Error('Не знайдено первинну конфігурацію матеріалів для факту.');
        if (Config."Connection Code" <> Fact."Connection Code") or
           (Config."Capture Mode" <> Fact."Capture Mode") or
           (UpperCase(Config."API Operation") <> 'GETMATERIALSCONFIG') or
           (Config."Entry No." >= Original."Entry No.") or
           (Config."Processing Status" <> Config."Processing Status"::Processed) then
            Error('Первинна конфігурація матеріалів не пройшла перевірку.');
        ClearLastError();
        if not ExportMgt.TryParseCaptureMaterialConfigResponse(Config.GetRaw(), EntCodes, MaterialUuids, MaterialNames) then
            Error('Не вдалося прочитати первинну конфігурацію матеріалів: %1', GetLastErrorText());

        Connection.Get(Fact."Connection Code");
        UuidText := LowerCase(Format(Fact."Production UUID", 0, 4));
        ProviderContext.BeginScope(Connection."EDS Service Code", Connection."EDS Provider Code", ScopeToken);
        ClearLastError();
        if not TryFetchActualizationDetail(Connection, Fact, UuidText, Config."Entry No.", EntCodes, MaterialUuids, MaterialNames, Archive) then begin
            FailureText := GetLastErrorText();
            if FailureText = '' then
                FailureText := 'Не вдалося отримати деталі вибраного факту.';
            if not TryEndProviderScope(ScopeToken) then
                Error('%1\Provider Context cleanup: %2', FailureText, GetLastErrorText());
            Error('%1', FailureText);
        end;
        if not TryEndProviderScope(ScopeToken) then
            Error('Не вдалося відновити Provider Context: %1', GetLastErrorText());
    end;

    [TryFunction]
    local procedure TryFetchActualizationDetail(var Connection: Record "SI Prok Connection"; Fact: Record "SI Prok Production Fact"; UuidText: Text; ConfigEntryNo: Integer; EntCodes: Dictionary of [Text, Text]; MaterialUuids: Dictionary of [Text, Text]; MaterialNames: Dictionary of [Text, Text]; var Archive: Record "SI Prok Raw API Response")
    var
        DetailText: Text;
        Canonical: Text;
        FailureText: Text;
    begin
        ClearLastError();
        if not TryGetDetails(Connection, UuidText, DetailText) then begin
            FailureText := GetLastErrorText();
            if FailureText = '' then
                FailureText := 'GetProductionDetails завершився невизначеною помилкою.';
        end;
        ArchiveResponse(Connection.Code, 'GetProductionDetails', UuidText, DetailText, Fact."Capture Mode", Archive);
        Archive."Production Fact Entry No." := Fact."Entry No.";
        Archive."Config Archive Entry No." := ConfigEntryNo;
        Archive.Modify(true);
        Commit(); // Preserve raw evidence, even on parser error or user cancellation.
        if FailureText <> '' then begin
            MarkError(Archive, FailureText);
            Commit();
            Error('Не вдалося отримати деталі вибраного факту: %1', FailureText);
        end;
        ClearLastError();
        if not TryBuildCanonical(DetailText, UuidText, EntCodes, MaterialUuids, MaterialNames, Canonical) then begin
            FailureText := GetLastErrorText();
            MarkError(Archive, FailureText);
            Commit();
            Error('Не вдалося обробити деталі вибраного факту: %1', FailureText);
        end;
        Archive.SetRecoveryCanonical(Canonical);
        Archive."Intake Result" := Archive."Intake Result"::NotEvaluated;
        Archive."Error Message" := CopyStr(
            StrSubstNo('Окреме отримання факту BC №%1 для ручної актуалізації. Первинна конфігурація №%2.', Fact."Entry No.", ConfigEntryNo),
            1, MaxStrLen(Archive."Error Message"));
        MarkProcessed(Archive);
        Commit(); // No fact writes have taken place.
    end;

    local procedure CaptureInternal(DateFrom: Date; DateTo: Date; ConnectionCode: Code[50]; Mode: Enum "SI Prok Capture Mode"; ForceRefresh: Boolean; IncludeDeferred: Boolean; var Imported: Integer; var Existing: Integer; var Conflicts: Integer; var Failed: Integer; var Pending: Integer)
    var
        Connection: Record "SI Prok Connection";
        ProviderContext: Codeunit "SI EDS Provider Context";
        ScopeToken: Guid;
        FailureText: Text;
    begin
        Clear(Imported);
        Clear(Existing);
        Clear(Conflicts);
        Clear(Failed);
        Clear(Pending);
        if (DateFrom = 0D) or (DateTo = 0D) or (DateFrom > DateTo) then
            Error('Некоректний період отримання.');
        Connection.Get(ConnectionCode);
        ProviderContext.BeginScope(Connection."EDS Service Code", Connection."EDS Provider Code", ScopeToken);
        ClearLastError();
        if not TryCaptureCore(DateFrom, DateTo, Connection, Mode, ForceRefresh, IncludeDeferred, Imported, Existing, Conflicts, Failed, Pending) then begin
            // Preserve the original error before cleanup can affect LastError.
            FailureText := GetLastErrorText();
            if FailureText = '' then
                FailureText := 'Capture завершився невизначеною помилкою.';
            if not TryEndProviderScope(ScopeToken) then
                Error('%1\\Provider Context cleanup: %2', FailureText, GetLastErrorText());
            // TryFunction does not roll back writes. This Error rolls back any
            // remaining uncommitted work; earlier raw/worker commits stay durable.
            Error('%1', FailureText);
        end;
        if not TryEndProviderScope(ScopeToken) then
            Error('Не вдалося відновити Provider Context: %1', GetLastErrorText());
    end;

    [TryFunction]
    local procedure TryCaptureCore(DateFrom: Date; DateTo: Date; Connection: Record "SI Prok Connection"; Mode: Enum "SI Prok Capture Mode"; ForceRefresh: Boolean; IncludeDeferred: Boolean; var Imported: Integer; var Existing: Integer; var Conflicts: Integer; var Failed: Integer; var Pending: Integer)
    var
        ExportMgt: Codeunit "SI Prok Production Export Mgt.";
        Worker: Codeunit "SI Prok Fact Intake Worker";
        Uuids: List of [Text];
        PageUuids: List of [Text];
        PendingUuids: List of [Text];
        Seen: Dictionary of [Text, Boolean];
        Uuid: Text;
        ResponseText: Text;
        DetailText: Text;
        Canonical: Text;
        ErrorText: Text;
        PageNo: Integer;
        TotalPages: Integer;
        Archive: Record "SI Prok Raw API Response";
        TechnicalLogMgt: Codeunit "SI Prok Technical Log Mgt.";
        ConfigurationArchive: Record "SI Prok Raw API Response";
        ConfigurationResponse: Text;
        ConfigurationArchiveEntryNo: Integer;
        DetailNo: Integer;
        EntCodes: Dictionary of [Text, Text];
        MaterialUuids: Dictionary of [Text, Text];
        MaterialNames: Dictionary of [Text, Text];
        ConfigError: Text;
        ReuseArchive: Boolean;
        WorkerConfigEntryNo: Integer;
        Completed: Boolean;
        CompletionReason: Text;
    begin
        // This boundary catches errors for scope cleanup, not for rollback.
        // Fact/material writes remain in the Boolean Run worker below.
        PageNo := 1;
        repeat
            Clear(ResponseText);
            ClearLastError();
            if not TryGetPage(Connection, DateFrom, DateTo, PageNo, ResponseText) then begin
                ErrorText := GetLastErrorText();
                TechnicalLogMgt.WriteIndex(Connection.Code, Mode, ResponseText, false,
                    'Не вдалося отримати індекс виробництва. ' + ErrorText);
                Commit();
                Failed += 1;
                exit;
            end;
            Clear(PageUuids);
            ClearLastError();
            if not TryParseIndex(ResponseText, PageUuids, TotalPages) then begin
                ErrorText := GetLastErrorText();
                TechnicalLogMgt.WriteIndex(Connection.Code, Mode, ResponseText, false, ErrorText);
                Commit();
                Failed += 1;
                exit;
            end;
            // The list is technical evidence only. Record the final status in
            // one write; cleanup cannot delete a row while it is being updated.
            TechnicalLogMgt.WriteIndex(Connection.Code, Mode, ResponseText, true, '');
            Commit();
            foreach Uuid in PageUuids do
                if not Seen.ContainsKey(LowerCase(Uuid)) then begin
                    Seen.Add(LowerCase(Uuid), true);
                    Uuids.Add(Uuid);
                end;
            PageNo += 1;
        until PageNo > TotalPages;
        if IncludeDeferred then
            AppendDeferredUuids(Connection.Code, Mode, Seen, Uuids);
        foreach Uuid in Uuids do
            if (Mode = Mode::Normal) and not ForceRefresh and IsAcceptedFact(Connection.Code, Uuid, Mode) then begin
                Existing += 1;
                ClearDeferred(Connection.Code, Mode, Uuid);
            end else
                PendingUuids.Add(Uuid);
        Commit(); // Retire any deferred UUID already accepted by another session.
        if PendingUuids.Count() = 0 then
            exit;
        ClearLastError();
        if not ExportMgt.TryGetCaptureMaterialConfigResponse(Connection, ConfigurationResponse) then
            ConfigError := GetLastErrorText();
        // Archive the real API response, not a reconstructed configuration.
        ArchiveResponse(Connection.Code, 'GetMaterialsConfig', '', ConfigurationResponse, Mode, ConfigurationArchive);
        ConfigurationArchiveEntryNo := ConfigurationArchive."Entry No.";
        Commit(); // Config evidence survives parser/fact errors.
        if ConfigError = '' then begin
            ClearLastError();
            if not ExportMgt.TryParseCaptureMaterialConfigResponse(
                ConfigurationResponse, EntCodes, MaterialUuids, MaterialNames) then
                ConfigError := GetLastErrorText();
        end;
        if ConfigError <> '' then begin
            Clear(EntCodes);
            Clear(MaterialUuids);
            Clear(MaterialNames);
            MarkError(ConfigurationArchive, ConfigError);
        end else
            MarkProcessed(ConfigurationArchive);
        // Material Config/auth may have written session state. The isolated
        // worker must always be called outside an open write transaction.
        Commit();
        foreach Uuid in PendingUuids do begin
            // Recheck after configuration retrieval; another capture may have finished.
            if (Mode = Mode::Normal) and not ForceRefresh and IsAcceptedFact(Connection.Code, Uuid, Mode) then begin
                Existing += 1;
                ClearDeferred(Connection.Code, Mode, Uuid);
                Commit();
                continue;
            end;
            Clear(Canonical);
            ReuseArchive := false;
            WorkerConfigEntryNo := ConfigurationArchiveEntryNo;
            if (Mode = Mode::Normal) and not ForceRefresh and not HasDeferred(Connection.Code, Mode, Uuid) then
                ReuseArchive := FindRetryArchive(Connection.Code, Uuid, Mode, Archive, Canonical);
            if ReuseArchive then begin
                // A historic retry archive may predate this completion gate.
                // Never replay a stale incomplete snapshot; query the same UUID now.
                Clear(Completed);
                Clear(CompletionReason);
                if not TryReadCompletion(Archive.GetRaw(), Uuid, Completed, CompletionReason) then
                    ReuseArchive := false
                else
                    ReuseArchive := Completed;
            end;
            if ReuseArchive then
                WorkerConfigEntryNo := Archive."Config Archive Entry No."
            else begin
                if DetailNo > 0 then
                    Sleep(600);
                DetailNo += 1;
                Clear(DetailText);
                ClearLastError();
                if not TryGetDetails(Connection, Uuid, DetailText) then begin
                    ErrorText := GetLastErrorText();
                    ArchiveResponse(Connection.Code, 'GetProductionDetails', Uuid, DetailText, Mode, Archive);
                    MarkError(Archive, 'Не вдалося отримати деталі виробництва. ' + ErrorText);
                    Commit();
                    Failed += 1;
                    continue;
                end;
                ArchiveResponse(Connection.Code, 'GetProductionDetails', Uuid, DetailText, Mode, Archive);
                Archive."Config Archive Entry No." := ConfigurationArchiveEntryNo;
                Archive.Modify(true);
                Commit();
                // Gate before canonical creation, material parsing and any fact write.
                // Manual MES mode is deliberately not checked.
                Clear(Completed);
                Clear(CompletionReason);
                ClearLastError();
                if not TryReadCompletion(DetailText, Uuid, Completed, CompletionReason) then begin
                    MarkError(Archive, GetLastErrorText());
                    Commit();
                    Failed += 1;
                    continue;
                end;
                if not Completed then begin
                    MarkDeferred(Archive, CompletionReason);
                    Commit();
                    Pending += 1;
                    continue;
                end;
                Clear(Canonical);
                ClearLastError();
                if not TryBuildCanonical(DetailText, Uuid, EntCodes, MaterialUuids, MaterialNames, Canonical) then begin
                    MarkError(Archive, GetLastErrorText());
                    Commit();
                    Failed += 1;
                    continue;
                end;
                Archive.SetRecoveryCanonical(Canonical);
                Archive."Config Archive Entry No." := ConfigurationArchiveEntryNo;
                Archive.Modify(true);
                Commit();
            end;
            Clear(Worker);
            Worker.SetCanonical(Canonical);
            Worker.SetConfigurationArchive(WorkerConfigEntryNo);
            ClearLastError();
            if not Worker.Run(Archive) then begin
                ErrorText := GetLastErrorText();
                Archive.Get(Archive."Entry No.");
                MarkError(Archive, ErrorText);
                Commit();
                Failed += 1;
                continue;
            end;
            Archive.Get(Archive."Entry No.");
            case Archive."Intake Result" of
                Archive."Intake Result"::Imported:
                    begin
                        Imported += 1;
                        ClearDeferred(Connection.Code, Mode, Uuid);
                    end;
                Archive."Intake Result"::Existing:
                    begin
                        Existing += 1;
                        ClearDeferred(Connection.Code, Mode, Uuid);
                    end;
                Archive."Intake Result"::Conflict:
                    begin
                        Conflicts += 1;
                        if IsAcceptedFact(Connection.Code, Uuid, Mode) then
                            ClearDeferred(Connection.Code, Mode, Uuid);
                    end;
                else Failed += 1;
            end;
            if (ConfigError <> '') and not ReuseArchive then begin
                Archive."Error Message" := CopyStr(
                    Archive."Error Message" + ' Material Config недоступний; використано fallback. ' + ConfigError,
                    1, MaxStrLen(Archive."Error Message"));
                Archive.Modify(true);
            end;
            Commit();
        end;
    end;

    // Vendor contract: completion is determined exclusively by inequality
    // of the two provided timestamps. 'otomatik' is not used as a filter.
    [TryFunction]
    local procedure TryReadCompletion(Payload: Text; ExpectedUuid: Text; var Completed: Boolean; var Reason: Text)
    var
        Root: JsonObject;
        Production: JsonObject;
        Token: JsonToken;
        ActualUuid: Guid;
        RequestedUuid: Guid;
        StartedAt: Text;
        FinishedAt: Text;
    begin
        Clear(Completed);
        Clear(Reason);
        if not Root.ReadFrom(Payload) then
            Error('Не вдалося прочитати JSON GetProductionDetails.');
        if LowerCase(ReadValue(Root, 'responseStatus')) <> 'true' then
            Error('GetProductionDetails не підтвердив успішну відповідь: %1', ReadValue(Root, 'responseMessage'));
        if not Root.Get('production', Token) or not Token.IsObject() then
            Error('У відповіді GetProductionDetails відсутній об’єкт production.');
        Production := Token.AsObject();
        if not Evaluate(RequestedUuid, ExpectedUuid) or IsNullGuid(RequestedUuid) then
            Error('Некоректний запитаний Production UUID.');
        if not Evaluate(ActualUuid, ReadValue(Production, 'uuid')) or (ActualUuid <> RequestedUuid) then
            Error('GetProductionDetails повернув інший Production UUID.');
        StartedAt := ReadValue(Production, 'baslangic_saati');
        FinishedAt := ReadValue(Production, 'bitis_saati');
        if (StartedAt = '') or (FinishedAt = '') then begin
            Reason := 'Очікування завершення: MES ще не передав обидва часові реквізити виробництва.';
            exit;
        end;
        Completed := StartedAt <> FinishedAt;
        if not Completed then
            Reason := 'Очікування завершення: bitis_saati = baslangic_saati.';
    end;

    local procedure ReadValue(Root: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        if Root.Get(Name, Token) and Token.IsValue() then
            if not Token.AsValue().IsNull() then
                exit(Token.AsValue().AsText());
        exit('');
    end;

    local procedure MarkDeferred(var Archive: Record "SI Prok Raw API Response"; Reason: Text)
    var
        Awaiting: Boolean;
    begin
        Awaiting := not IsAcceptedFact(Archive."Connection Code", Archive."Production UUID", Archive."Capture Mode");
        // Historical archive rows keep their original intake result; only the
        // newest waiting row is used as the durable retry marker.
        ClearDeferred(Archive."Connection Code", Archive."Capture Mode", Archive."Production UUID");
        Archive."Intake Result" := Archive."Intake Result"::PendingCompletion;
        Archive."Processing Status" := Archive."Processing Status"::Processed;
        Archive."Error Message" := CopyStr(Reason, 1, MaxStrLen(Archive."Error Message"));
        Archive."Awaiting Completion" := Awaiting;
        Archive.Modify(true);
    end;

    local procedure FilterDeferred(var Archive: Record "SI Prok Raw API Response"; ConnectionCode: Code[50]; Mode: Enum "SI Prok Capture Mode")
    begin
        Archive.Reset();
        Archive.SetRange("Connection Code", ConnectionCode);
        Archive.SetRange("Capture Mode", Mode);
        Archive.SetRange("API Operation", 'GETPRODUCTIONDETAILS');
        Archive.SetRange("Awaiting Completion", true);
    end;

    local procedure HasDeferred(ConnectionCode: Code[50]; Mode: Enum "SI Prok Capture Mode"; Uuid: Text): Boolean
    var
        Archive: Record "SI Prok Raw API Response";
    begin
        FilterDeferred(Archive, ConnectionCode, Mode);
        Archive.SetRange("Production UUID", Uuid);
        exit(not Archive.IsEmpty());
    end;

    local procedure ClearDeferred(ConnectionCode: Code[50]; Mode: Enum "SI Prok Capture Mode"; Uuid: Text)
    var
        Archive: Record "SI Prok Raw API Response";
    begin
        FilterDeferred(Archive, ConnectionCode, Mode);
        Archive.SetRange("Production UUID", Uuid);
        if not Archive.IsEmpty() then
            Archive.ModifyAll("Awaiting Completion", false);
    end;

    local procedure AppendDeferredUuids(ConnectionCode: Code[50]; Mode: Enum "SI Prok Capture Mode"; var Seen: Dictionary of [Text, Boolean]; var Uuids: List of [Text])
    var
        Archive: Record "SI Prok Raw API Response";
        Uuid: Text;
    begin
        FilterDeferred(Archive, ConnectionCode, Mode);
        if Archive.FindSet() then
            repeat
                Uuid := Archive."Production UUID";
                if (Uuid <> '') and not Seen.ContainsKey(LowerCase(Uuid)) then begin
                    Seen.Add(LowerCase(Uuid), true);
                    Uuids.Add(Uuid);
                end;
            until Archive.Next() = 0;
    end;

    local procedure IsAcceptedFact(ConnectionCode: Code[50]; UuidText: Text; Mode: Enum "SI Prok Capture Mode"): Boolean
    var
        Fact: Record "SI Prok Production Fact";
        Uuid: Guid;
    begin
        if not Evaluate(Uuid, UuidText) then
            exit(false);
        Fact.SetRange("Production UUID", Uuid);
        Fact.SetRange("Connection Code", ConnectionCode);
        Fact.SetRange("Capture Mode", Mode);
        exit(not Fact.IsEmpty());
    end;

    local procedure FindRetryArchive(ConnectionCode: Code[50]; UuidText: Text; Mode: Enum "SI Prok Capture Mode"; var Archive: Record "SI Prok Raw API Response"; var Canonical: Text): Boolean
    var
        ExpectedUuid: Guid;
        ArchivedUuid: Guid;
    begin
        if not Evaluate(ExpectedUuid, UuidText) then
            exit(false);
        Archive.Reset();
        Archive.SetRange("Connection Code", ConnectionCode);
        Archive.SetRange("Capture Mode", Mode);
        Archive.SetRange("API Operation", 'GETPRODUCTIONDETAILS');
        Archive.SetFilter("Processing Status", '%1|%2', Archive."Processing Status"::Error, Archive."Processing Status"::Received);
        if Archive.FindLast() then
            repeat
                if Evaluate(ArchivedUuid, Archive."Production UUID") then
                    if ArchivedUuid = ExpectedUuid then begin
                        Canonical := Archive.GetRecoveryCanonical();
                        if Canonical <> '' then
                            exit(true);
                    end;
            until Archive.Next(-1) = 0;
        exit(false);
    end;

    [TryFunction]
    local procedure TryEndProviderScope(ScopeToken: Guid)
    var
        ProviderContext: Codeunit "SI EDS Provider Context";
    begin
        ProviderContext.EndScope(ScopeToken);
    end;

    [TryFunction]
    local procedure TryGetPage(var Connection: Record "SI Prok Connection"; DateFrom: Date; DateTo: Date; PageNo: Integer; var Payload: Text)
    var
        Productions: Codeunit "SI Prok Productions";
    begin
        Productions.GetPage(Connection, DateFrom, DateTo, 100, PageNo, false, true, Payload);
    end;

    local procedure ArchiveResponse(ConnectionCode: Code[50]; Operation: Code[50]; Uuid: Text; Payload: Text; Mode: Enum "SI Prok Capture Mode"; var Archive: Record "SI Prok Raw API Response")
    begin
        Clear(Archive);
        Archive.Init();
        Archive."Connection Code" := ConnectionCode;
        Archive."API Operation" := Operation;
        Archive."Production UUID" := CopyStr(Uuid, 1, MaxStrLen(Archive."Production UUID"));
        Archive."Capture Mode" := Mode;
        Archive.SetRaw(Payload);
        Archive.Insert(true);
    end;

    local procedure MarkProcessed(var Archive: Record "SI Prok Raw API Response")
    begin
        Archive."Processing Status" := Archive."Processing Status"::Processed;
        Archive.Modify(true);
    end;

    local procedure MarkError(var Archive: Record "SI Prok Raw API Response"; ErrorText: Text)
    begin
        Archive."Intake Result" := Archive."Intake Result"::Error;
        Archive."Processing Status" := Archive."Processing Status"::Error;
        Archive."Error Message" := CopyStr(ErrorText, 1, MaxStrLen(Archive."Error Message"));
        Archive.Modify(true);
    end;

    [TryFunction]
    local procedure TryParseIndex(Payload: Text; var Uuids: List of [Text]; var Pages: Integer)
    var
        ExportMgt: Codeunit "SI Prok Production Export Mgt.";
        Root: JsonObject;
        Token: JsonToken;
    begin
        ExportMgt.GetProductionUuidsFromRaw(Payload, Uuids);
        Pages := 1;
        if Root.ReadFrom(Payload) and Root.Get('totalpages', Token) and Token.IsValue() then
            Pages := Token.AsValue().AsInteger();
        if Pages < 1 then Pages := 1;
    end;

    [TryFunction]
    local procedure TryGetDetails(var Connection: Record "SI Prok Connection"; Uuid: Text; var Payload: Text)
    var Productions: Codeunit "SI Prok Productions";
    begin
        Productions.GetDetails(Connection, Uuid, false, Payload);
    end;

    [TryFunction]
    local procedure TryBuildCanonical(
        Payload: Text;
        Uuid: Text;
        EntCodes: Dictionary of [Text, Text];
        MaterialUuids: Dictionary of [Text, Text];
        MaterialNames: Dictionary of [Text, Text];
        var Canonical: Text)
    var
        ExportMgt: Codeunit "SI Prok Production Export Mgt.";
    begin
        // Parsing only: fact/material writes belong to the transactional worker.
        ExportMgt.BuildCaptureCanonicalFromDetails(
            Payload, Uuid, EntCodes, MaterialUuids, MaterialNames, Canonical);
    end;

}
