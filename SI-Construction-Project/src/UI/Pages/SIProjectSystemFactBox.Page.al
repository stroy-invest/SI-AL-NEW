page 60014 "SI Project System FactBox"
{
    PageType = CardPart;
    SourceTable = Job;
    ApplicationArea = All;
    Caption = 'Реквізити проєкту';
    Editable = false;

    layout
    {
        area(Content)
        {
            group(Projection)
            {
                Caption = 'Реквізити проєкту';

                field(LocationDisplayName; LocationDisplayName)
                {
                    ApplicationArea = All;
                    Caption = 'Склад проєкту';
                }
                field("SI Internal Customer No."; Rec."SI Internal Customer No.")
                {
                    ApplicationArea = All;
                    Caption = 'Код внутр. клієнта';
                    DrillDown = true;
                    Editable = false;

                    trigger OnDrillDown()
                    var
                        InternalCustomer: Record Customer;
                    begin
                        if (Rec."SI Internal Customer No." <> '') and InternalCustomer.Get(Rec."SI Internal Customer No.") then
                            Page.Run(Page::"Customer Card", InternalCustomer);
                    end;
                }
                field(InternalCustomerDisplayName; InternalCustomerDisplayName)
                {
                    ApplicationArea = All;
                    Caption = 'Внутрішній клієнт';
                }
                field(ProjectionState; ProjectionState)
                {
                    ApplicationArea = All;
                    Caption = 'Стан проєкції';
                    Editable = false;
                }
                field("No."; Rec."No.")
                {
                    ApplicationArea = All;
                    Caption = 'BC Project';
                    Editable = false;
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(OpenInternalSICustomer)
            {
                ApplicationArea = All;
                Caption = 'Відкрити внутрішнього SI-клієнта';
                Image = Customer;
                Enabled = Rec."SI Internal Customer No." <> '';

                trigger OnAction()
                var
                    InternalCustomer: Record Customer;
                begin
                    if InternalCustomer.Get(Rec."SI Internal Customer No.") then
                        Page.Run(Page::"Customer Card", InternalCustomer);
                end;
            }
        }
    }

    trigger OnAfterGetRecord()
    var
        Customer: Record Customer;
        Location: Record Location;
    begin
        Clear(LocationDisplayName);
        Clear(InternalCustomerDisplayName);
        if (Rec."Location Code" <> '') and Location.Get(Rec."Location Code") then
            LocationDisplayName := Location.Name;
        if (Rec."SI Internal Customer No." <> '') and Customer.Get(Rec."SI Internal Customer No.") then
            InternalCustomerDisplayName := Customer.Name;
        ProjectionState := InternalCustomerMgt.GetProjectionState(Rec);
    end;

    var
        InternalCustomerMgt: Codeunit "SI Internal Customer Mgt.";
        ProjectionState: Text[50];
        LocationDisplayName: Text[100];
        InternalCustomerDisplayName: Text[100];
}
