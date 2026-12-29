codeunit 57261 "SI Prok Recipient Resolver"
{
    procedure CanChoose(Fact: Record "SI Prok Production Fact"): Boolean
    var
        Shipment: Record "SI Prok Shipment";
    begin
        if (Fact."Entry No." = 0) or IsNullGuid(Fact."Production UUID") or
           (Fact."Prod. Request Entry No." <> 0) then
            exit(false);
        Shipment.SetRange("Production UUID", Fact."Production UUID");
        if Shipment.FindFirst() then
            exit((Shipment."Production Fact Entry No." = Fact."Entry No.") and
                 (Shipment."Connection Code" = Fact."Connection Code") and
                 (Shipment."Prod. Request Entry No." = 0) and
                 (Shipment.Status = Shipment.Status::Open) and (Shipment."Closed At" = 0DT));
        exit(true);
    end;

    procedure Choose(FactEntryNo: Integer): Boolean
    var
        Fact: Record "SI Prok Production Fact";
        Selection: Record "SI Prok Production Fact" temporary;
        Shipment: Record "SI Prok Shipment";
        RecipientDialog: Page "SI Prok Choose Recipient";
        Snapshot: Codeunit "SI Prok Shipment Snapshot";
        OriginalUuid: Guid;
    begin
        Fact.Get(FactEntryNo);
        if not CanChoose(Fact) then
            Error('Отримувача можна вибирати лише для факту без заявки, якщо документ відвантаження не закрито.');
        OriginalUuid := Fact."Production UUID";
        RecipientDialog.SetSelection(Fact);
        if RecipientDialog.RunModal() <> Action::OK then
            exit(false);
        RecipientDialog.GetSelection(Selection);

        // The dialog holds no write locks. Re-read both records before changes.
        Fact.LockTable();
        Fact.Get(FactEntryNo);
        if Fact."Production UUID" <> OriginalUuid then
            Error('Ідентичність виробничого факту змінилася.');
        Shipment.LockTable();
        if not CanChoose(Fact) then
            Error('Контекст виробничого факту або стан документа відвантаження змінився.');
        ResolveSelection(Selection, WorkDate());
        CopyRecipient(Selection, Fact);
        Fact.Modify(true);

        Shipment.SetRange("Production UUID", Fact."Production UUID");
        if Shipment.FindFirst() then begin
            ApplyToShipment(Fact, Shipment);
            Snapshot.InitializeOpen(Shipment, false);
            Shipment.Modify(true);
        end;
        exit(true);
    end;

    procedure ResolveSelection(var Selection: Record "SI Prok Production Fact" temporary; AsOfDate: Date)
    var
        Project: Record Job;
        Site: Record "SI Construction Site";
        Customer: Record Customer;
        ShipTo: Record "Ship-to Address";
        Contact: Record Contact;
        Employee: Record Employee;
        Snapshot: Codeunit "SI Prok Shipment Snapshot";
        InternalCustomerMgt: Codeunit "SI Internal Customer Mgt.";
        ManagerNo: Code[20];
        AddressText: Text[250];
        Issue: Text;
    begin
        Clear(Selection."Recipient Name");
        Clear(Selection."Recipient Site Name");
        Clear(Selection."Recipient Address");
        Clear(Selection."Recipient Employee No.");
        Clear(Selection."Recipient Received By");
        case Selection."Recipient Type" of
            Selection."Recipient Type"::InternalProject:
                begin
                    Selection.TestField("Recipient Project No.");
                    Selection.TestField("Recipient Site Code");
                    Project.Get(Selection."Recipient Project No.");
                    Project.TestField("SI Construction Project", true);
                    InternalCustomerMgt.ValidateInternalSICustomer(Project, Customer);
                    Site.Get(Project."No.", Selection."Recipient Site Code");
                    Site.TestField(Status, Site.Status::Active);
                    ManagerNo := Snapshot.FindProjectManager(Project."No.", AsOfDate);
                    if (ManagerNo = '') or not Employee.Get(ManagerNo) then
                        Error('Для проєкту %1 визначте керівника проєкту.', Project."No.");
                    Selection."Recipient Employee No." := Snapshot.FindSupervisor(Site, AsOfDate);
                    if (Selection."Recipient Employee No." = '') or not Employee.Get(Selection."Recipient Employee No.") then
                        Error('Для майданчика %1 проєкту %2 визначте виконроба.', Site."Site Code", Project."No.");
                    Selection."Recipient Received By" := Snapshot.ShortName(Employee);
                    if not Snapshot.TryGetSiteAddress(Site, AddressText, Issue) then
                        Error('Не вдалося визначити адресу майданчика: %1', Issue);
                    Selection."Recipient Address" := AddressText;
                    Selection."Recipient Customer No." := Project."SI Internal Customer No.";
                    Selection."Recipient Ship-to Code" := Site."Ship-to Code";
                    Selection."Recipient Name" := CopyStr(Project.Description, 1, MaxStrLen(Selection."Recipient Name"));
                    Selection."Recipient Site Name" := Site.Name;
                    Clear(Selection."Recipient Contact No.");
                end;
            Selection."Recipient Type"::ExternalCustomer:
                begin
                    Selection.TestField("Recipient Customer No.");
                    Selection.TestField("Recipient Contact No.");
                    Customer.Get(Selection."Recipient Customer No.");
                    Customer.TestField("SI Customer Type", Customer."SI Customer Type"::External);
                    if not IsCustomerPerson(Customer."No.", Selection."Recipient Contact No.") then
                        Error('Виберіть контактну особу цього замовника.');
                    Contact.Get(Selection."Recipient Contact No.");
                    Selection."Recipient Name" := Customer.Name;
                    Selection."Recipient Received By" := Contact.Name;
                    if Selection."Recipient Ship-to Code" <> '' then begin
                        ShipTo.Get(Customer."No.", Selection."Recipient Ship-to Code");
                        Selection."Recipient Site Name" := ShipTo.Name;
                        Selection."Recipient Address" := Snapshot.MakeAddress(ShipTo.City, ShipTo.Address, ShipTo."Address 2");
                    end else begin
                        Selection."Recipient Site Name" := Customer.Name;
                        Selection."Recipient Address" := Snapshot.MakeAddress(Customer.City, Customer.Address, Customer."Address 2");
                    end;
                    Clear(Selection."Recipient Project No.");
                    Clear(Selection."Recipient Site Code");
                end;
            else
                Error('Виберіть тип отримувача.');
        end;
        Selection.TestField("Recipient Name");
        Selection.TestField("Recipient Address");
        Selection.TestField("Recipient Received By");
    end;

    procedure IsCustomerPerson(CustomerNo: Code[20]; ContactNo: Code[20]): Boolean
    var
        Contact: Record Contact;
    begin
        if not Contact.Get(ContactNo) then
            exit(false);
        if Contact.Type <> Contact.Type::Person then
            exit(false);
        if HasCustomerRelation(CustomerNo, Contact."No.") then
            exit(true);
        if Contact."Company No." <> '' then
            exit(HasCustomerRelation(CustomerNo, Contact."Company No."));
        exit(false);
    end;

    local procedure HasCustomerRelation(CustomerNo: Code[20]; ContactNo: Code[20]): Boolean
    var
        Relation: Record "Contact Business Relation";
    begin
        Relation.SetRange("Link to Table", Relation."Link to Table"::Customer);
        Relation.SetRange("No.", CustomerNo);
        Relation.SetRange("Contact No.", ContactNo);
        exit(not Relation.IsEmpty());
    end;

    procedure LoadCustomerContacts(CustomerNo: Code[20]; var TempContact: Record Contact temporary)
    var
        Relation: Record "Contact Business Relation";
        Contact: Record Contact;
        Person: Record Contact;
    begin
        TempContact.Reset();
        TempContact.DeleteAll();
        Relation.SetRange("Link to Table", Relation."Link to Table"::Customer);
        Relation.SetRange("No.", CustomerNo);
        if Relation.FindSet() then
            repeat
                if Contact.Get(Relation."Contact No.") then
                    if Contact.Type = Contact.Type::Person then
                        AddPerson(Contact, TempContact)
                    else begin
                        Person.Reset();
                        Person.SetRange(Type, Person.Type::Person);
                        Person.SetRange("Company No.", Contact."No.");
                        if Person.FindSet() then
                            repeat
                                AddPerson(Person, TempContact);
                            until Person.Next() = 0;
                    end;
            until Relation.Next() = 0;
    end;

    local procedure AddPerson(Contact: Record Contact; var TempContact: Record Contact temporary)
    begin
        if TempContact.Get(Contact."No.") then
            exit;
        TempContact := Contact;
        TempContact.Insert(false);
    end;

    // A manual request is already the authoritative recipient selection.
    // Snapshot its Customer/Ship-to/contact without the mandatory-address or
    // mandatory-contact rules used by the separate no-order selection dialog.
    procedure SnapshotManualRecipient(Request: Record "SI Concrete Prod Request"; var Fact: Record "SI Prok Production Fact")
    var
        Customer: Record Customer;
        ShipTo: Record "Ship-to Address";
        Contact: Record Contact;
        Snapshot: Codeunit "SI Prok Shipment Snapshot";
    begin
        Fact."Recipient Type" := Fact."Recipient Type"::ExternalCustomer;
        Clear(Fact."Recipient Project No.");
        Clear(Fact."Recipient Site Code");
        Clear(Fact."Recipient Employee No.");
        Fact."Recipient Customer No." := Request."Customer No.";
        Fact."Recipient Ship-to Code" := Request."Ship-to Code";
        Fact."Recipient Contact No." := Request."Recipient Contact No.";
        Fact."Recipient Name" := Request."Customer No.";
        Clear(Fact."Recipient Site Name");
        Clear(Fact."Recipient Address");
        Clear(Fact."Recipient Received By");
        if Customer.Get(Request."Customer No.") then begin
            Fact."Recipient Name" := Customer.Name;
            if Request."Ship-to Code" = '' then begin
                Fact."Recipient Site Name" := Customer.Name;
                Fact."Recipient Address" := Snapshot.MakeAddress(Customer.City, Customer.Address, Customer."Address 2");
            end;
        end;
        if Request."Ship-to Code" <> '' then
            if ShipTo.Get(Request."Customer No.", Request."Ship-to Code") then begin
                Fact."Recipient Site Name" := ShipTo.Name;
                Fact."Recipient Address" := Snapshot.MakeAddress(ShipTo.City, ShipTo.Address, ShipTo."Address 2");
            end;
        if Fact."Recipient Site Name" = '' then
            Fact."Recipient Site Name" := Fact."Recipient Name";
        if Contact.Get(Request."Recipient Contact No.") then
            Fact."Recipient Received By" := Contact.Name;
    end;

    procedure ApplyToShipment(Fact: Record "SI Prok Production Fact"; var Shipment: Record "SI Prok Shipment")
    var
        Request: Record "SI Concrete Prod Request";
    begin
        if Fact."Recipient Type" = Fact."Recipient Type"::None then
            exit;
        if (Fact."Prod. Request Entry No." <> 0) or (Shipment."Prod. Request Entry No." <> 0) then begin
            // Only this new scenario may copy a linked request's recipient.
            // Keep existing unlinked/internal routes unchanged.
            if (Fact."Prod. Request Entry No." <> Shipment."Prod. Request Entry No.") or
               not Request.Get(Fact."Prod. Request Entry No.") then
                exit;
            if not Request.IsManualExternal() or
               (Fact."Order UUID" <> Request."Proktek Order UUID") or
               (Fact."Recipient Type" <> Fact."Recipient Type"::ExternalCustomer) or
               (Fact."Recipient Customer No." <> Request."Customer No.") then
                exit;
        end;
        Shipment.TestField(Status, Shipment.Status::Open);
        Shipment.TestField("Closed At", 0DT);
        Shipment.TestField("Production UUID", Fact."Production UUID");
        Shipment.TestField("Production Fact Entry No.", Fact."Entry No.");
        Shipment.TestField("Connection Code", Fact."Connection Code");
        Shipment."Recipient Type" := Fact."Recipient Type";
        Shipment."Delivery Project No." := Fact."Recipient Project No.";
        Shipment."Delivery Site Code" := Fact."Recipient Site Code";
        Shipment."Delivery Customer No." := Fact."Recipient Customer No.";
        Shipment."Delivery Ship-to Code" := Fact."Recipient Ship-to Code";
        Shipment."Delivery Recipient Name" := Fact."Recipient Name";
        Shipment."Delivery Site Name" := Fact."Recipient Site Name";
        Shipment."Delivery Address" := Fact."Recipient Address";
        Shipment."Received By Employee No." := Fact."Recipient Employee No.";
        Shipment."Received By Contact No." := Fact."Recipient Contact No.";
        Shipment."Received By Name" := Fact."Recipient Received By";
        Shipment."Received By Manual" := false;
    end;

    local procedure CopyRecipient(Selection: Record "SI Prok Production Fact" temporary; var Fact: Record "SI Prok Production Fact")
    begin
        Fact."Recipient Type" := Selection."Recipient Type";
        Fact."Recipient Project No." := Selection."Recipient Project No.";
        Fact."Recipient Site Code" := Selection."Recipient Site Code";
        Fact."Recipient Customer No." := Selection."Recipient Customer No.";
        Fact."Recipient Contact No." := Selection."Recipient Contact No.";
        Fact."Recipient Ship-to Code" := Selection."Recipient Ship-to Code";
        Fact."Recipient Name" := Selection."Recipient Name";
        Fact."Recipient Site Name" := Selection."Recipient Site Name";
        Fact."Recipient Address" := Selection."Recipient Address";
        Fact."Recipient Employee No." := Selection."Recipient Employee No.";
        Fact."Recipient Received By" := Selection."Recipient Received By";
    end;
}
