page 57286 "SI Prok External Prod Req Card"
{
    PageType = Card;
    SourceTable = "SI Concrete Prod Request";
    SourceTableView = where("Source Type" = const(Manual),
        "Recipient Type" = const(ExternalCustomer), "Creation Mode" = const(Planned));
    Caption = 'Заявка на виробництво бетону';
    ApplicationArea = All;
    UsageCategory = None;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            group(Request)
            {
                Caption = 'Заявка';
                field(CustomerDisplay; CustomerDisplay)
                {
                    ApplicationArea = All;
                    Caption = 'Замовник';
                    Editable = CanEditRequest;
                    Lookup = true;
                    trigger OnLookup(var Text: Text): Boolean
                    var
                        Customer: Record Customer;
                        Customers: Page "Customer List";
                    begin
                        RequestMgt.AssertEditable(Rec);
                        CurrPage.SaveRecord();
                        Commit();
                        Customer.SetRange("SI Customer Type", Customer."SI Customer Type"::External);
                        Customers.SetTableView(Customer);
                        Customers.LookupMode(true);
                        Customers.Editable(false);
                        if Customers.RunModal() <> Action::LookupOK then
                            exit(false);
                        Customers.GetRecord(Customer);
                        Rec.Validate("Customer No.", Customer."No.");
                        Rec.Modify(true);
                        UpdatePresentation();
                        Text := CustomerDisplay;
                        CurrPage.Update(false);
                        exit(true);
                    end;

                    trigger OnValidate()
                    begin
                        // Lookup owns the link; do not persist free-text names.
                        if CustomerDisplay <> GetCustomerName() then
                            Error('Виберіть замовника зі списку (…).');
                    end;
                }
                field(ConcreteDisplay; ConcreteDisplay)
                {
                    ApplicationArea = All;
                    Caption = 'Бетон';
                    Editable = CanEditRequest;
                    Lookup = true;
                    trigger OnLookup(var Text: Text): Boolean
                    var
                        Recipe: Record "SI Concrete Recipe";
                        ConcreteList: Page "SI Prok Concrete Pick";
                    begin
                        RequestMgt.AssertEditable(Rec);
                        CurrPage.SaveRecord();
                        Commit();
                        ConcreteList.LookupMode(true);
                        if ConcreteList.RunModal() <> Action::LookupOK then
                            exit(false);
                        ConcreteList.GetRecord(Recipe);
                        // The catalogue enforces one recipe per Item/Variant.
                        // Save only the product identity here, not its revision.
                        if (Rec."Item No." <> Recipe."Item No.") or
                           (Rec."Variant Code" <> Recipe."Variant Code") then begin
                            Rec.Validate("Item No.", Recipe."Item No.");
                            Rec.Validate("Variant Code", Recipe."Variant Code");
                            // Explicit reset also covers a transition to the base variant.
                            Clear(Rec."Recipe No.");
                            Clear(Rec."Recipe Revision No.");
                            Clear(Rec."Recipe Snapshot Entry No.");
                            Clear(Rec."Formula Code");
                            Clear(Rec."Formula Description");
                            Rec."Recipe Type" := Rec."Recipe Type"::"Not Selected";
                            Rec.Status := Rec.Status::New;
                            Rec.Validate("Unit of Measure Code", Recipe."Output UoM Code");
                            Rec.Modify(true);
                        end;
                        UpdatePresentation();
                        Text := ConcreteDisplay;
                        CurrPage.Update(false);
                        exit(true);
                    end;

                    trigger OnValidate()
                    begin
                        if ConcreteDisplay <> GetConcreteName(Rec."Item No.", Rec."Variant Code") then
                            Error('Виберіть бетон зі списку (…).');
                    end;
                }
                field(RecipeDisplay; RecipeDisplay)
                {
                    ApplicationArea = All;
                    Caption = 'Рецептура';
                    Editable = CanEditRequest;
                    Lookup = true;
                    trigger OnLookup(var Text: Text): Boolean
                    begin
                        RequestMgt.AssertEditable(Rec);
                        CurrPage.SaveRecord();
                        Commit();
                        RequestMgt.SelectManualRecipe(Rec);
                        UpdatePresentation();
                        Text := RecipeDisplay;
                        CurrPage.Update(false);
                        exit(true);
                    end;

                    trigger OnValidate()
                    begin
                        if RecipeDisplay <> Rec."Formula Description" then
                            Error('Виберіть рецептуру зі списку (…).');
                    end;
                }
                field(QuantityM3; QuantityValue)
                {
                    ApplicationArea = All;
                    Caption = 'Кількість, м³';
                    DecimalPlaces = 0 : 5;
                    Editable = CanEditRequest;
                    trigger OnValidate()
                    begin
                        RequestMgt.AssertEditable(Rec);
                        Rec.Validate(Quantity, QuantityValue);
                        Rec.Modify(true);
                        UpdatePresentation();
                        CurrPage.Update(false);
                    end;
                }
                field(RequiredAt; RequiredDateTimeValue)
                {
                    ApplicationArea = All;
                    Caption = 'Дата/час';
                    Editable = CanEditRequest;
                    trigger OnValidate()
                    begin
                        RequestMgt.AssertEditable(Rec);
                        Rec.Validate("Required Date/Time", RequiredDateTimeValue);
                        Rec.Modify(true);
                        UpdatePresentation();
                        CurrPage.Update(false);
                    end;
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(ConfirmRequest)
            {
                ApplicationArea = All;
                Caption = 'Підтвердити заявку';
                Image = Approve;
                Enabled = CanEditRequest;
                trigger OnAction()
                begin
                    CurrPage.SaveRecord();
                    RequestMgt.ConfirmManualExternal(Rec);
                    UpdatePresentation();
                    CurrPage.Update(false);
                    Message('Заявку підтверджено. Виробниче замовлення BC створено.');
                end;
            }
            action(SendToProktek)
            {
                ApplicationArea = All;
                Caption = 'Передати / звірити з Proktek';
                Image = SendTo;
                Enabled = CanSendMES;
                trigger OnAction()
                var
                    OrderSync: Codeunit "SI Prok Order Sync";
                begin
                    CurrPage.SaveRecord();
                    OrderSync.SendOrder(Rec);
                    UpdatePresentation();
                    CurrPage.Update(false);
                end;
            }
            action(ViewProductionPlan)
            {
                ApplicationArea = All;
                Caption = 'План виробництва';
                Image = View;
                Enabled = HasPlan;
                trigger OnAction()
                var
                    Plan: Record "SI Prok Production Plan";
                begin
                    if Plan.Get(Rec."Entry No.") then
                        Page.Run(Page::"SI Prok Production Plan Card", Plan);
                end;
            }
            action(ViewBCProductionOrder)
            {
                ApplicationArea = All;
                Caption = 'Виробниче замовлення BC';
                Image = View;
                Enabled = HasPlan;
                trigger OnAction()
                var
                    Plan: Record "SI Prok Production Plan";
                    ProdOrder: Record "Production Order";
                begin
                    if Plan.Get(Rec."Entry No.") then
                        if ProdOrder.Get(Plan."BC Prod. Order Status", Plan."BC Prod. Order No.") then
                            case ProdOrder.Status of
                                ProdOrder.Status::"Firm Planned":
                                    Page.Run(Page::"Firm Planned Prod. Order", ProdOrder);
                                ProdOrder.Status::Released:
                                    Page.Run(Page::"Released Production Order", ProdOrder);
                            end;
                end;
            }
        }
        area(Promoted)
        {
            actionref(ConfirmPromoted; ConfirmRequest) { }
            actionref(SendPromoted; SendToProktek) { }
        }
    }

    trigger OnAfterGetCurrRecord()
    begin
        UpdatePresentation();
    end;

    local procedure UpdatePresentation()
    var
        Plan: Record "SI Prok Production Plan";
    begin
        CanEditRequest := RequestMgt.CanEdit(Rec);
        CanSendMES := RequestMgt.CanMESExport(Rec) or
            (Rec.IsManualExternal() and (Rec."MES Sync Status" = Rec."MES Sync Status"::"Pending Reconciliation"));
        HasPlan := Plan.Get(Rec."Entry No.");
        CustomerDisplay := GetCustomerName();
        ConcreteDisplay := GetConcreteName(Rec."Item No.", Rec."Variant Code");
        RecipeDisplay := Rec."Formula Description";
        QuantityValue := Rec.Quantity;
        RequiredDateTimeValue := Rec."Required Date/Time";
    end;

    local procedure GetCustomerName(): Text[150]
    var
        Customer: Record Customer;
    begin
        if Customer.Get(Rec."Customer No.") then
            exit(Customer.Name);
        exit('');
    end;

    local procedure GetConcreteName(ItemNo: Code[20]; VariantCode: Code[10]): Text[250]
    var
        ConcreteList: Page "SI Prok Concrete Pick";
    begin
        exit(ConcreteList.GetConcreteName(ItemNo, VariantCode));
    end;

    var
        RequestMgt: Codeunit "SI Concrete Prod Req Mgt.";
        CustomerDisplay: Text[150];
        ConcreteDisplay: Text[250];
        RecipeDisplay: Text[150];
        QuantityValue: Decimal;
        RequiredDateTimeValue: DateTime;
        CanEditRequest: Boolean;
        CanSendMES: Boolean;
        HasPlan: Boolean;
}
