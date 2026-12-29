using STROYINVEST.ConcreteRecipeEngine;

codeunit 57077 "SI Concrete Prod Req Mgt."
{
    procedure EnsureFromAllocation(Allocation: Record "SI Supply Allocation"; var ProdRequest: Record "SI Concrete Prod Request")
    var
        DecisionHeader: Record "SI Supply Decision Header";
        DecisionLine: Record "SI Supply Decision Line";
        RequestHeader: Record "SI Supply Req Header";
        RequestLine: Record "SI Supply Req Line";
        Project: Record Job;
        Recipe: Record "SI Concrete Recipe";
        FormulaProjector: Codeunit "SI Prok Formula Projector";
        Existing: Record "SI Concrete Prod Request";
    begin
        // Lock the existing source row as the serialization point even when
        // no CPR has been inserted yet (a lookup on an empty range is not enough).
        Allocation.LockTable();
        Allocation.Get(Allocation."Decision No.", Allocation."Decision Line No.", Allocation."Line No.");
        Allocation.TestField("Supply Method", Allocation."Supply Method"::Production);

        // Serialize lookup/create on the CPR table. Do not enforce a SQL unique
        // key on source line: legacy Supply Request lines can have several allocations.
        ProdRequest.Reset();
        ProdRequest.LockTable();
        ProdRequest.SetRange("Supply Decision No.", Allocation."Decision No.");
        ProdRequest.SetRange("Supply Decision Line No.", Allocation."Decision Line No.");
        ProdRequest.SetRange("Supply Allocation Line No.", Allocation."Line No.");
        if ProdRequest.Count() > 1 then
            Error('Для розподілу %1/%2/%3 знайдено кілька виробничих заявок. Потрібна звірка.',
                Allocation."Decision No.", Allocation."Decision Line No.", Allocation."Line No.");
        if ProdRequest.FindFirst() then begin
            if (not IsNullGuid(Allocation."Execution System ID")) and
               (Allocation."Execution System ID" <> ProdRequest.SystemId)
            then
                Error('Розподіл %1/%2/%3 має суперечливе посилання на виконання.', Allocation."Decision No.", Allocation."Decision Line No.", Allocation."Line No.");
            if ProdRequest."Source Type" <> ProdRequest."Source Type"::"Supply Request" then
                Error('Виробнича заявка %1 має некоректний тип джерела розподілу.', ProdRequest."Entry No.");
            if (Allocation."Item No." <> ProdRequest."Item No.") or
               (Allocation."Variant Code" <> ProdRequest."Variant Code") or
               (Allocation.Quantity <> ProdRequest.Quantity) or
               (Allocation."Unit of Measure Code" <> ProdRequest."Unit of Measure Code")
            then
                Error('Параметри розподілу суперечать існуючій заявці %1. Нову заявку не створено.', ProdRequest."Entry No.");
            ProdRequest.Reset();
            if ProdRequest."Lifecycle Status" in [ProdRequest."Lifecycle Status"::Cancelled, ProdRequest."Lifecycle Status"::"Emergency Cancelled"] then
                Error('Виконання анульованої заявки %1 заборонено.', ProdRequest."Entry No.");
            if (ProdRequest."Lifecycle Status" = ProdRequest."Lifecycle Status"::"Legacy Review") and IsNullGuid(Allocation."Execution System ID") then
                Error('Заявка %1 потребує історичної звірки перед відновленням розподілу.', ProdRequest."Entry No.");
            if ProdRequest."Lifecycle Status" = ProdRequest."Lifecycle Status"::Draft then
                ConfirmRequest(ProdRequest);
            exit;
        end;
        if not IsNullGuid(Allocation."Execution System ID") then
            Error('Розподіл %1/%2/%3 уже має посилання на виконання, але точну заявку не знайдено. Потрібна звірка, створення дубля заборонено.',
                Allocation."Decision No.", Allocation."Decision Line No.", Allocation."Line No.");

        DecisionHeader.Get(Allocation."Decision No.");
        DecisionLine.Get(Allocation."Decision No.", Allocation."Decision Line No.");
        RequestHeader.Get(DecisionHeader."Request No.");
        RequestLine.Get(DecisionHeader."Request No.", DecisionLine."Request Line No.");
        DecisionHeader.TestField("Project No.");
        Project.Get(DecisionHeader."Project No.");
        Project.TestField("SI Internal Customer No.");

        Existing.SetRange("Source Type", Existing."Source Type"::"Supply Request");
        Existing.SetRange("Source No.", DecisionHeader."Request No.");
        Existing.SetRange("Source Line No.", DecisionLine."Request Line No.");
        if Existing.FindSet() then
            repeat
                if (Existing."Supply Decision No." = '') or (Existing."Supply Decision Line No." = 0) or
                   (Existing."Supply Allocation Line No." = 0)
                then
                    Error('Заявка %1 має неповний історичний зв’язок з рядком потреби. Створення нового виконання потребує звірки.', Existing."Entry No.");
            until Existing.Next() = 0;

        Clear(ProdRequest);
        ProdRequest.Init();
        ProdRequest."Creation Mode" := ProdRequest."Creation Mode"::Planned;
        ProdRequest."Recipient Type" := ProdRequest."Recipient Type"::InternalProject;
        ProdRequest."Lifecycle Status" := ProdRequest."Lifecycle Status"::Draft;
        ProdRequest."MES Sync Status" := ProdRequest."MES Sync Status"::"Not Sent";
        ProdRequest."Source Type" := ProdRequest."Source Type"::"Supply Request";
        ProdRequest."Source No." := DecisionHeader."Request No.";
        ProdRequest."Source Line No." := DecisionLine."Request Line No.";
        ProdRequest."Source System ID" := RequestLine.SystemId;
        ProdRequest."Customer No." := Project."SI Internal Customer No.";
        ProdRequest.Validate("Item No.", Allocation."Item No.");
        if Allocation."Variant Code" <> '' then
            ProdRequest.Validate("Variant Code", Allocation."Variant Code");
        ProdRequest.Validate(Quantity, Allocation.Quantity);
        if Allocation."Unit of Measure Code" <> '' then
            ProdRequest.Validate("Unit of Measure Code", Allocation."Unit of Measure Code");
        ProdRequest."Required Date/Time" := Allocation."Required on Site At";
        ProdRequest."Location Code" := Allocation."Target Location Code";
        ProdRequest.Description := CopyStr(Allocation.Description, 1, MaxStrLen(ProdRequest.Description));
        ProdRequest."Supply Decision No." := Allocation."Decision No.";
        ProdRequest."Supply Decision Line No." := Allocation."Decision Line No.";
        ProdRequest."Supply Allocation Line No." := Allocation."Line No.";
        ProdRequest."Request Type" := RequestHeader."Request Type";
        ProdRequest."Project No." := DecisionHeader."Project No.";
        ProdRequest."Project Location Code" := DecisionHeader."Project Location Code";
        ProdRequest."Construction Site Code" := DecisionLine."Construction Site Code";
        ProdRequest."Integration Customer No." := Project."SI Internal Customer No.";
        ProdRequest."Source Location Code" := Allocation."Source Location Code";
        ProdRequest."Supply Method" := Allocation."Supply Method";
        ProdRequest."Recipe No." := Allocation."Selected Recipe No.";
        ProdRequest."Recipe Revision No." := Allocation."Selected Revision No.";
        Recipe.Get(Allocation."Selected Recipe No.");
        ProdRequest."Formula Code" := CopyStr(
            FormulaProjector.BuildRecipeFormulaIntegrationKey(Allocation."Selected Recipe No.", Allocation."Selected Revision No."),
            1, MaxStrLen(ProdRequest."Formula Code"));
        ProdRequest."Formula Description" := CopyStr(
            StrSubstNo('%1 v.%2', Recipe.Description, Allocation."Selected Revision No."), 1, MaxStrLen(ProdRequest."Formula Description"));
        ProdRequest."Recipe Type" := ProdRequest."Recipe Type"::Base;
        // Local business readiness only. No Proktek connection or mapping check.
        ValidateForConfirmation(ProdRequest);
        ProdRequest.Insert(true);
        ConfirmRequest(ProdRequest);
    end;

    procedure CreateManualExternal(var ProdRequest: Record "SI Concrete Prod Request")
    var
        FinishedLocation: Record Location;
        Locations: Codeunit "SI Prok Location Semantics";
    begin
        Locations.ResolveFinishedGoodsWarehouse(FinishedLocation);
        Clear(ProdRequest);
        ProdRequest.Init();
        ProdRequest."Source Type" := ProdRequest."Source Type"::Manual;
        ProdRequest."Creation Mode" := ProdRequest."Creation Mode"::Planned;
        ProdRequest."Recipient Type" := ProdRequest."Recipient Type"::ExternalCustomer;
        ProdRequest."Lifecycle Status" := ProdRequest."Lifecycle Status"::Draft;
        ProdRequest."MES Sync Status" := ProdRequest."MES Sync Status"::"Not Sent";
        ProdRequest."Supply Method" := ProdRequest."Supply Method"::Production;
        ProdRequest."Source Location Code" := FinishedLocation.Code;
        ProdRequest."Location Code" := FinishedLocation.Code;
        ProdRequest.Insert(true);
    end;

    procedure ConfirmManualExternal(var ProdRequest: Record "SI Concrete Prod Request")
    var
        PlanMgt: Codeunit "SI Prok Production Plan Mgt.";
        OrderMgt: Codeunit "SI Prok BC Prod Order Mgt.";
    begin
        if not ProdRequest.IsManualExternal() then
            Error('Дія призначена для ручної заявки зовнішнього клієнта.');
        ConfirmRequest(ProdRequest);
        // BC-local execution is independent of Proktek. Do not call HTTP here.
        PlanMgt.EnsurePlan(ProdRequest);
        OrderMgt.EnsureOrder(ProdRequest);
    end;

    procedure SelectManualRecipe(var ProdRequest: Record "SI Concrete Prod Request")
    var
        Recipe: Record "SI Concrete Recipe";
        Revision: Record "SI Concrete Recipe Revision";
        Recipes: Page "SI Concrete Recipes";
        Revisions: Page "SI Prok Recipe Revision Pick";
        FormulaProjector: Codeunit "SI Prok Formula Projector";
    begin
        AssertEditable(ProdRequest);
        ProdRequest.TestField("Item No.");
        Recipe.SetRange("Item No.", ProdRequest."Item No.");
        Recipe.SetRange("Variant Code", ProdRequest."Variant Code");
        if not Recipe.FindFirst() then
            Error('Для вибраного товару та варіанта немає рецептури.');
        if Recipe.Count() > 1 then begin
            Recipes.SetTableView(Recipe);
            Recipes.LookupMode(true);
            Recipes.Editable(false);
            if Recipes.RunModal() <> Action::LookupOK then
                exit;
            Recipes.GetRecord(Recipe);
        end;

        Revision.SetRange("Recipe No.", Recipe."Recipe No.");
        Revision.SetRange(Status, Revision.Status::Certified);
        Revision.SetRange("Administrative Status", Revision."Administrative Status"::Active);
        Revision.SetRange("Recipe Purpose", Revision."Recipe Purpose"::Commercial);
        Revision.SetRange("Projection Status", Revision."Projection Status"::Projected);
        Revisions.SetTableView(Revision);
        Revisions.LookupMode(true);
        if Revisions.RunModal() <> Action::LookupOK then
            exit;
        Revisions.GetRecord(Revision);

        ProdRequest."Recipe No." := Recipe."Recipe No.";
        ProdRequest."Recipe Revision No." := Revision."Revision No.";
        ProdRequest."Recipe Type" := ProdRequest."Recipe Type"::Base;
        ProdRequest."Recipe Snapshot Entry No." := 0;
        ProdRequest."Formula Code" := CopyStr(
            FormulaProjector.BuildRecipeFormulaIntegrationKey(Recipe."Recipe No.", Revision."Revision No."),
            1, MaxStrLen(ProdRequest."Formula Code"));
        ProdRequest."Formula Description" := CopyStr(
            StrSubstNo('%1 v.%2', Recipe.Description, Revision."Revision No."), 1, MaxStrLen(ProdRequest."Formula Description"));
        ProdRequest.Validate("Unit of Measure Code", Recipe."Output UoM Code");
        ProdRequest.Status := ProdRequest.Status::"Recipe Resolved";
        ProdRequest.Modify(true);
    end;

    procedure EnsureFromSalesLine(SalesLine: Record "Sales Line"; var ProdRequest: Record "SI Concrete Prod Request")
    var
        CurrentLine: Record "Sales Line";
        SalesHeader: Record "Sales Header";
        Customer: Record Customer;
        ById: Record "SI Concrete Prod Request";
        RecipientResolver: Codeunit "SI Prok Recipient Resolver";
        FoundById: Boolean;
        FoundByTuple: Boolean;
    begin
        SalesLine.TestField("Document Type", SalesLine."Document Type"::Order);
        CurrentLine.LockTable();
        CurrentLine.Get(SalesLine."Document Type", SalesLine."Document No.", SalesLine."Line No.");
        if CurrentLine.SystemId <> SalesLine.SystemId then
            Error('Рядок Sales Order змінив ідентичність.');
        CurrentLine.TestField(Type, CurrentLine.Type::Item);
        CurrentLine.TestField("No.");
        CurrentLine.TestField("Sell-to Customer No.");
        if CurrentLine.Quantity <= 0 then
            Error('Кількість у Sales Order має бути більшою за нуль.');
        Customer.Get(CurrentLine."Sell-to Customer No.");
        Customer.TestField("SI Customer Type", Customer."SI Customer Type"::External);

        ProdRequest.Reset();
        ProdRequest.LockTable();
        ProdRequest.SetRange("Source Type", ProdRequest."Source Type"::"External Sale");
        ProdRequest.SetRange("Source No.", CurrentLine."Document No.");
        ProdRequest.SetRange("Source Line No.", CurrentLine."Line No.");
        ById.SetRange("Source Type", ById."Source Type"::"External Sale");
        ById.SetRange("Source System ID", CurrentLine.SystemId);
        if (ProdRequest.Count() > 1) or (ById.Count() > 1) then
            Error('Для рядка Sales Order %1/%2 знайдено кілька виробничих заявок.', CurrentLine."Document No.", CurrentLine."Line No.");
        FoundByTuple := ProdRequest.FindFirst();
        FoundById := ById.FindFirst();
        if FoundByTuple and FoundById then
            if ProdRequest.SystemId <> ById.SystemId then
                Error('Суперечливий зв’язок Sales Line із виробничою заявкою.');
        if FoundByTuple then begin
            if (not IsNullGuid(ProdRequest."Source System ID")) and
               (ProdRequest."Source System ID" <> CurrentLine.SystemId)
            then
                Error('Номер Sales Line повторно використано для іншого джерела. Потрібна звірка.');
            if IsNullGuid(ProdRequest."Source System ID") then
                Error('Історична заявка %1 не має підтвердженого SystemId Sales Line. Потрібна звірка.', ProdRequest."Entry No.");
            ProdRequest.Reset();
            exit;
        end;
        if FoundById then begin
            ProdRequest := ById;
            ProdRequest.Reset();
            exit;
        end;

        SalesHeader.Get(CurrentLine."Document Type", CurrentLine."Document No.");
        Clear(ProdRequest);
        ProdRequest.Init();
        ProdRequest."Source Type" := ProdRequest."Source Type"::"External Sale";
        ProdRequest."Source No." := CurrentLine."Document No.";
        ProdRequest."Source Line No." := CurrentLine."Line No.";
        ProdRequest."Source System ID" := CurrentLine.SystemId;
        ProdRequest."Creation Mode" := ProdRequest."Creation Mode"::Planned;
        ProdRequest."Recipient Type" := ProdRequest."Recipient Type"::ExternalCustomer;
        ProdRequest."Lifecycle Status" := ProdRequest."Lifecycle Status"::Draft;
        ProdRequest."MES Sync Status" := ProdRequest."MES Sync Status"::"Not Sent";
        ProdRequest."Customer No." := CurrentLine."Sell-to Customer No.";
        ProdRequest."Ship-to Code" := SalesHeader."Ship-to Code";
        if RecipientResolver.IsCustomerPerson(Customer."No.", SalesHeader."Sell-to Contact No.") then
            ProdRequest."Recipient Contact No." := SalesHeader."Sell-to Contact No.";
        ProdRequest."Shipment Method Code" := SalesHeader."Shipment Method Code";
        ProdRequest.Validate("Item No.", CurrentLine."No.");
        if CurrentLine."Variant Code" <> '' then
            ProdRequest.Validate("Variant Code", CurrentLine."Variant Code");
        ProdRequest.Validate(Quantity, CurrentLine.Quantity);
        if CurrentLine."Unit of Measure Code" <> '' then
            ProdRequest.Validate("Unit of Measure Code", CurrentLine."Unit of Measure Code");
        ProdRequest.Description := CopyStr(StrSubstNo('Sales Order %1, line %2', CurrentLine."Document No.", CurrentLine."Line No."),
            1, MaxStrLen(ProdRequest.Description));
        // External confirmation, source readiness and price contract are TC-04.
        ProdRequest.Insert(true);
    end;

    procedure ValidateForConfirmation(ProdRequest: Record "SI Concrete Prod Request")
    var
        Recipe: Record "SI Concrete Recipe";
        Revision: Record "SI Concrete Recipe Revision";
        ItemUoM: Record "Item Unit of Measure";
        BOMVersion: Record "Production BOM Version";
        ItemVariant: Record "Item Variant";
    begin
        ProdRequest.TestField("Creation Mode", ProdRequest."Creation Mode"::Planned);
        if not ProdRequest.IsManualExternal() then begin
            ProdRequest.TestField("Source Type", ProdRequest."Source Type"::"Supply Request");
            ProdRequest.TestField("Recipient Type", ProdRequest."Recipient Type"::InternalProject);
            ProdRequest.TestField("Source No.");
            ProdRequest.TestField("Source Line No.");
            if IsNullGuid(ProdRequest."Source System ID") then
                Error('Не визначено SystemId рядка джерела.');
        end;
        ProdRequest.TestField("Customer No.");
        ProdRequest.TestField("Item No.");
        if ProdRequest.Quantity <= 0 then
            Error('Кількість має бути більшою за нуль.');
        ProdRequest.TestField("Required Date/Time");
        ProdRequest.TestField("Unit of Measure Code");
        ItemUoM.Get(ProdRequest."Item No.", ProdRequest."Unit of Measure Code");
        if ItemUoM."Qty. per Unit of Measure" <= 0 then
            Error('Некоректна одиниця виміру виробничої заявки.');
        if ProdRequest."Variant Code" <> '' then
            ItemVariant.Get(ProdRequest."Item No.", ProdRequest."Variant Code");
        ProdRequest.TestField("Source Location Code");
        ProdRequest.TestField("Location Code");
        ProdRequest.TestField("Recipe No.");
        if ProdRequest."Recipe Revision No." <= 0 then
            Error('Не визначено ревізію рецептури.');
        ProdRequest.TestField("Formula Code");
        ProdRequest.TestField("Recipe Type", ProdRequest."Recipe Type"::Base);
        Recipe.Get(ProdRequest."Recipe No.");
        Recipe.TestField("Item No.", ProdRequest."Item No.");
        Recipe.TestField("Variant Code", ProdRequest."Variant Code");
        Revision.Get(ProdRequest."Recipe No.", ProdRequest."Recipe Revision No.");
        Revision.TestField(Status, Revision.Status::Certified);
        Revision.TestField("Administrative Status", Revision."Administrative Status"::Active);
        Revision.TestField("Recipe Purpose", Revision."Recipe Purpose"::Commercial);
        Revision.TestField("Projection Status", Revision."Projection Status"::Projected);
        Recipe.TestField("Production BOM No.");
        Revision.TestField("Production BOM Version Code");
        BOMVersion.Get(Recipe."Production BOM No.", Revision."Production BOM Version Code");
        BOMVersion.TestField(Status, BOMVersion.Status::Certified);
        if ProdRequest.IsManualExternal() then
            ValidateManualRecipient(ProdRequest)
        else
            ValidateInternalSource(ProdRequest);
    end;

    local procedure ValidateManualRecipient(ProdRequest: Record "SI Concrete Prod Request")
    var
        Customer: Record Customer;
        ShipTo: Record "Ship-to Address";
        Resolver: Codeunit "SI Prok Recipient Resolver";
        Recipe: Record "SI Concrete Recipe";
    begin
        Customer.Get(ProdRequest."Customer No.");
        Customer.TestField("SI Customer Type", Customer."SI Customer Type"::External);
        if ProdRequest."Ship-to Code" <> '' then
            ShipTo.Get(Customer."No.", ProdRequest."Ship-to Code");
        if ProdRequest."Recipient Contact No." <> '' then
            if not Resolver.IsCustomerPerson(Customer."No.", ProdRequest."Recipient Contact No.") then
                Error('Виберіть контактну особу цього замовника.');
        // The selected recipe's output UoM is also the order volume UoM.
        Recipe.Get(ProdRequest."Recipe No.");
        ProdRequest.TestField("Unit of Measure Code", Recipe."Output UoM Code");
    end;

    local procedure ValidateInternalSource(ProdRequest: Record "SI Concrete Prod Request")
    var
        Allocation: Record "SI Supply Allocation";
        DecisionHeader: Record "SI Supply Decision Header";
        DecisionLine: Record "SI Supply Decision Line";
        RequestLine: Record "SI Supply Req Line";
        RequestHeader: Record "SI Supply Req Header";
        Project: Record Job;
        Customer: Record Customer;
        Site: Record "SI Construction Site";
    begin
        ProdRequest.TestField("Supply Decision No.");
        ProdRequest.TestField("Supply Decision Line No.");
        ProdRequest.TestField("Supply Allocation Line No.");
        ProdRequest.TestField("Project No.");
        ProdRequest.TestField("Construction Site Code");
        Allocation.Get(ProdRequest."Supply Decision No.", ProdRequest."Supply Decision Line No.", ProdRequest."Supply Allocation Line No.");
        Allocation.TestField("Supply Method", Allocation."Supply Method"::Production);
        if Allocation.Status = Allocation.Status::Cancelled then
            Error('Розподіл забезпечення скасовано.');
        if (not IsNullGuid(Allocation."Execution System ID")) and
           (Allocation."Execution System ID" <> ProdRequest.SystemId)
        then
            Error('Розподіл уже пов’язано з іншим документом виконання.');
        Allocation.TestField("Item No.", ProdRequest."Item No.");
        Allocation.TestField("Variant Code", ProdRequest."Variant Code");
        Allocation.TestField(Quantity, ProdRequest.Quantity);
        Allocation.TestField("Unit of Measure Code", ProdRequest."Unit of Measure Code");
        Allocation.TestField("Required on Site At", ProdRequest."Required Date/Time");
        Allocation.TestField("Source Location Code", ProdRequest."Source Location Code");
        Allocation.TestField("Target Location Code", ProdRequest."Location Code");
        Allocation.TestField("Selected Recipe No.", ProdRequest."Recipe No.");
        Allocation.TestField("Selected Revision No.", ProdRequest."Recipe Revision No.");
        Allocation.TestField("Construction Site Code", ProdRequest."Construction Site Code");
        DecisionHeader.Get(Allocation."Decision No.");
        DecisionLine.Get(Allocation."Decision No.", Allocation."Decision Line No.");
        DecisionHeader.TestField("Request No.", ProdRequest."Source No.");
        DecisionLine.TestField("Request Line No.", ProdRequest."Source Line No.");
        DecisionHeader.TestField("Project No.", ProdRequest."Project No.");
        DecisionLine.TestField("Construction Site Code", ProdRequest."Construction Site Code");
        RequestHeader.Get(DecisionHeader."Request No.");
        RequestHeader.TestField("Project No.", ProdRequest."Project No.");
        RequestLine.Get(DecisionHeader."Request No.", DecisionLine."Request Line No.");
        if RequestLine.SystemId <> ProdRequest."Source System ID" then
            Error('SystemId рядка заявки на забезпечення не збігається.');
        RequestLine.TestField("Line Type", RequestLine."Line Type"::Item);
        RequestLine.TestField("Item No.", ProdRequest."Item No.");
        RequestLine.TestField("Variant Code", ProdRequest."Variant Code");
        RequestLine.TestField("Construction Site Code", ProdRequest."Construction Site Code");
        Project.Get(ProdRequest."Project No.");
        Project.TestField("SI Internal Customer No.", ProdRequest."Customer No.");
        ProdRequest.TestField("Integration Customer No.", ProdRequest."Customer No.");
        Customer.Get(ProdRequest."Customer No.");
        Customer.TestField("SI Customer Type", Customer."SI Customer Type"::"Internal Project");
        Site.Get(ProdRequest."Project No.", ProdRequest."Construction Site Code");
        Site.TestField(Status, Site.Status::Active);
    end;

    procedure ConfirmRequest(var ProdRequest: Record "SI Concrete Prod Request")
    var
        Current: Record "SI Concrete Prod Request";
    begin
        Current.LockTable();
        Current.Get(ProdRequest."Entry No.");
        if Current.SystemId <> ProdRequest.SystemId then
            Error('Ідентичність виробничої заявки змінилася.');
        if Current."Lifecycle Status" = Current."Lifecycle Status"::Confirmed then begin
            ProdRequest := Current;
            exit;
        end;
        AssertEditable(Current);
        ValidateForConfirmation(Current);
        Current."Lifecycle Status" := Current."Lifecycle Status"::Confirmed;
        Current."Confirmed At" := CurrentDateTime();
        Current."Confirmed By" := CopyStr(UserId(), 1, MaxStrLen(Current."Confirmed By"));
        Current.Modify(true);
        ProdRequest := Current;
    end;

    procedure CanEdit(ProdRequest: Record "SI Concrete Prod Request"): Boolean
    begin
        exit((ProdRequest."Lifecycle Status" = ProdRequest."Lifecycle Status"::Draft) and
            (ProdRequest."Creation Mode" = ProdRequest."Creation Mode"::Planned) and
            (ProdRequest."MES Sync Status" = ProdRequest."MES Sync Status"::"Not Sent") and
            (ProdRequest."Confirmed At" = 0DT) and (ProdRequest."Confirmed By" = '') and
            (ProdRequest."Proktek Order ID" = 0) and IsNullGuid(ProdRequest."Proktek Order UUID"));
    end;

    procedure AssertEditable(ProdRequest: Record "SI Concrete Prod Request")
    begin
        if not CanEdit(ProdRequest) then
            Error('Заявка %1 не є доступною для редагування чернеткою. Параметри зафіксовано.', ProdRequest."Entry No.");
    end;

    procedure CanMESExport(ProdRequest: Record "SI Concrete Prod Request"): Boolean
    begin
        exit((ProdRequest."Creation Mode" = ProdRequest."Creation Mode"::Planned) and
            (ProdRequest."Lifecycle Status" = ProdRequest."Lifecycle Status"::Confirmed) and
            (ProdRequest."MES Sync Status" = ProdRequest."MES Sync Status"::"Not Sent") and
            ((ProdRequest."Source Type" = ProdRequest."Source Type"::"Supply Request") or ProdRequest.IsManualExternal()) and
            (ProdRequest.Status in [ProdRequest.Status::New, ProdRequest.Status::"Recipe Resolved"]) and
            (ProdRequest."Proktek Order ID" = 0) and IsNullGuid(ProdRequest."Proktek Order UUID"));
    end;

    procedure AssertMESExportAllowed(ProdRequest: Record "SI Concrete Prod Request")
    begin
        if not CanMESExport(ProdRequest) then
            Error('Заявка %1: новий MES Order заборонено. Перевірте режим створення, підтвердження та стан синхронізації; невідомий результат передачі потребує звіряння.', ProdRequest."Entry No.");
    end;

    procedure CanPrepareLocal(ProdRequest: Record "SI Concrete Prod Request"): Boolean
    begin
        if (ProdRequest."Creation Mode" = ProdRequest."Creation Mode"::Planned) and
           (ProdRequest."Lifecycle Status" = ProdRequest."Lifecycle Status"::Confirmed) and
           (ProdRequest.Status <> ProdRequest.Status::Cancelled)
        then
            exit(true);
        // Preserve controlled legacy recovery of missing local documents for a
        // previously confirmed remote Order. No new MES export is authorized.
        exit((ProdRequest."Lifecycle Status" = ProdRequest."Lifecycle Status"::"Legacy Review") and
            (ProdRequest.Status <> ProdRequest.Status::Cancelled) and
            (ProdRequest."Proktek Order ID" > 0) and (not IsNullGuid(ProdRequest."Proktek Order UUID")));
    end;

    procedure AssertLocalExecutionAllowed(ProdRequest: Record "SI Concrete Prod Request")
    begin
        if not CanPrepareLocal(ProdRequest) then
            Error('Заявка %1: створення локальних документів потребує підтвердження або контрольованого відновлення історичного Order.', ProdRequest."Entry No.");
    end;

    [EventSubscriber(ObjectType::Table, Database::"SI Concrete Prod Request", 'OnBeforeInsertEvent', '', false, false)]
    local procedure GuardInsert(var Rec: Record "SI Concrete Prod Request"; RunTrigger: Boolean)
    var
        Existing: Record "SI Concrete Prod Request";
        SourceAllocation: Record "SI Supply Allocation";
        SourceSalesLine: Record "Sales Line";
    begin
        if Rec.IsTemporary() or IsUpgrade() then
            exit;
        AssertEditable(Rec);
        Rec.TestField(Status, Rec.Status::New);
        if Rec."Created At" = 0DT then
            Rec."Created At" := CurrentDateTime();
        if Rec."Created By" = '' then
            Rec."Created By" := CopyStr(UserId(), 1, MaxStrLen(Rec."Created By"));
        if (Rec."Proktek Last Message" <> '') or (Rec."Proktek Order Synced At" <> 0DT) then
            Error('Нова заявка не може містити історію синхронізації MES.');
        if not Rec.IsManualExternal() then begin
            Rec.TestField("Source No.");
            Rec.TestField("Source Line No.");
            if IsNullGuid(Rec."Source System ID") then
                Error('Нова виробнича заявка має створюватися з ідентифікованого джерела.');
        end;
        if not IsNullGuid(Rec."Source Fact UUID") then
            Error('Планова заявка не може мати первинний Source Fact UUID.');
        case Rec."Source Type" of
            Rec."Source Type"::Manual:
                begin
                    Rec.TestField("Recipient Type", Rec."Recipient Type"::ExternalCustomer);
                    // No fabricated source: the production request is the root.
                    Rec.TestField("Source No.", '');
                    Rec.TestField("Source Line No.", 0);
                    Rec.TestField("Supply Decision No.", '');
                    Rec.TestField("Supply Decision Line No.", 0);
                    Rec.TestField("Supply Allocation Line No.", 0);
                end;
            Rec."Source Type"::"Supply Request":
                begin
                    Rec.TestField("Recipient Type", Rec."Recipient Type"::InternalProject);
                    Rec.TestField("Supply Decision No.");
                    Rec.TestField("Supply Decision Line No.");
                    Rec.TestField("Supply Allocation Line No.");
                    SourceAllocation.LockTable();
                    SourceAllocation.Get(Rec."Supply Decision No.", Rec."Supply Decision Line No.", Rec."Supply Allocation Line No.");
                    SourceAllocation.TestField("Supply Method", SourceAllocation."Supply Method"::Production);
                    if not IsNullGuid(SourceAllocation."Execution System ID") then
                        Error('Розподіл уже пов’язано з виконанням. Створення нової заявки заборонено.');
                    Existing.LockTable();
                    Existing.SetRange("Supply Decision No.", Rec."Supply Decision No.");
                    Existing.SetRange("Supply Decision Line No.", Rec."Supply Decision Line No.");
                    Existing.SetRange("Supply Allocation Line No.", Rec."Supply Allocation Line No.");
                    if not Existing.IsEmpty() then
                        Error('Виробнича заявка для розподілу вже існує.');
                end;
            Rec."Source Type"::"External Sale":
                begin
                    Rec.TestField("Recipient Type", Rec."Recipient Type"::ExternalCustomer);
                    SourceSalesLine.LockTable();
                    SourceSalesLine.Get(SourceSalesLine."Document Type"::Order, Rec."Source No.", Rec."Source Line No.");
                    if SourceSalesLine.SystemId <> Rec."Source System ID" then
                        Error('SystemId рядка Sales Order не збігається.');
                    Existing.LockTable();
                    Existing.SetRange("Source Type", Rec."Source Type");
                    Existing.SetRange("Source System ID", Rec."Source System ID");
                    if not Existing.IsEmpty() then
                        Error('Виробнича заявка для Sales Line вже існує.');
                    Existing.SetRange("Source System ID");
                    Existing.SetRange("Source No.", Rec."Source No.");
                    Existing.SetRange("Source Line No.", Rec."Source Line No.");
                    if not Existing.IsEmpty() then
                        Error('Виробнича заявка для номера рядка Sales Order вже існує.');
                end;
            else
                Error('Цей сценарій створення виробничої заявки ще не підтримується.');
        end;
    end;

    [EventSubscriber(ObjectType::Table, Database::"SI Concrete Prod Request", 'OnBeforeModifyEvent', '', false, false)]
    local procedure GuardModify(var Rec: Record "SI Concrete Prod Request"; var xRec: Record "SI Concrete Prod Request"; RunTrigger: Boolean)
    var
        Stored: Record "SI Concrete Prod Request";
        OtherRequest: Record "SI Concrete Prod Request";
    begin
        // Do not skip RunTrigger=false: legacy integrations use Modify(false).
        if Rec.IsTemporary() or IsUpgrade() then
            exit;
        Stored.LockTable();
        Stored.Get(Rec."Entry No.");
        if Stored.SystemId <> Rec.SystemId then
            Error('Ідентичність виробничої заявки змінилася.');
        if SourceIdentityChanged(Stored, Rec) then
            Error('Ідентичність джерела заявки %1 не підлягає зміні.', Rec."Entry No.");

        if Stored."Lifecycle Status" <> Rec."Lifecycle Status" then begin
            AssertEditable(Stored);
            Rec.TestField("Lifecycle Status", Rec."Lifecycle Status"::Confirmed);
            if BusinessFieldsChanged(Stored, Rec) then
                Error('Підтвердження не може одночасно змінювати бізнесові параметри.');
            if (Rec."Confirmed At" = 0DT) or (Rec."Confirmed By" <> CopyStr(UserId(), 1, MaxStrLen(Rec."Confirmed By"))) then
                Error('Підтвердження заявки має містити дату та поточного користувача.');
            ValidateForConfirmation(Rec);
        end else begin
            if (Stored."Confirmed At" <> Rec."Confirmed At") or (Stored."Confirmed By" <> Rec."Confirmed By") then
                Error('Аудит підтвердження не підлягає зміні.');
            if (not CanEdit(Stored)) and BusinessFieldsChanged(Stored, Rec) then
                Error('Зміна зафіксованих параметрів заявки %1 заборонена.', Rec."Entry No.");
        end;

        // Once a remote identity was observed, it must not be cleared or
        // replaced, including via old code paths and Modify(false).
        if (Stored."Proktek Order ID" <> 0) and (Stored."Proktek Order ID" <> Rec."Proktek Order ID") then
            Error('Зміна підтвердженого Proktek Order ID заборонена.');
        if (not IsNullGuid(Stored."Proktek Order UUID")) and (Stored."Proktek Order UUID" <> Rec."Proktek Order UUID") then
            Error('Зміна збереженого Proktek Order UUID заборонена.');
        if (Stored."MES Sync Status" <> Stored."MES Sync Status"::"Not Sent") and
           (Rec."MES Sync Status" = Rec."MES Sync Status"::"Not Sent")
        then
            Error('Повернення MES-стану до «Не передано» після невизначеної або здійсненої операції заборонене.');
        if (Stored."Created At" <> Rec."Created At") or (Stored."Created By" <> Rec."Created By") then
            Error('Аудит створення заявки не підлягає зміні.');
        if Stored."MES Sync Status" <> Rec."MES Sync Status" then
            case Rec."MES Sync Status" of
                Rec."MES Sync Status"::"Transmission Pending":
                    AssertMESExportAllowed(Stored);
                Rec."MES Sync Status"::"Pending Reconciliation":
                    begin
                        if not (Stored."MES Sync Status" in [Stored."MES Sync Status"::"Transmission Pending", Stored."MES Sync Status"::Undefined]) then
                            Error('Недозволений перехід стану MES до звіряння.');
                        if (Rec."Proktek Order ID" <> 0) or IsNullGuid(Rec."Proktek Order UUID") then
                            Error('Для звіряння MES необхідно збережений UUID без підтвердженого ID.');
                    end;
                Rec."MES Sync Status"::Confirmed:
                    begin
                        if not (Stored."MES Sync Status" in [Stored."MES Sync Status"::"Pending Reconciliation", Stored."MES Sync Status"::Undefined]) then
                            Error('Недозволений перехід стану MES до підтвердження.');
                        if (Rec."Proktek Order ID" <= 0) or IsNullGuid(Rec."Proktek Order UUID") then
                            Error('Підтвердження MES потребує ID та UUID.');
                    end;
                else
                    Error('Цей перехід стану MES ще не підтримується.');
            end;
        if (Stored."Proktek Order ID" <> Rec."Proktek Order ID") and
           (Rec."MES Sync Status" <> Rec."MES Sync Status"::Confirmed)
        then
            Error('Зміна Proktek Order ID потребує підтвердження MES.');
        if Stored."Proktek Order UUID" <> Rec."Proktek Order UUID" then begin
            if Rec."MES Sync Status" <> Rec."MES Sync Status"::"Pending Reconciliation" then
                Error('Зміна UUID потребує стану звіряння MES.');
            if not IsNullGuid(Rec."Proktek Order UUID") then begin
                OtherRequest.SetRange("Proktek Order UUID", Rec."Proktek Order UUID");
                OtherRequest.SetFilter("Entry No.", '<>%1', Rec."Entry No.");
                if not OtherRequest.IsEmpty() then
                    Error('UUID MES %1 уже пов’язаний з іншою виробничою заявкою. Потрібна звірка.', Rec."Proktek Order UUID");
            end;
        end;
    end;

    local procedure SourceIdentityChanged(OldRequest: Record "SI Concrete Prod Request"; NewRequest: Record "SI Concrete Prod Request"): Boolean
    begin
        exit((OldRequest."Source Type" <> NewRequest."Source Type") or (OldRequest."Source No." <> NewRequest."Source No.") or
            (OldRequest."Source Line No." <> NewRequest."Source Line No.") or (OldRequest."Source System ID" <> NewRequest."Source System ID") or
            (OldRequest."Source Fact UUID" <> NewRequest."Source Fact UUID") or (OldRequest."Creation Mode" <> NewRequest."Creation Mode") or
            (OldRequest."Supply Decision No." <> NewRequest."Supply Decision No.") or
            (OldRequest."Supply Decision Line No." <> NewRequest."Supply Decision Line No.") or
            (OldRequest."Supply Allocation Line No." <> NewRequest."Supply Allocation Line No."));
    end;

    local procedure BusinessFieldsChanged(OldRequest: Record "SI Concrete Prod Request"; NewRequest: Record "SI Concrete Prod Request"): Boolean
    begin
        exit((OldRequest."Customer No." <> NewRequest."Customer No.") or (OldRequest."Item No." <> NewRequest."Item No.") or
            (OldRequest."Variant Code" <> NewRequest."Variant Code") or (OldRequest.Quantity <> NewRequest.Quantity) or
            (OldRequest."Unit of Measure Code" <> NewRequest."Unit of Measure Code") or
            (OldRequest."Required Date/Time" <> NewRequest."Required Date/Time") or (OldRequest."Location Code" <> NewRequest."Location Code") or
            (OldRequest."Recipe Snapshot Entry No." <> NewRequest."Recipe Snapshot Entry No.") or (OldRequest."Formula Code" <> NewRequest."Formula Code") or
            (OldRequest.Description <> NewRequest.Description) or (OldRequest."Recipe Type" <> NewRequest."Recipe Type") or
            (OldRequest."Formula Description" <> NewRequest."Formula Description") or (OldRequest."Request Type" <> NewRequest."Request Type") or
            (OldRequest."Project No." <> NewRequest."Project No.") or (OldRequest."Project Location Code" <> NewRequest."Project Location Code") or
            (OldRequest."Integration Customer No." <> NewRequest."Integration Customer No.") or
            (OldRequest."Source Location Code" <> NewRequest."Source Location Code") or (OldRequest."Supply Method" <> NewRequest."Supply Method") or
            (OldRequest."Recipe No." <> NewRequest."Recipe No.") or (OldRequest."Recipe Revision No." <> NewRequest."Recipe Revision No.") or
            (OldRequest."Recipient Type" <> NewRequest."Recipient Type") or (OldRequest."Construction Site Code" <> NewRequest."Construction Site Code") or
            (OldRequest."Ship-to Code" <> NewRequest."Ship-to Code") or (OldRequest."Recipient Contact No." <> NewRequest."Recipient Contact No.") or
            (OldRequest."Shipment Method Code" <> NewRequest."Shipment Method Code") or
            (OldRequest."Created At" <> NewRequest."Created At") or (OldRequest."Created By" <> NewRequest."Created By"));
    end;

    [EventSubscriber(ObjectType::Table, Database::"SI Concrete Prod Request", 'OnBeforeDeleteEvent', '', false, false)]
    local procedure GuardDelete(var Rec: Record "SI Concrete Prod Request"; RunTrigger: Boolean)
    begin
        if not Rec.IsTemporary() then
            Error('Фізичне видалення виробничих заявок заборонено. Використовуйте погоджений механізм ануляції.');
    end;

    [EventSubscriber(ObjectType::Table, Database::"SI Concrete Prod Request", 'OnBeforeRenameEvent', '', false, false)]
    local procedure GuardRename(var Rec: Record "SI Concrete Prod Request"; var xRec: Record "SI Concrete Prod Request"; RunTrigger: Boolean)
    begin
        if not Rec.IsTemporary() then
            Error('Зміна номера виробничої заявки заборонена.');
    end;

    local procedure IsUpgrade(): Boolean
    begin
        exit(Session.GetCurrentModuleExecutionContext() = ExecutionContext::Upgrade);
    end;

    local procedure IsNullGuid(Value: Guid): Boolean
    var
        EmptyGuid: Guid;
    begin
        exit(Value = EmptyGuid);
    end;
}
