page 57263 "SI Prok Recipient Contacts"
{
    PageType = List;
    SourceTable = Contact;
    SourceTableTemporary = true;
    ApplicationArea = All;
    Caption = 'Контактні особи замовника';
    Editable = false;
    UsageCategory = None;
    layout
    {
        area(Content)
        {
            repeater(Contacts)
            {
                field("No."; Rec."No.") { ApplicationArea = All; }
                field(Name; Rec.Name) { ApplicationArea = All; }
                field("Company Name"; Rec."Company Name") { ApplicationArea = All; }
                field("Phone No."; Rec."Phone No.") { ApplicationArea = All; }
            }
        }
    }

    procedure Load(CustomerNo: Code[20])
    var
        Resolver: Codeunit "SI Prok Recipient Resolver";
    begin
        Resolver.LoadCustomerContacts(CustomerNo, Rec);
        if Rec.IsEmpty() then
            Error('У клієнта %1 немає пов’язаних контактних осіб.', CustomerNo);
        Rec.FindFirst();
    end;
}
