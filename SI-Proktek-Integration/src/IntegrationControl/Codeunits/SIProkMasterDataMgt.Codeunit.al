codeunit 57200 "SI Prok Master Data Mgt."
{
    // Manual Sync and Order Ensure share the same GET-first lookup.
    // The exact external code identifies an existing record; Mapping is refreshed
    // with its current UUID and numeric ID. An old Mapping is not proof of existence.
    procedure ProjectCustomer(var Connection: Record "SI Prok Connection"; Project: Record Job; Synchronize: Boolean; RequireActive: Boolean; var Mapping: Record "SI Prok Entity Mapping"): Text
    var
        Customer: Record Customer;
        Naming: Codeunit "SI Prok Naming Mgt.";
        Desired: JsonObject;
        Active: Boolean;
        AddressText: Text;
    begin
        Project.Get(Project."No.");
        Project.TestField("SI Construction Project", true);
        Project.TestField("SI Internal Customer No.");
        Project.TestField(Description);
        Customer.Get(Project."SI Internal Customer No.");
        Customer.TestField("SI Customer Type", Customer."SI Customer Type"::"Internal Project");
        Active := Project."SI Project Status" in [Project."SI Project Status"::Preparation, Project."SI Project Status"::"In Progress"];
        if RequireActive and not Active then
            Error('Проєкт %1 неактивний; передача виробничого замовлення заборонена.', Project."No.");
        AddressText := ResolveProjectCustomerAddress(Project, Customer);
        Desired.Add('musteri_kod', Customer."No.");
        Desired.Add('ad', Naming.BuildProjectCustomerName(Project));
        if AddressText <> '' then
            Desired.Add('adres', AddressText);
        Desired.Add('aktif', Active);
        exit(Upsert(Connection, Mapping."Entity Type"::Customer, Customer.SystemId, Customer."No.", Customer."No.", EmptyGuid(), Desired, Synchronize, true, RequireActive, Mapping));
    end;

    procedure ProjectSite(var Connection: Record "SI Prok Connection"; Project: Record Job; Site: Record "SI Construction Site"; CustomerMapping: Record "SI Prok Entity Mapping"; Synchronize: Boolean; var Mapping: Record "SI Prok Entity Mapping"): Text
    var
        Customer: Record Customer;
        SiteIdentity: Codeunit "SI Prok Site Identity";
        Desired: JsonObject;
        Active: Boolean;
        AddressText: Text;
    begin
        Project.Get(Project."No.");
        Project.TestField("SI Construction Project", true);
        Project.TestField("SI Internal Customer No.");
        Site.Get(Site."Project No.", Site."Site Code");
        Site.TestField("Project No.", Project."No.");
        Site.TestField(Name);
        Customer.Get(Project."SI Internal Customer No.");
        Customer.TestField("SI Customer Type", Customer."SI Customer Type"::"Internal Project");
        CustomerMapping.TestField("Connection Code", Connection.Code);
        CustomerMapping.TestField("Entity Type", CustomerMapping."Entity Type"::Customer);
        CustomerMapping.TestField("BC SystemId", Customer.SystemId);
        if (CustomerMapping."Proktek Internal Code" <= 0) or IsNullGuid(CustomerMapping."Proktek UUID") then
            Error('Customer %1 не має підтвердженої ідентичності Proktek.', Customer."No.");
        Active := Site.Status = Site.Status::Active;
        if not Synchronize and not Active then
            Error('Майданчик %1 неактивний.', Site."Site Code");
        AddressText := ResolveSiteAddress(Project, Site, Customer);
        // Address remains optional. If all sources are empty, omit it
        // from CREATE/UPDATE and preserve any existing remote address.
        Desired.Add('santiye_kod', SiteIdentity.ExternalCode(Site));
        Desired.Add('ad', SiteIdentity.ExternalName(Site));
        Desired.Add('aktif', Active);
        Desired.Add('musteri_kod', CustomerMapping."Proktek Internal Code");
        Desired.Add('musteri_uuid', Format(CustomerMapping."Proktek UUID", 0, 4));
        if AddressText <> '' then
            Desired.Add('adres', AddressText);
        exit(Upsert(Connection, Mapping."Entity Type"::Site, Site.SystemId, Site."Site Code", SiteIdentity.ExternalCode(Site), CustomerMapping."Proktek UUID", Desired, Synchronize, Active, not Synchronize, Mapping));
    end;

    procedure EnsureExternalRecipient(var Connection: Record "SI Prok Connection"; Request: Record "SI Concrete Prod Request")
    var
        Customer: Record Customer;
        CustomerMapping: Record "SI Prok Entity Mapping";
        SiteMapping: Record "SI Prok Entity Mapping";
        Desired: JsonObject;
        SiteSystemId: Guid;
        SiteCode: Text;
        SiteName: Text;
        AddressText: Text;
        IgnoredResult: Text;
    begin
        Customer.Get(Request."Customer No.");
        Customer.TestField("SI Customer Type", Customer."SI Customer Type"::External);
        Desired.Add('musteri_kod', Customer."No.");
        Desired.Add('ad', Customer.Name);
        Desired.Add('aktif', true);
        AddressText := ComposeAddress(Customer.Address, Customer."Address 2", Customer.City, Customer.County, Customer."Post Code", Customer."Country/Region Code");
        if AddressText <> '' then
            Desired.Add('adres', AddressText);
        // Ensure semantics: adopt an existing exact remote identity, create if absent.
        // Keep remote editable master data unchanged on ordinary Order creation.
        IgnoredResult := Upsert(Connection, CustomerMapping."Entity Type"::Customer,
            Customer.SystemId, Customer."No.", Customer."No.", EmptyGuid(), Desired, false, true, true, CustomerMapping);

        ResolveExternalSite(Request, SiteSystemId, SiteCode, SiteName, AddressText);
        Clear(Desired);
        Desired.Add('santiye_kod', SiteCode);
        Desired.Add('ad', SiteName);
        Desired.Add('aktif', true);
        Desired.Add('musteri_kod', CustomerMapping."Proktek Internal Code");
        Desired.Add('musteri_uuid', Format(CustomerMapping."Proktek UUID", 0, 4));
        if AddressText <> '' then
            Desired.Add('adres', AddressText);
        IgnoredResult := Upsert(Connection, SiteMapping."Entity Type"::Site,
            SiteSystemId, Customer."No.", SiteCode, CustomerMapping."Proktek UUID", Desired, false, true, true, SiteMapping);
    end;

    // A selected Ship-to is the Site identity. For delivery to the customer's
    // main address, use a deterministic default Site scoped to the Customer.
    // No extra Job/Ship-to record is created in BC; an empty address is allowed.
    procedure ResolveExternalSite(Request: Record "SI Concrete Prod Request"; var SiteSystemId: Guid; var SiteCode: Text; var SiteName: Text; var AddressText: Text)
    var
        Customer: Record Customer;
        ShipTo: Record "Ship-to Address";
    begin
        Customer.Get(Request."Customer No.");
        SiteSystemId := Customer.SystemId;
        SiteCode := Customer."No.";
        SiteName := Customer.Name;
        if SiteName = '' then
            SiteName := Customer."No.";
        AddressText := ComposeAddress(Customer.Address, Customer."Address 2", Customer.City, Customer.County, Customer."Post Code", Customer."Country/Region Code");
        if Request."Ship-to Code" = '' then
            exit;
        ShipTo.Get(Customer."No.", Request."Ship-to Code");
        SiteSystemId := ShipTo.SystemId;
        SiteCode := Customer."No." + '-' + ShipTo.Code;
        if ShipTo.Name <> '' then
            SiteName := ShipTo.Name;
        // Do not borrow another delivery site's address. An explicitly chosen
        // Ship-to remains authoritative, even if its address has not been filled.
        AddressText := ComposeAddress(ShipTo.Address, ShipTo."Address 2", ShipTo.City, ShipTo.County, ShipTo."Post Code", ShipTo."Country/Region Code");
    end;

    procedure ReadProjectCustomer(var Connection: Record "SI Prok Connection"; Project: Record Job)
    var
        Customer: Record Customer;
        Remote: JsonObject;
        RemoteID: BigInteger;
        UUID: Guid;
        Raw: Text;
    begin
        Project.Get(Project."No.");
        Project.TestField("SI Construction Project", true);
        Project.TestField("SI Internal Customer No.");
        Customer.Get(Project."SI Internal Customer No.");
        Customer.TestField("SI Customer Type", Customer."SI Customer Type"::"Internal Project");
        if not ReadEntity(Connection, "SI Prok Entity Type"::Customer, Customer."No.", EmptyGuid(), Remote, RemoteID, UUID) then begin
            Message('Профіль %1: Customer %2 не знайдено.', Connection.Code, Customer."No.");
            exit;
        end;
        Remote.WriteTo(Raw);
        Message('Профіль %1\Customer %2\ID: %3\UUID: %4\%5', Connection.Code, Customer."No.", RemoteID, UUID, CopyStr(Raw, 1, 3000));
    end;

    local procedure Upsert(var Connection: Record "SI Prok Connection"; EntityType: Enum "SI Prok Entity Type"; BCSystemId: Guid; BCNo: Code[20]; ExternalCode: Text; ParentUUID: Guid; Desired: JsonObject; Synchronize: Boolean; AllowCreate: Boolean; RequireActive: Boolean; var Mapping: Record "SI Prok Entity Mapping"): Text
    var
        Existing: JsonObject;
        Payload: JsonObject;
        Verify: JsonObject;
        HadMapping: Boolean;
        Found: Boolean;
        RequiresUpdate: Boolean;
        RemoteUUID: Guid;
        SavedUUID: Guid;
        RemoteID: BigInteger;
        ResultText: Text;
        BeforeText: Text;
    begin
        Connection.TestField(Code);
        if IsNullGuid(BCSystemId) or (ExternalCode = '') then
            Error('Не визначено ідентичність Master Data BC.');
        // Snapshot the mapping before GET so another session which claims or
        // completes a CREATE during GET cannot lead to a second CREATE.
        InitMapping(Connection, EntityType, BCSystemId, BCNo, Mapping, HadMapping);
        Found := ReadEntity(Connection, EntityType, ExternalCode, ParentUUID, Existing, RemoteID, RemoteUUID);
        CheckMapping(Mapping, Found, ExternalCode);
        if Found then begin
            CheckOtherMapping(Mapping, RemoteUUID, ExternalCode);
            if RequireActive and not ReadActive(Existing) then
                Error('Сутність %1 неактивна в Proktek. Виконайте ручну синхронізацію.', ExternalCode);
            // EnsureForOrder uses the confirmed identity, without comparing
            // editable master-data fields. AL Boolean OR is not short-circuit.
            if Synchronize then
                RequiresUpdate := not ManagedEqual(Existing, Desired);
            if not RequiresUpdate then begin
                if not HadMapping or (Mapping."Proktek UUID" <> RemoteUUID) or
                   (Mapping."Proktek Internal Code" <> RemoteID) or (Mapping."Last Sync At" = 0DT) then
                    ResultText := 'Прив’язано / актуалізовано Mapping'
                else
                    ResultText := 'Без змін';
                StoreVerified(Mapping, RemoteID, RemoteUUID, ExternalCode, 'GET verified');
                exit(ResultText);
            end;
            // Preserve server-owned fields by using the complete GET object as the
            // update payload (analogous to the existing driver/mixer sync).
            Existing.WriteTo(BeforeText);
            Payload.ReadFrom(BeforeText);
            OverlayManaged(Payload, Desired);
            // Persist the proven remote identity before UPDATE, including manual
            // records adopted from Proktek. A later failure must not enable CREATE.
            StoreVerified(Mapping, RemoteID, RemoteUUID, ExternalCode, 'GET verified; MD_UPDATE_PENDING');
            Commit();
            SavedUUID := SaveEntity(Connection, EntityType, Payload, false, Mapping);
            if SavedUUID <> RemoteUUID then
                Error('SAVE повернув інший UUID для %1. Потрібна звірка.', ExternalCode);
            ResultText := 'Оновлено';
        end else begin
            if not AllowCreate then begin
                Clear(Mapping);
                exit('Пропущено: неактивний і відсутній');
            end;
            // GET confirmed absence. A historical UUID (including a UUID
            // returned by an earlier SAVE) does not prevent a new CREATE.
            // Only an outstanding CREATE without a returned UUID is uncertain.
            ClaimCreate(Connection, EntityType, BCSystemId, BCNo, ExternalCode, HadMapping, Mapping);
            OverlayManaged(Payload, Desired);
            Payload.Add('kod', 0);
            Payload.Add('uuid', Format(EmptyGuid(), 0, 4));
            SavedUUID := SaveEntity(Connection, EntityType, Payload, true, Mapping);
            RememberCreateUUID(Mapping, SavedUUID, ExternalCode);
            ResultText := 'Створено';
        end;
        if not ReadEntity(Connection, EntityType, ExternalCode, ParentUUID, Verify, RemoteID, RemoteUUID) then
            Error('SAVE для %1 повернув UUID %2, але контрольний GET не знайшов запис. Повторіть синхронізацію для звірки.', ExternalCode, SavedUUID);
        if RemoteUUID <> SavedUUID then
            Error('GET після SAVE повернув інший UUID для %1. Потрібна звірка.', ExternalCode);
        if not ManagedEqual(Verify, Desired) then
            Error('GET після SAVE не підтвердив назву, адресу, активність або зв’язок для %1.', ExternalCode);
        if Found then
            AssertPreservedFields(Existing, Verify, Desired);
        if RequireActive and not ReadActive(Verify) then
            Error('Proktek не підтвердив активність %1.', ExternalCode);
        StoreVerified(Mapping, RemoteID, RemoteUUID, ExternalCode, 'SAVE + GET verified');
        exit(ResultText);
    end;

    local procedure InitMapping(Connection: Record "SI Prok Connection"; EntityType: Enum "SI Prok Entity Type"; BCSystemId: Guid; BCNo: Code[20]; var Mapping: Record "SI Prok Entity Mapping"; var HadMapping: Boolean)
    begin
        Clear(Mapping);
        HadMapping := Mapping.Get(Connection.Code, EntityType, BCSystemId);
        if HadMapping then
            exit;
        Mapping.Init();
        Mapping."Connection Code" := Connection.Code;
        Mapping."Entity Type" := EntityType;
        Mapping."BC SystemId" := BCSystemId;
        Mapping."BC No." := BCNo;
    end;

    local procedure CheckMapping(Mapping: Record "SI Prok Entity Mapping"; Found: Boolean; ExternalCode: Text)
    begin
        // Preserve the existing explicit business-key-rename rule.
        if (Mapping."Proktek Code" <> '') and (Mapping."Proktek Code" <> ExternalCode) then
            Error('Збережений зовнішній код %1 не збігається з %2. Потрібна звірка.', Mapping."Proktek Code", ExternalCode);
        // The sole CREATE-pending exception is a SAVE with no known outcome.
        // A successful GET of a unique record resolves that uncertainty.
        if not Found and IsUnresolvedCreate(Mapping) then
            Error('Попередній CREATE для %1 не підтверджено (немає UUID відповіді SAVE). Потрібна звірка з Proktek.', ExternalCode);
    end;

    local procedure IsUnresolvedCreate(Mapping: Record "SI Prok Entity Mapping"): Boolean
    begin
        exit(IsNullGuid(Mapping."Proktek UUID") and
            (CopyStr(Mapping."Last Response Message", 1, StrLen('MD_CREATE_PENDING:')) = 'MD_CREATE_PENDING:'));
    end;

    local procedure CheckOtherMapping(Mapping: Record "SI Prok Entity Mapping"; RemoteUUID: Guid; ExternalCode: Text)
    var
        Other: Record "SI Prok Entity Mapping";
    begin
        Other.SetRange("Connection Code", Mapping."Connection Code");
        Other.SetRange("Entity Type", Mapping."Entity Type");
        Other.SetFilter("BC SystemId", '<>%1', Mapping."BC SystemId");
        if not IsNullGuid(RemoteUUID) then begin
            Other.SetRange("Proktek UUID", RemoteUUID);
            if not Other.IsEmpty() then
                Error('UUID %1 уже належить іншій сутності BC.', RemoteUUID);
            Other.SetRange("Proktek UUID");
        end;
        Other.SetRange("Proktek Code", ExternalCode);
        if not Other.IsEmpty() then
            Error('Зовнішній код %1 уже пов’язано з іншою сутністю BC.', ExternalCode);
    end;

    local procedure ClaimCreate(Connection: Record "SI Prok Connection"; EntityType: Enum "SI Prok Entity Type"; BCSystemId: Guid; BCNo: Code[20]; ExternalCode: Text; HadMapping: Boolean; var Mapping: Record "SI Prok Entity Mapping")
    var
        Current: Record "SI Prok Entity Mapping";
        Exists: Boolean;
    begin
        Current.LockTable();
        Exists := Current.Get(Connection.Code, EntityType, BCSystemId);
        // The GET result belongs to the Mapping snapshot read before GET.
        // If a concurrent synchronization changed it, retry with a fresh GET.
        if Exists <> HadMapping then
            Error('Mapping для %1 змінився під час GET. Повторіть синхронізацію.', ExternalCode);
        if Exists then begin
            if (Current."Proktek UUID" <> Mapping."Proktek UUID") or
               (Current."Proktek Internal Code" <> Mapping."Proktek Internal Code") or
               (Current."Proktek Code" <> Mapping."Proktek Code") or
               (Current."Last Sync At" <> Mapping."Last Sync At") or
               (Current."Last Response Message" <> Mapping."Last Response Message") then
                Error('Mapping для %1 змінився під час GET. Повторіть синхронізацію.', ExternalCode);
            CheckMapping(Current, false, ExternalCode);
            Mapping := Current;
        end;
        CheckOtherMapping(Mapping, EmptyGuid(), ExternalCode);
        // The former identity is absent according to GET. Reuse the local
        // mapping row, without carrying a deleted remote identity into SAVE.
        Clear(Mapping."Proktek UUID");
        Clear(Mapping."Proktek Internal Code");
        Clear(Mapping."Last Sync At");
        Mapping."BC No." := BCNo;
        Mapping."Proktek Code" := CopyStr(ExternalCode, 1, MaxStrLen(Mapping."Proktek Code"));
        Mapping."Last Response Message" := 'MD_CREATE_PENDING: GET reconciliation required';
        if Exists then
            Mapping.Modify(false)
        else
            Mapping.Insert(false);
        Commit();
    end;

    local procedure MarkCreateRejected(var Mapping: Record "SI Prok Entity Mapping"; ResponseMessage: Text)
    var
        Current: Record "SI Prok Entity Mapping";
    begin
        Current.LockTable();
        if not Current.Get(Mapping."Connection Code", Mapping."Entity Type", Mapping."BC SystemId") then
            exit;
        // An explicit responseStatus=false is a rejection, not an unknown
        // transport outcome. Keep the diagnostic and allow another GET/CREATE.
        // Do not overwrite an identity already recovered by another session.
        if not IsUnresolvedCreate(Current) then
            exit;
        Current."Last Response Message" := CopyStr('MD_CREATE_REJECTED: ' + ResponseMessage, 1, MaxStrLen(Current."Last Response Message"));
        Current.Modify(false);
        Mapping := Current;
        Commit();
    end;

    local procedure RememberCreateUUID(var Mapping: Record "SI Prok Entity Mapping"; UUID: Guid; ExternalCode: Text)
    var
        Current: Record "SI Prok Entity Mapping";
    begin
        Current.LockTable();
        Current.Get(Mapping."Connection Code", Mapping."Entity Type", Mapping."BC SystemId");
        if not IsNullGuid(Current."Proktek UUID") and (Current."Proktek UUID" <> UUID) then
            Error('UUID CREATE суперечить поточному Mapping для %1.', ExternalCode);
        if (Current."Proktek UUID" = UUID) and (Current."Last Sync At" <> 0DT) then begin
            Mapping := Current;
            exit;
        end;
        CheckOtherMapping(Current, UUID, ExternalCode);
        Current."Proktek UUID" := UUID;
        Current."Last Response Message" := 'MD_CREATE_PENDING: UUID received; GET reconciliation required';
        Current.Modify(false);
        Mapping := Current;
        Commit();
    end;

    local procedure StoreVerified(var Mapping: Record "SI Prok Entity Mapping"; RemoteID: BigInteger; UUID: Guid; ExternalCode: Text; ResultText: Text)
    var
        Current: Record "SI Prok Entity Mapping";
        Exists: Boolean;
    begin
        Current.LockTable();
        Exists := Current.Get(Mapping."Connection Code", Mapping."Entity Type", Mapping."BC SystemId");
        if Exists then begin
            CheckMapping(Current, true, ExternalCode);
            Mapping := Current;
        end;
        CheckOtherMapping(Mapping, UUID, ExternalCode);
        Mapping."Proktek UUID" := UUID;
        Mapping."Proktek Internal Code" := RemoteID;
        Mapping."Proktek Code" := CopyStr(ExternalCode, 1, MaxStrLen(Mapping."Proktek Code"));
        Mapping."Last Sync At" := CurrentDateTime();
        Mapping."Last Response Message" := ResultText;
        if Exists then
            Mapping.Modify(false)
        else
            Mapping.Insert(false);
    end;

    local procedure ReadEntity(var Connection: Record "SI Prok Connection"; EntityType: Enum "SI Prok Entity Type"; ExternalCode: Text; ParentUUID: Guid; var Match: JsonObject; var InternalID: BigInteger; var UUID: Guid): Boolean
    var
        CustomerRead: Codeunit "SI Prok Customer Read";
        SiteRead: Codeunit "SI Prok Site Read";
        Root: JsonObject;
        Candidate: JsonObject;
        Token: JsonToken;
        RowToken: JsonToken;
        Rows: JsonArray;
        Raw: Text;
        NameKey: Text;
        CodeKey: Text;
        PageNo: Integer;
        MatchCount: Integer;
        CandidateParent: Guid;
    begin
        Clear(Match);
        Clear(InternalID);
        Clear(UUID);
        if EntityType = EntityType::Customer then begin
            NameKey := 'customer';
            CodeKey := 'musteri_kod';
        end else
            if EntityType = EntityType::Site then begin
                NameKey := 'site';
                CodeKey := 'santiye_kod';
            end else
                Error('Непідтримуваний тип Master Data.');
        PageNo := 1;
        repeat
            if EntityType = EntityType::Customer then
                Raw := CustomerRead.GetCustomerRawPage(Connection, CopyStr(ExternalCode, 1, 20), PageNo)
            else
                Raw := SiteRead.GetSiteRawPage(Connection, ParentUUID, ExternalCode, PageNo);
            Clear(Root);
            if not Root.ReadFrom(Raw) then
                Error('GET %1: невалідний JSON.', NameKey);
            AssertResponse(Root, 'GET ' + NameKey);
            if not Root.Get(NameKey, Token) then
                Error('GET %1: відсутній масив результатів.', NameKey);
            if not Token.IsArray() then
                Error('GET %1: очікувався масив. CREATE заборонено.', NameKey);
            Rows := Token.AsArray();
            foreach RowToken in Rows do begin
                Candidate := RowToken.AsObject();
                if ReadText(Candidate, CodeKey) = '' then
                    Error('GET %1: запис без зовнішнього коду.', NameKey);
                if ReadText(Candidate, CodeKey) = ExternalCode then begin
                    if EntityType = EntityType::Site then begin
                        CandidateParent := ReadUUID(Candidate, 'musteri_uuid');
                        if CandidateParent <> ParentUUID then
                            Error('Site %1 має інший Customer UUID.', ExternalCode);
                    end;
                    MatchCount += 1;
                    if MatchCount > 1 then
                        Error('GET: знайдено кілька записів для %1. SAVE заборонено.', ExternalCode);
                    Match := Candidate;
                    UUID := ReadUUID(Match, 'uuid');
                    if not Match.Get('kod', Token) then
                        Error('GET %1: відсутній kod.', ExternalCode);
                    InternalID := Token.AsValue().AsBigInteger();
                    if InternalID <= 0 then
                        Error('GET %1: невалідний kod.', ExternalCode);
                end;
            end;
            PageNo += 1;
            if (PageNo > 100) and (Rows.Count() >= 10) then
                Error('GET %1: не вдалося завершити пошук усіх сторінок.', ExternalCode);
        until Rows.Count() < 10;
        exit(MatchCount = 1);
    end;

    local procedure SaveEntity(var Connection: Record "SI Prok Connection"; EntityType: Enum "SI Prok Entity Type"; Payload: JsonObject; IsCreate: Boolean; var Mapping: Record "SI Prok Entity Mapping"): Guid
    var
        Auth: Codeunit "SI Prok Auth Mgt.";
        EDS: Codeunit "SI EDS Orchestrator";
        RuntimeParam: Record "SI EDS Runtime Param" temporary;
        ResponseBuffer: Record "SI EDS Response Buffer" temporary;
        Root: JsonObject;
        Answer: JsonObject;
        Token: JsonToken;
        Body: Text;
        NameKey: Text;
        Operation: Code[50];
    begin
        if EntityType = EntityType::Customer then begin
            NameKey := 'customer';
            Operation := 'SAVE-CUSTOMER';
        end else begin
            NameKey := 'site';
            Operation := 'SAVE-SITE';
        end;
        Root.Add('guid', Format(Auth.GetSessionGuid(Connection), 0, 4));
        Root.Add(NameKey, Payload);
        Root.WriteTo(Body);
        EDS.ExecuteProviderBody(Connection."EDS Service Code", Operation, Connection."EDS Provider Code", RuntimeParam, Body, 'application/json-patch+json', 'text/plain', ResponseBuffer);
        if not ResponseBuffer.FindFirst() then
            Error('%1: відсутня відповідь EDS.', Operation);
        Clear(Root);
        if not Root.ReadFrom(ResponseBuffer.GetBodyText()) then
            Error('%1: невалідний JSON.', Operation);
        if IsCreate then
            if Root.Get('responseStatus', Token) then
                if not Token.AsValue().AsBoolean() then
                    MarkCreateRejected(Mapping, ReadText(Root, 'responseMessage'));
        AssertResponse(Root, Operation);
        if not Root.Get(NameKey, Token) then
            Error('%1: відсутній об’єкт %2.', Operation, NameKey);
        Answer := Token.AsObject();
        exit(ReadUUID(Answer, 'uuid'));
    end;

    local procedure AssertResponse(Root: JsonObject; Operation: Text)
    var
        Token: JsonToken;
    begin
        if not Root.Get('responseStatus', Token) then
            Error('%1: відсутній responseStatus.', Operation);
        if not Token.AsValue().AsBoolean() then
            Error('%1 відхилено Proktek: %2', Operation, ReadText(Root, 'responseMessage'));
    end;

    local procedure OverlayManaged(var Target: JsonObject; Source: JsonObject)
    var
        KeyName: Text;
        Token: JsonToken;
    begin
        foreach KeyName in Source.Keys() do begin
            Source.Get(KeyName, Token);
            if Target.Contains(KeyName) then
                Target.Replace(KeyName, Token)
            else
                Target.Add(KeyName, Token);
        end;
    end;

    local procedure ManagedEqual(Actual: JsonObject; Desired: JsonObject): Boolean
    var
        KeyName: Text;
        ActualToken: JsonToken;
        DesiredToken: JsonToken;
        ActualText: Text;
        DesiredText: Text;
    begin
        foreach KeyName in Desired.Keys() do
            // For Site, musteri_kod is the auxiliary numeric Customer ID
            // sent in SAVE. The authoritative parent link is musteri_uuid
            // (also verified by ReadEntity). GET need not echo a numeric ID.
            // Customer's own musteri_kod remains its external business code.
            if not ((KeyName = 'musteri_kod') and Desired.Contains('santiye_kod')) then begin
                if not Actual.Get(KeyName, ActualToken) then
                    exit(false);
                Desired.Get(KeyName, DesiredToken);
                if KeyName = 'musteri_uuid' then begin
                    if ReadUUID(Actual, KeyName) <> ReadUUID(Desired, KeyName) then
                        exit(false);
                end else begin
                    if ActualToken.AsValue().IsNull() then begin
                        if DesiredToken.AsValue().AsText() <> '' then
                            exit(false);
                    end else begin
                        ActualToken.WriteTo(ActualText);
                        DesiredToken.WriteTo(DesiredText);
                        if ActualText <> DesiredText then
                            exit(false);
                    end;
                end;
            end;
        exit(true);
    end;

    local procedure AssertPreservedFields(BeforeObject: JsonObject; AfterObject: JsonObject; Desired: JsonObject)
    var
        KeyName: Text;
        KeysToCheck: List of [Text];
        BeforeToken: JsonToken;
        AfterToken: JsonToken;
        BeforeText: Text;
        AfterText: Text;
    begin
        // Do not compare changing server timestamps or computed/navigational fields.
        // Verify known stable, unmanaged address/contact/tax fields if returned by GET.
        KeysToCheck.Add('telefon');
        KeysToCheck.Add('faks');
        KeysToCheck.Add('fax');
        KeysToCheck.Add('eposta');
        KeysToCheck.Add('vergi_no');
        KeysToCheck.Add('vergi_dairesi');
        KeysToCheck.Add('sehir');
        KeysToCheck.Add('il');
        KeysToCheck.Add('ilce');
        KeysToCheck.Add('posta_kodu');
        KeysToCheck.Add('adres');
        KeysToCheck.Add('state');
        KeysToCheck.Add('city');
        KeysToCheck.Add('district');
        KeysToCheck.Add('postalCode');
        KeysToCheck.Add('phone');
        KeysToCheck.Add('email');
        KeysToCheck.Add('taxOffice');
        KeysToCheck.Add('taxNumber');
        foreach KeyName in KeysToCheck do
            if not Desired.Contains(KeyName) and BeforeObject.Get(KeyName, BeforeToken) then begin
                if not AfterObject.Get(KeyName, AfterToken) then
                    Error('GET після SAVE не повернув сторонній реквізит %1. Перевірте дані Proktek.', KeyName);
                BeforeToken.WriteTo(BeforeText);
                AfterToken.WriteTo(AfterText);
                if BeforeText <> AfterText then
                    Error('GET після SAVE виявив зміну стороннього реквізиту %1. Перевірте дані Proktek.', KeyName);
            end;
    end;

    local procedure ReadActive(Obj: JsonObject): Boolean
    var
        Token: JsonToken;
    begin
        if not Obj.Get('aktif', Token) then
            Error('GET: відсутній стан активності.');
        exit(Token.AsValue().AsBoolean());
    end;

    local procedure ReadText(Obj: JsonObject; KeyName: Text): Text
    var
        Token: JsonToken;
    begin
        if Obj.Get(KeyName, Token) then
            if Token.IsValue() then
                if not Token.AsValue().IsNull() then
                    exit(Token.AsValue().AsText());
        exit('');
    end;

    local procedure ReadUUID(Obj: JsonObject; KeyName: Text): Guid
    var
        Result: Guid;
    begin
        if not Evaluate(Result, ReadText(Obj, KeyName)) then
            Error('Proktek: некоректний %1.', KeyName);
        if IsNullGuid(Result) then
            Error('Proktek: порожній %1.', KeyName);
        exit(Result);
    end;

    local procedure ResolveProjectCustomerAddress(Project: Record Job; Customer: Record Customer): Text
    var
        ShipTo: Record "Ship-to Address";
        PartialAddress: Text;
        Candidate: Text;
    begin
        // The customer card, then the dedicated PROJECT Ship-to, then Job.
        // SITE-xxxx addresses belong to individual sites and are not project addresses.
        if ConsiderAddress(Customer.Address, Customer."Address 2", Customer.City, Customer.County, Customer."Post Code", Customer."Country/Region Code", PartialAddress, Candidate) then
            exit(Candidate);
        if ShipTo.Get(Customer."No.", 'PROJECT') then
            if ConsiderAddress(ShipTo.Address, ShipTo."Address 2", ShipTo.City, ShipTo.County, ShipTo."Post Code", ShipTo."Country/Region Code", PartialAddress, Candidate) then
                exit(Candidate);
        if ConsiderAddress(Project."SI Address", Project."SI Address 2", Project."SI City", Project."SI County", Project."SI Post Code", Project."SI Country/Region Code", PartialAddress, Candidate) then
            exit(Candidate);
        exit(PartialAddress);
    end;

    local procedure ResolveSiteAddress(Project: Record Job; Site: Record "SI Construction Site"; Customer: Record Customer): Text
    var
        ShipTo: Record "Ship-to Address";
        PartialAddress: Text;
        Candidate: Text;
    begin
        // Only the exact Site's Ship-to. No other site's delivery address.
        if Site."Ship-to Code" <> '' then
            if ShipTo.Get(Customer."No.", Site."Ship-to Code") then
                if ConsiderAddress(ShipTo.Address, ShipTo."Address 2", ShipTo.City, ShipTo.County, ShipTo."Post Code", ShipTo."Country/Region Code", PartialAddress, Candidate) then
                    exit(Candidate);
        if ConsiderAddress(Customer.Address, Customer."Address 2", Customer.City, Customer.County, Customer."Post Code", Customer."Country/Region Code", PartialAddress, Candidate) then
            exit(Candidate);
        if ConsiderAddress(Project."SI Address", Project."SI Address 2", Project."SI City", Project."SI County", Project."SI Post Code", Project."SI Country/Region Code", PartialAddress, Candidate) then
            exit(Candidate);
        exit(PartialAddress);
    end;

    local procedure ConsiderAddress(Address1: Text; Address2: Text; City: Text; County: Text; PostCode: Text; CountryCode: Text; var PartialAddress: Text; var Candidate: Text): Boolean
    begin
        Candidate := ComposeAddress(Address1, Address2, City, County, PostCode, CountryCode);
        if (PartialAddress = '') and (Candidate <> '') then
            PartialAddress := Candidate;
        // City/country alone should not prevent looking for a street in a
        // lower-priority source. If none exists, use the available partial address.
        exit((Address1.Trim() <> '') or (Address2.Trim() <> ''));
    end;

    local procedure ComposeAddress(Address1: Text; Address2: Text; City: Text; County: Text; PostCode: Text; CountryCode: Text): Text
    var
        Result: Text;
    begin
        AppendAddress(Result, Address1);
        AppendAddress(Result, Address2);
        AppendAddress(Result, City);
        AppendAddress(Result, County);
        AppendAddress(Result, PostCode);
        AppendAddress(Result, CountryCode);
        exit(Result);
    end;

    local procedure AppendAddress(var Result: Text; ComponentText: Text)
    begin
        ComponentText := ComponentText.Trim();
        if ComponentText = '' then
            exit;
        if Result <> '' then
            Result += ', ';
        Result += ComponentText;
    end;

    local procedure EmptyGuid(): Guid
    var
        Result: Guid;
    begin
        exit(Result);
    end;

    local procedure IsNullGuid(Value: Guid): Boolean
    begin
        exit(Value = EmptyGuid());
    end;
}
