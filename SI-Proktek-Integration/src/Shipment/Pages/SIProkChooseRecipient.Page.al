page 57261 "SI Prok Choose Recipient"
{
    PageType = StandardDialog;
    ApplicationArea = All;
    Caption = 'Вибрати отримувача';

    layout
    {
        area(Content)
        {
            field(RecipientType; SelectedType)
            {
                ApplicationArea = All;
                Caption = 'Тип отримувача';
                OptionCaption = 'Внутрішній проєкт,Зовнішній замовник';
                trigger OnValidate()
                begin
                    Clear(SelectedProjectNo);
                    Clear(SelectedSiteCode);
                    ClearExternal();
                    UpdateVisibility();
                end;
            }
            group(InternalRecipient)
            {
                Caption = 'Внутрішній проєкт';
                Visible = IsInternal;
                field(ProjectNo; SelectedProjectNo)
                {
                    ApplicationArea = All;
                    Caption = 'Проєкт';
                    ShowMandatory = true;
                    TableRelation = Job."No." where("SI Construction Project" = const(true));
                    trigger OnValidate()
                    begin
                        Clear(SelectedSiteCode);
                    end;
                }
                field(SiteCode; SelectedSiteCode)
                {
                    ApplicationArea = All;
                    Caption = 'Майданчик';
                    ShowMandatory = true;
                    trigger OnLookup(var Text: Text): Boolean
                    var
                        Site: Record "SI Construction Site";
                        SiteList: Page "SI Prok Recipient Sites";
                    begin
                        if SelectedProjectNo = '' then
                            Error('Спочатку виберіть проєкт.');
                        Site.SetRange("Project No.", SelectedProjectNo);
                        Site.SetRange(Status, Site.Status::Active);
                        SiteList.SetTableView(Site);
                        SiteList.LookupMode(true);
                        if SiteList.RunModal() <> Action::LookupOK then
                            exit(false);
                        SiteList.GetRecord(Site);
                        SelectedSiteCode := Site."Site Code";
                        Text := Site."Site Code";
                        exit(true);
                    end;
                }
            }
            group(ExternalRecipient)
            {
                Caption = 'Зовнішній замовник';
                Visible = IsExternal;
                field(CustomerNo; SelectedCustomerNo)
                {
                    ApplicationArea = All;
                    Caption = 'Клієнт';
                    ShowMandatory = true;
                    TableRelation = Customer."No." where("SI Customer Type" = const(External));
                    trigger OnValidate()
                    begin
                        Clear(SelectedContactNo);
                        Clear(SelectedShipToCode);
                    end;
                }
                field(ContactNo; SelectedContactNo)
                {
                    ApplicationArea = All;
                    Caption = 'Контактна особа';
                    ShowMandatory = true;
                    trigger OnLookup(var Text: Text): Boolean
                    var
                        Contact: Record Contact temporary;
                        ContactList: Page "SI Prok Recipient Contacts";
                    begin
                        if SelectedCustomerNo = '' then
                            Error('Спочатку виберіть клієнта.');
                        ContactList.Load(SelectedCustomerNo);
                        ContactList.LookupMode(true);
                        if ContactList.RunModal() <> Action::LookupOK then
                            exit(false);
                        ContactList.GetRecord(Contact);
                        SelectedContactNo := Contact."No.";
                        Text := Contact."No.";
                        exit(true);
                    end;
                }
                field(ShipToCode; SelectedShipToCode)
                {
                    ApplicationArea = All;
                    Caption = 'Адреса доставки (Ship-to)';
                    ToolTip = 'Якщо не вибрано, використовується адреса з картки клієнта.';
                    trigger OnLookup(var Text: Text): Boolean
                    var
                        ShipTo: Record "Ship-to Address";
                        ShipToList: Page "Ship-to Address List";
                    begin
                        if SelectedCustomerNo = '' then
                            Error('Спочатку виберіть клієнта.');
                        ShipTo.SetRange("Customer No.", SelectedCustomerNo);
                        ShipToList.SetTableView(ShipTo);
                        ShipToList.LookupMode(true);
                        if ShipToList.RunModal() <> Action::LookupOK then
                            exit(false);
                        ShipToList.GetRecord(ShipTo);
                        SelectedShipToCode := ShipTo.Code;
                        Text := ShipTo.Code;
                        exit(true);
                    end;
                }
            }
        }
    }

    trigger OnOpenPage()
    begin
        UpdateVisibility();
    end;

    trigger OnQueryClosePage(CloseAction: Action): Boolean
    var
        Resolver: Codeunit "SI Prok Recipient Resolver";
    begin
        if CloseAction in [Action::OK, Action::LookupOK] then begin
            if SelectedType = SelectedType::InternalProject then
                Selection."Recipient Type" := Selection."Recipient Type"::InternalProject
            else
                Selection."Recipient Type" := Selection."Recipient Type"::ExternalCustomer;
            Selection."Recipient Project No." := SelectedProjectNo;
            Selection."Recipient Site Code" := SelectedSiteCode;
            Selection."Recipient Customer No." := SelectedCustomerNo;
            Selection."Recipient Contact No." := SelectedContactNo;
            Selection."Recipient Ship-to Code" := SelectedShipToCode;
            Resolver.ResolveSelection(Selection, WorkDate());
        end;
        exit(true);
    end;

    procedure SetSelection(Fact: Record "SI Prok Production Fact")
    begin
        Selection := Fact;
        if Fact."Recipient Type" = Fact."Recipient Type"::ExternalCustomer then
            SelectedType := SelectedType::ExternalCustomer
        else
            SelectedType := SelectedType::InternalProject;
        SelectedProjectNo := Fact."Recipient Project No.";
        SelectedSiteCode := Fact."Recipient Site Code";
        SelectedCustomerNo := Fact."Recipient Customer No.";
        SelectedContactNo := Fact."Recipient Contact No.";
        SelectedShipToCode := Fact."Recipient Ship-to Code";
    end;

    procedure GetSelection(var Result: Record "SI Prok Production Fact" temporary)
    begin
        Result := Selection;
    end;

    local procedure ClearExternal()
    begin
        Clear(SelectedCustomerNo);
        Clear(SelectedContactNo);
        Clear(SelectedShipToCode);
    end;

    local procedure UpdateVisibility()
    begin
        IsInternal := SelectedType = SelectedType::InternalProject;
        IsExternal := SelectedType = SelectedType::ExternalCustomer;
    end;

    var
        Selection: Record "SI Prok Production Fact" temporary;
        SelectedType: Option InternalProject,ExternalCustomer;
        SelectedProjectNo: Code[20];
        SelectedSiteCode: Code[20];
        SelectedCustomerNo: Code[20];
        SelectedContactNo: Code[20];
        SelectedShipToCode: Code[10];
        IsInternal: Boolean;
        IsExternal: Boolean;
}
