page 57285 "SI Prok Recipe Revision Pick"
{
    PageType = List;
    SourceTable = "SI Concrete Recipe Revision";
    Caption = 'Вибір рецептури';
    ApplicationArea = All;
    UsageCategory = None;
    Editable = false;
    InsertAllowed = false;
    DeleteAllowed = false;
    layout
    {
        area(Content)
        {
            repeater(Revisions)
            {
                field(RecipeName; RecipeName) { ApplicationArea = All; Caption = 'Рецептура'; }
                field("Revision No."; Rec."Revision No.") { ApplicationArea = All; }
                field("Valid From"; Rec."Valid From") { ApplicationArea = All; }
                field("Valid To"; Rec."Valid To") { ApplicationArea = All; }
            }
        }
    }

    trigger OnAfterGetRecord()
    var
        Recipe: Record "SI Concrete Recipe";
    begin
        Clear(RecipeName);
        if Recipe.Get(Rec."Recipe No.") then
            RecipeName := Recipe.Description;
    end;

    var
        RecipeName: Text[150];
}
