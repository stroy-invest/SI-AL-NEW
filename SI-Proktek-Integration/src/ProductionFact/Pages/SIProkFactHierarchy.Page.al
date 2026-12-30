page 57220 "SI Prok Fact Hierarchy"
{
    PageType = List;
    SourceTable = "SI Prok Fact Tree Buffer";
    SourceTableTemporary = true;
    Caption = 'Факти виробництва Proktek (за заявками)';
    ApplicationArea = All;
    UsageCategory = Lists;
    Editable = false;
    SourceTableView = sorting("Entry No.") order(ascending);

    layout
    {
        area(Content)
        {
            repeater(Facts)
            {
                ShowAsTree = true;
                TreeInitialState = CollapseAll;
                IndentationColumn = Rec.Indentation;
                IndentationControls = "Display Name";

                field("Display Name"; Rec."Display Name")
                {
                    ApplicationArea = All;
                    Caption = 'Заявка / факт';
                    Style = Strong;
                    StyleExpr = IsGroupNode;
                    DrillDown = true;
                    ToolTip = 'Відкрити заявку BC або картку конкретного виробничого факту. № факту — Production ID Proktek; за відсутності ID показано номер запису BC.';
                    trigger OnDrillDown()
                    begin
                        OpenCurrentRecord();
                    end;
                }
                field("Concrete Name"; Rec."Concrete Name") { ApplicationArea = All; }
                field("Source No."; Rec."Source No.") { ApplicationArea = All; Visible = false; }
                field("Item No."; Rec."Item No.") { ApplicationArea = All; Caption = 'Код бетону'; Visible = false; }
                field("Variant Code"; Rec."Variant Code") { ApplicationArea = All; Visible = false; }
                field("Production Date/Time"; Rec."Production Date/Time") { ApplicationArea = All; }
                field("Truck Plate"; Rec."Truck Plate") { ApplicationArea = All; }
                field("Proktek Order No."; Rec."Proktek Order No.") { ApplicationArea = All; }
                field(PlanDisplay; Rec."Plan Display") { ApplicationArea = All; Caption = 'План, м³'; }
                field(ActualDisplay; Rec."Actual Display") { ApplicationArea = All; Caption = 'Факт MES, м³'; }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(ChooseRecipient)
            {
                Caption = 'Вибрати отримувача';
                ApplicationArea = All;
                Image = Customer;
                Enabled = CanChooseRecipient;
                ToolTip = 'Вибрати отримувача конкретного виробничого факту без заявки.';
                trigger OnAction()
                var
                    Resolver: Codeunit "SI Prok Recipient Resolver";
                begin
                    if Resolver.Choose(Rec."Fact Entry No.") then begin
                        CurrPage.Update(false);
                    end;
                end;
            }

            action(ExportPlanFact)
            {
                ApplicationArea = All;
                Caption = 'Звіт план/факт';
                Image = ExportToExcel;
                Enabled = CanExport;
                ToolTip = 'Звіт за заявкою, за групою «Без замовлення» або за одним конкретним фактом. Факти відображаються незалежно від історичного способу приймання.';
                trigger OnAction()
                var
                    Exporter: Codeunit "SI Prok Plan Fact Excel";
                begin
                    case Rec."Node Type" of
                        Rec."Node Type"::Unlinked:
                            Exporter.ExportWithoutOrder();
                        Rec."Node Type"::Fact:
                            Exporter.ExportForFact(Rec."Fact Entry No.");
                        Rec."Node Type"::Request:
                            case Rec."Request Scope" of
                                Rec."Request Scope"::SupplyRequest:
                                    Exporter.ExportForSupplyRequest(Rec."Source No.");
                                Rec."Request Scope"::ProductionRequest:
                                    Exporter.ExportForProductionRequest(Rec."Prod. Request Entry No.");
                                else
                                    Error('Цей вузол не пов’язаний із заявкою.');
                            end;
                        else
                            Error('Для звіту виберіть заявку, групу «Без замовлення» або конкретний факт.');
                    end;
                end;
            }
            action(ExportShiftReport)
            {
                ApplicationArea = All;
                Caption = 'Звіт виробництва за зміну';
                Image = ExportToExcel;
                AccessByPermission = codeunit "SI Prok PF Shift Summary" = X;
                ToolTip = 'Звіт за датою і часом виробництва, у розрізі замовників, бетонів та історичних ревізій рецептур.';
                trigger OnAction()
                var
                    Params: Page "SI Prok PF Shift Period";
                    Exporter: Codeunit "SI Prok PF Shift Summary";
                begin
                    Params.SetDefaults(CreateDateTime(Today, 080000T), CreateDateTime(Today, 170000T));
                    Params.RunModal();
                    if Params.WasAccepted() then
                        Exporter.Export(Params.GetFromDateTime(), Params.GetToDateTime());
                end;
            }
            action(ExportPeriodPlanFact)
            {
                ApplicationArea = All;
                Caption = 'Підсумковий план/факт за період';
                Image = ExportToExcel;
                ToolTip = 'Усі факти Proktek за датою виробництва, окремо по бетонах і загальний підсумок матеріалів.';
                trigger OnAction()
                var
                    Params: Page "SI Prok PF Sum Period";
                    Exporter: Codeunit "SI Prok PF Period Summary";
                begin
                    Params.SetDefaults(Today, Today);
                    Params.RunModal();
                    if Params.WasAccepted() then
                        Exporter.Export(Params.GetFromDate(), Params.GetToDate());
                end;
            }
            action(RefreshHierarchy)
            {
                ApplicationArea = All;
                Caption = 'Оновити ієрархію';
                Image = Refresh;
                trigger OnAction()
                begin
                    BuildTree();
                    CurrPage.Update(false);
                end;
            }
            action(OpenTechnicalList)
            {
                ApplicationArea = All;
                Caption = 'Технічний список фактів';
                Image = List;
                RunObject = page "SI Prok Production Facts";
            }
        }
        area(Promoted)
        {
            actionref(ChooseRecipientPromoted; ChooseRecipient) { }
            actionref(ExportPlanFactPromoted; ExportPlanFact) { }
            actionref(ExportPeriodPlanFactPromoted; ExportPeriodPlanFact) { }
            actionref(ExportShiftReportPromoted; ExportShiftReport) { }
            actionref(RefreshHierarchyPromoted; RefreshHierarchy) { }
        }
    }

    trigger OnOpenPage()
    begin
        BuildTree();
    end;

    trigger OnAfterGetRecord()
    begin
        IsGroupNode := Rec."Node Type" <> Rec."Node Type"::Fact;
    end;

    trigger OnAfterGetCurrRecord()
    var
        Fact: Record "SI Prok Production Fact";
        Resolver: Codeunit "SI Prok Recipient Resolver";
    begin
        CanChooseRecipient := false;
        if Rec."Node Type" = Rec."Node Type"::Fact then
            if Fact.Get(Rec."Fact Entry No.") then
                CanChooseRecipient := Resolver.CanChoose(Fact);
        CanExport := ((Rec."Node Type" = Rec."Node Type"::Request) and
            (Rec."Request Scope" <> Rec."Request Scope"::None) and Rec."Has Facts") or
            ((Rec."Node Type" = Rec."Node Type"::Unlinked) and Rec."Has Facts") or
            ((Rec."Node Type" = Rec."Node Type"::Fact) and
             (Rec."Link State" <> Enum::"SI Prok PF Link State"::Broken));
    end;

    local procedure BuildTree()
    var
        Request: Record "SI Concrete Prod Request";
        FactIndex: Record "SI Prok Fact Tree Buffer" temporary;
        Seen: Dictionary of [Text, Boolean];
        GroupKey: Text[60];
        RootEntryNo: Integer;
        ActualQty: Decimal;
        ActualKnown: Boolean;
        FactCount: Integer;
    begin
        Rec.Reset();
        Rec.DeleteAll();
        NextEntryNo := 0;
        BuildFactIndex(FactIndex);

        // Keep every BC request visible, including requests without facts.
        // One Supply Request can own several production requests. All their
        // linked facts share the same sorted index group.
        Request.SetCurrentKey("Entry No.");
        if Request.FindSet() then
            repeat
                GroupKey := BuildGroupKey(Request);
                if not Seen.ContainsKey(GroupKey) then begin
                    Seen.Add(GroupKey, true);
                    InsertRoot(Request, RootEntryNo);
                    Clear(ActualQty);
                    ActualKnown := true;
                    Clear(FactCount);
                    InsertRequestFacts(FactIndex, GroupKey, ActualQty, ActualKnown, FactCount);
                    FinishNode(RootEntryNo, ActualQty, ActualKnown, FactCount, false);
                end;
            until Request.Next() = 0;

        InsertOtherFacts(FactIndex, Enum::"SI Prok PF Link State"::WithoutOrder);
        InsertOtherFacts(FactIndex, Enum::"SI Prok PF Link State"::Unmatched);
        InsertOtherFacts(FactIndex, Enum::"SI Prok PF Link State"::Broken);

        // The display buffer is always read in pre-order, never by fact ID
        // globally (which would mix children across their parents).
        Rec.Reset();
        Rec.SetCurrentKey("Entry No.");
        Rec.Ascending(true);
        if Rec.FindFirst() then;
    end;

    local procedure BuildFactIndex(var FactIndex: Record "SI Prok Fact Tree Buffer" temporary)
    var
        Fact: Record "SI Prok Production Fact";
        Request: Record "SI Concrete Prod Request";
        Resolver: Codeunit "SI Prok PF Link Resolver";
        ConcreteKey: Text[250];
        ConcreteName: Text[150];
        GroupNames: Dictionary of [Text, Text];
        GroupName: Text;
    begin
        FactIndex.Reset();
        FactIndex.DeleteAll();
        if Fact.FindSet() then
            repeat
                FactIndex.Init();
                FactIndex."Entry No." := Fact."Entry No.";
                FactIndex."Fact Entry No." := Fact."Entry No.";
                FactIndex."Production ID" := Fact."Production ID";
                if Fact."Production Date/Time" <> 0DT then
                    FactIndex."Production Date" := DT2Date(Fact."Production Date/Time");
                FactIndex."Link State" := Resolver.Resolve(Fact, Request);
                if FactIndex."Link State" = FactIndex."Link State"::Linked then
                    FactIndex."Request Group Key" := BuildGroupKey(Request);
                ResolveConcrete(Fact, ConcreteKey, ConcreteName);
                FactIndex."Concrete Group Key" := ConcreteKey;
                if not GroupNames.Get(ConcreteKey, GroupName) then begin
                    GroupName := ConcreteName;
                    GroupNames.Add(ConcreteKey, GroupName);
                end;
                FactIndex."Concrete Name" := CopyStr(GroupName, 1, MaxStrLen(FactIndex."Concrete Name"));
                FactIndex.Insert();
            until Fact.Next() = 0;
    end;

    local procedure IsSupplyGroup(Request: Record "SI Concrete Prod Request"): Boolean
    begin
        exit((Request."Source Type" = Request."Source Type"::"Supply Request") and
            (Request."Source No." <> ''));
    end;

    local procedure BuildGroupKey(Request: Record "SI Concrete Prod Request"): Text[60]
    begin
        if IsSupplyGroup(Request) then
            exit('S|' + Request."Source No.");
        exit('P|' + Format(Request."Entry No."));
    end;

    local procedure InsertRequestFacts(var FactIndex: Record "SI Prok Fact Tree Buffer" temporary; GroupKey: Text[60]; var ActualQty: Decimal; var ActualKnown: Boolean; var FactCount: Integer)
    var
        Fact: Record "SI Prok Production Fact";
    begin
        FactIndex.Reset();
        FactIndex.SetCurrentKey("Request Group Key", "Production ID", "Fact Entry No.");
        FactIndex.SetRange("Request Group Key", GroupKey);
        FactIndex.Ascending(true);
        if FactIndex.FindSet() then
            repeat
                if Fact.Get(FactIndex."Fact Entry No.") then begin
                    InsertFactNode(Fact, FactIndex."Concrete Name", 1, FactIndex."Link State");
                    AccumulateFact(Fact, ActualQty, ActualKnown, FactCount);
                end;
            until FactIndex.Next() = 0;
    end;

    local procedure InsertOtherFacts(var FactIndex: Record "SI Prok Fact Tree Buffer" temporary; State: Enum "SI Prok PF Link State")
    var
        Fact: Record "SI Prok Production Fact";
        RootEntryNo: Integer;
        ActualQty: Decimal;
        ActualKnown: Boolean;
        FactCount: Integer;
    begin
        FactIndex.Reset();
        if State = State::WithoutOrder then
            FactIndex.SetCurrentKey("Link State", "Production Date", "Concrete Name", "Concrete Group Key", "Production ID", "Fact Entry No.")
        else
            FactIndex.SetCurrentKey("Link State", "Production ID", "Fact Entry No.");
        FactIndex.SetRange("Link State", State);
        FactIndex.Ascending(true);
        if not FactIndex.FindSet() then
            exit;

        InsertOtherRoot(State, RootEntryNo);
        ActualKnown := true;
        if State = State::WithoutOrder then
            InsertDatedFacts(FactIndex, ActualQty, ActualKnown, FactCount)
        else
            repeat
                if Fact.Get(FactIndex."Fact Entry No.") then begin
                    InsertFactNode(Fact, FactIndex."Concrete Name", 1, State);
                    AccumulateFact(Fact, ActualQty, ActualKnown, FactCount);
                end;
            until FactIndex.Next() = 0;
        FinishNode(RootEntryNo, ActualQty, ActualKnown, FactCount, true);
    end;

    local procedure InsertDatedFacts(var FactIndex: Record "SI Prok Fact Tree Buffer" temporary; var ActualQty: Decimal; var ActualKnown: Boolean; var FactCount: Integer)
    var
        Fact: Record "SI Prok Production Fact";
        CurrentDate: Date;
        CurrentConcreteKey: Text[250];
        DateNodeNo: Integer;
        ConcreteNodeNo: Integer;
        DateQty: Decimal;
        ConcreteQty: Decimal;
        DateKnown: Boolean;
        ConcreteKnown: Boolean;
        DateCount: Integer;
        ConcreteCount: Integer;
    begin
        // Indexed by date, concrete name/identity, numeric Production ID and
        // unique BC fact entry. Each group is contiguous in the buffer.
        repeat
            if Fact.Get(FactIndex."Fact Entry No.") then begin
                if (DateNodeNo = 0) or (CurrentDate <> FactIndex."Production Date") then begin
                    if ConcreteNodeNo <> 0 then
                        FinishNode(ConcreteNodeNo, ConcreteQty, ConcreteKnown, ConcreteCount, true);
                    if DateNodeNo <> 0 then
                        FinishNode(DateNodeNo, DateQty, DateKnown, DateCount, true);
                    CurrentDate := FactIndex."Production Date";
                    InsertDateNode(CurrentDate, DateNodeNo);
                    Clear(DateQty);
                    DateKnown := true;
                    Clear(DateCount);
                    Clear(ConcreteNodeNo);
                end;

                if (ConcreteNodeNo = 0) or (CurrentConcreteKey <> FactIndex."Concrete Group Key") then begin
                    if ConcreteNodeNo <> 0 then
                        FinishNode(ConcreteNodeNo, ConcreteQty, ConcreteKnown, ConcreteCount, true);
                    CurrentConcreteKey := FactIndex."Concrete Group Key";
                    InsertConcreteNode(FactIndex."Concrete Name", ConcreteNodeNo);
                    Clear(ConcreteQty);
                    ConcreteKnown := true;
                    Clear(ConcreteCount);
                end;

                InsertFactNode(Fact, FactIndex."Concrete Name", 3, FactIndex."Link State");
                AccumulateFact(Fact, ConcreteQty, ConcreteKnown, ConcreteCount);
                AccumulateFact(Fact, DateQty, DateKnown, DateCount);
                AccumulateFact(Fact, ActualQty, ActualKnown, FactCount);
            end;
        until FactIndex.Next() = 0;
        if ConcreteNodeNo <> 0 then
            FinishNode(ConcreteNodeNo, ConcreteQty, ConcreteKnown, ConcreteCount, true);
        if DateNodeNo <> 0 then
            FinishNode(DateNodeNo, DateQty, DateKnown, DateCount, true);
    end;

    local procedure InsertDateNode(ProductionDate: Date; var NodeEntryNo: Integer)
    begin
        Rec.Init();
        NextEntryNo += 1;
        NodeEntryNo := NextEntryNo;
        Rec."Entry No." := NodeEntryNo;
        Rec."Node Type" := Rec."Node Type"::DateGroup;
        Rec."Link State" := Enum::"SI Prok PF Link State"::WithoutOrder;
        Rec.Indentation := 1;
        if ProductionDate = 0D then
            Rec."Display Name" := 'Дата не визначена'
        else
            Rec."Display Name" := Format(ProductionDate, 0, '<Day,2>.<Month,2>.<Year4>');
        Rec.Insert();
    end;

    local procedure InsertConcreteNode(ConcreteName: Text[150]; var NodeEntryNo: Integer)
    begin
        Rec.Init();
        NextEntryNo += 1;
        NodeEntryNo := NextEntryNo;
        Rec."Entry No." := NodeEntryNo;
        Rec."Node Type" := Rec."Node Type"::ConcreteGroup;
        Rec."Link State" := Enum::"SI Prok PF Link State"::WithoutOrder;
        Rec.Indentation := 2;
        Rec."Display Name" := ConcreteName;
        Rec.Insert();
    end;

    local procedure AccumulateFact(Fact: Record "SI Prok Production Fact"; var ActualQty: Decimal; var ActualKnown: Boolean; var FactCount: Integer)
    var
        Qty: Decimal;
    begin
        FactCount += 1;
        if TryReadProducedQuantity(Fact, Qty) then
            ActualQty += Qty
        else
            ActualKnown := false;
    end;

    local procedure FinishNode(NodeEntryNo: Integer; ActualQty: Decimal; ActualKnown: Boolean; FactCount: Integer; NoOrderPlan: Boolean)
    begin
        Rec.Get(NodeEntryNo);
        Rec."Has Facts" := FactCount > 0;
        if NoOrderPlan then
            Rec."Plan Display" := '—';
        if FactCount = 0 then
            Rec."Actual Display" := 'Фактів немає'
        else
            if ActualKnown then begin
                Rec."Actual Quantity M3" := ActualQty;
                Rec."Quantity Known" := true;
                Rec."Actual Display" := Format(ActualQty);
            end else
                Rec."Actual Display" := 'Невідомо';
        Rec.Modify();
    end;

    local procedure ResolveConcrete(Fact: Record "SI Prok Production Fact"; var GroupKey: Text[250]; var ConcreteName: Text[150])
    var
        Item: Record Item;
        ItemVariant: Record "Item Variant";
        Fallback: Text;
    begin
        Clear(GroupKey);
        Clear(ConcreteName);
        if Fact."Item No." <> '' then begin
            // The BC item and variant identify the concrete product.
            // Different products never merge merely because names match.
            GroupKey := CopyStr(StrSubstNo('BC|%1|%2', Fact."Item No.", Fact."Variant Code"), 1, MaxStrLen(GroupKey));
            if (Fact."Variant Code" <> '') and ItemVariant.Get(Fact."Item No.", Fact."Variant Code") and (ItemVariant.Description <> '') then
                ConcreteName := CopyStr(ItemVariant.Description, 1, MaxStrLen(ConcreteName))
            else begin
                if Item.Get(Fact."Item No.") then
                    ConcreteName := CopyStr(Item.Description, 1, MaxStrLen(ConcreteName));
                if ConcreteName = '' then
                    ConcreteName := Fact."Item No.";
                if Fact."Variant Code" <> '' then
                    ConcreteName := CopyStr(ConcreteName + ' · ' + Fact."Variant Code", 1, MaxStrLen(ConcreteName));
            end;
            exit;
        end;

        // Same fallback order as the existing period plan/fact report.
        // Unmapped concrete names are kept separate from BC item identities.
        Fallback := Fact."Formula Name";
        if Fallback = '' then
            Fallback := Fact."Formula ERP Code";
        if Fallback = '' then
            Fallback := Fact."Formula Code";
        if Fallback = '' then
            Fallback := Fact."Recipe No.";
        if Fallback = '' then
            Fallback := StrSubstNo('Невизначений бетон #%1', Fact."Entry No.");
        ConcreteName := CopyStr(Fallback, 1, MaxStrLen(ConcreteName));
        GroupKey := CopyStr('EXT|' + Fact."Connection Code" + '|' + UpperCase(Fallback), 1, MaxStrLen(GroupKey));
    end;

    local procedure InsertRoot(Request: Record "SI Concrete Prod Request"; var RootEntryNo: Integer)
    var
        GroupRequest: Record "SI Concrete Prod Request";
        Plan: Record "SI Prok Production Plan";
        CountRequests: Integer;
        PlanKnown: Boolean;
    begin
        Rec.Init();
        NextEntryNo += 1;
        RootEntryNo := NextEntryNo;
        Rec."Entry No." := RootEntryNo;
        Rec."Node Type" := Rec."Node Type"::Request;
        Rec.Indentation := 0;
        Rec."Source No." := Request."Source No.";
        Rec."Prod. Request Entry No." := Request."Entry No.";
        Rec."Item No." := Request."Item No.";
        Rec."Variant Code" := Request."Variant Code";
        Rec."Concrete Name" := Request.GetProductDescription();
        if Request."Proktek Order ID" <> 0 then
            Rec."Proktek Order No." := Format(Request."Proktek Order ID");
        PlanKnown := true;
        if IsSupplyGroup(Request) then begin
            Rec."Request Scope" := Rec."Request Scope"::SupplyRequest;
            GroupRequest.SetRange("Source Type", GroupRequest."Source Type"::"Supply Request");
            GroupRequest.SetRange("Source No.", Request."Source No.");
            if GroupRequest.FindSet() then
                repeat
                    CountRequests += 1;
                    if Plan.Get(GroupRequest."Entry No.") and ((Plan."Unit of Measure Code" = 'M3') or (Plan."Unit of Measure Code" = 'М3')) then
                        Rec."Planned Quantity M3" += Plan."Planned Quantity"
                    else
                        PlanKnown := false;
                until GroupRequest.Next() = 0;
            if CountRequests > 1 then begin
                Rec."Proktek Order No." := ''; // Group may contain different Proktek orders.
                Clear(Rec."Concrete Name");
                Clear(Rec."Item No.");
                Clear(Rec."Variant Code");
            end;
            if CountRequests > 1 then
                Rec."Display Name" := CopyStr(StrSubstNo('Заявка %1 · %2 виробничі позиції', Request."Source No.", CountRequests), 1, 250)
            else
                Rec."Display Name" := CopyStr(StrSubstNo('Заявка %1 · %2', Request."Source No.", Request.GetProductDescription()), 1, 250);
        end else begin
            Rec."Request Scope" := Rec."Request Scope"::ProductionRequest;
            Rec."Display Name" := CopyStr(StrSubstNo('Виробнича заявка #%1 · %2', Request."Entry No.", Request.GetProductDescription()), 1, 250);
            if Plan.Get(Request."Entry No.") and ((Plan."Unit of Measure Code" = 'M3') or (Plan."Unit of Measure Code" = 'М3')) then
                Rec."Planned Quantity M3" := Plan."Planned Quantity"
            else
                PlanKnown := false;
        end;
        if PlanKnown then
            Rec."Plan Display" := Format(Rec."Planned Quantity M3")
        else
            Rec."Plan Display" := 'Немає плану в M3';
        Rec.Insert();
    end;

    local procedure InsertOtherRoot(State: Enum "SI Prok PF Link State"; var RootEntryNo: Integer)
    begin
        Rec.Init();
        NextEntryNo += 1;
        RootEntryNo := NextEntryNo;
        Rec."Entry No." := RootEntryNo;
        Rec.Indentation := 0;
        Rec."Link State" := State;
        case State of
            State::WithoutOrder:
                begin
                    Rec."Node Type" := Rec."Node Type"::Unlinked;
                    Rec."Display Name" := 'Без замовлення';
                end;
            State::Unmatched:
                begin
                    Rec."Node Type" := Rec."Node Type"::Unmatched;
                    Rec."Display Name" := 'Замовлення Proktek без зв’язку із заявкою BC';
                    Rec."Plan Display" := '—';
                end;
            State::Broken:
                begin
                    Rec."Node Type" := Rec."Node Type"::BrokenLink;
                    Rec."Display Name" := 'Помилки прив’язки до заявки';
                    Rec."Plan Display" := '—';
                end;
        end;
        Rec.Insert();
    end;

    local procedure ResolveOrderDisplay(Fact: Record "SI Prok Production Fact"; State: Enum "SI Prok PF Link State"): Text[150]
    var
        Request: Record "SI Concrete Prod Request";
        LinkResolver: Codeunit "SI Prok PF Link Resolver";
    begin
        if State = Enum::"SI Prok PF Link State"::Linked then begin
            if Fact."Order ID" <> 0 then
                exit(CopyStr(Format(Fact."Order ID"), 1, 150));
            if LinkResolver.Resolve(Fact, Request) = Enum::"SI Prok PF Link State"::Linked then
                if Request."Proktek Order ID" <> 0 then
                    exit(CopyStr(Format(Request."Proktek Order ID"), 1, 150));
        end;
        if Fact."Order ID" <> 0 then
            exit(CopyStr(Format(Fact."Order ID"), 1, 150));
        exit(Fact."Order No.");
    end;

    local procedure InsertFactNode(Fact: Record "SI Prok Production Fact"; ConcreteName: Text[150]; Level: Integer; State: Enum "SI Prok PF Link State")
    var
        Qty: Decimal;
    begin
        Rec.Init();
        NextEntryNo += 1;
        Rec."Entry No." := NextEntryNo;
        Rec."Node Type" := Rec."Node Type"::Fact;
        Rec."Link State" := State;
        Rec.Indentation := Level;
        Rec."Fact Entry No." := Fact."Entry No.";
        Rec."Prod. Request Entry No." := Fact."Prod. Request Entry No.";
        Rec."Production ID" := Fact."Production ID";
        Rec."Production Date/Time" := Fact."Production Date/Time";
        Rec."Truck Plate" := CopyStr(Fact."Truck Plate", 1, MaxStrLen(Rec."Truck Plate"));
        Rec."Item No." := Fact."Item No.";
        Rec."Variant Code" := Fact."Variant Code";
        Rec."Concrete Name" := ConcreteName;
        Rec."Proktek Order No." := ResolveOrderDisplay(Fact, State);
        if Fact."Production ID" <> 0 then
            Rec."Display Name" := CopyStr(StrSubstNo('• Факт №%1', Format(Fact."Production ID", 0, 9)), 1, MaxStrLen(Rec."Display Name"))
        else
            Rec."Display Name" := CopyStr(StrSubstNo('• Факт BC №%1', Fact."Entry No."), 1, MaxStrLen(Rec."Display Name"));
        Rec."Quantity Known" := TryReadProducedQuantity(Fact, Qty);
        if Rec."Quantity Known" then begin
            Rec."Actual Quantity M3" := Qty;
            Rec."Actual Display" := Format(Qty);
        end else
            Rec."Actual Display" := 'Невідомо';
        if Fact."Planned Quantity M3" > 0 then begin
            Rec."Planned Quantity M3" := Fact."Planned Quantity M3";
            Rec."Plan Display" := Format(Fact."Planned Quantity M3");
        end else
            Rec."Plan Display" := '—';
        Rec.Insert();
    end;

    local procedure TryReadProducedQuantity(Fact: Record "SI Prok Production Fact"; var Quantity: Decimal): Boolean
    begin
        Quantity := Fact."Produced Quantity M3";
        // A zero without verification is unknown, not an actual produced zero.
        exit((Quantity > 0) or ((Quantity = 0) and
            (Fact."Verification Status" = Fact."Verification Status"::Verified)));
    end;

    local procedure OpenCurrentRecord()
    var
        SourceRequest: Record "SI Supply Req Header";
        ProdRequest: Record "SI Concrete Prod Request";
        Fact: Record "SI Prok Production Fact";
    begin
        case Rec."Node Type" of
            Rec."Node Type"::Request:
                case Rec."Request Scope" of
                    Rec."Request Scope"::SupplyRequest:
                        if SourceRequest.Get(Rec."Source No.") then
                            Page.Run(Page::"SI Supply Req Card", SourceRequest);
                    Rec."Request Scope"::ProductionRequest:
                        if ProdRequest.Get(Rec."Prod. Request Entry No.") then
                            Page.Run(Page::"SI Concrete Prod Req Card", ProdRequest);
                end;
            Rec."Node Type"::Fact:
                if Fact.Get(Rec."Fact Entry No.") then
                    Page.Run(Page::"SI Prok Production Fact Card", Fact);
        end;
    end;

    var
        IsGroupNode: Boolean;
        CanExport: Boolean;
        CanChooseRecipient: Boolean;
        NextEntryNo: Integer;
}
