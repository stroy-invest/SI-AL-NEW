page 57262 "SI Prok Recipient Sites"
{
    PageType = List;
    SourceTable = "SI Construction Site";
    ApplicationArea = All;
    Caption = 'Будівельні майданчики';
    Editable = false;
    UsageCategory = None;
    layout
    {
        area(Content)
        {
            repeater(Sites)
            {
                field("Site Code"; Rec."Site Code") { ApplicationArea = All; }
                field(Name; Rec.Name) { ApplicationArea = All; }
                field("Ship-to Code"; Rec."Ship-to Code") { ApplicationArea = All; }
            }
        }
    }
}
