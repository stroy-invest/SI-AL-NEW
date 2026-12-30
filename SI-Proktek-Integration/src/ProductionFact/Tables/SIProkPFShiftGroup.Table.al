table 57270 "SI Prok PF Shift Group"
{
    Caption = 'Група звіту за зміну';
    TableType = Temporary;
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Customer No."; Code[20]) { }
        field(2; "Item No."; Code[20]) { }
        field(3; "Variant Code"; Code[10]) { }
        field(4; "Recipe No."; Code[50]) { }
        field(5; "Revision No."; Integer) { }
        field(10; "Group No."; Integer) { }
        field(20; "Customer Name"; Text[100]) { }
        field(30; "Concrete Name"; Text[150]) { }
        field(40; "Recipe Name"; Text[150]) { }
        field(50; "Produced M3"; Decimal) { }
    }

    keys
    {
        key(PK; "Customer No.", "Item No.", "Variant Code", "Recipe No.", "Revision No.") { Clustered = true; }
    }
}
