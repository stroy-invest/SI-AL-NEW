page 57287 "SI Prok Concrete Pick"
{
    PageType = List;
    SourceTable = "SI Concrete Recipe";
    Caption = 'Вибір бетону';
    ApplicationArea = All;
    UsageCategory = None;
    Editable = false;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Products)
            {
                field(ConcreteName; ConcreteName)
                {
                    ApplicationArea = All;
                    Caption = 'Бетон';
                }
            }
        }
    }

    trigger OnOpenPage()
    begin
        Rec.SetFilter("Item No.", '<>%1', '');
    end;

    trigger OnAfterGetRecord()
    begin
        ConcreteName := GetConcreteName(Rec."Item No.", Rec."Variant Code");
    end;

    procedure GetConcreteName(ItemNo: Code[20]; VariantCode: Code[10]): Text[250]
    var
        Item: Record Item;
        Variant: Record "Item Variant";
        Name: Text;
    begin
        if not Item.Get(ItemNo) then
            exit('');
        Name := Item.Description;
        if (VariantCode <> '') and Variant.Get(ItemNo, VariantCode) then
            if Variant.Description <> '' then
                if (Name = '') or (StrPos(UpperCase(Variant.Description), UpperCase(Name)) = 1) then
                    Name := Variant.Description
                else
                    Name += ' / ' + Variant.Description;
        exit(CopyStr(Name, 1, 250));
    end;

    var
        ConcreteName: Text[250];
}
