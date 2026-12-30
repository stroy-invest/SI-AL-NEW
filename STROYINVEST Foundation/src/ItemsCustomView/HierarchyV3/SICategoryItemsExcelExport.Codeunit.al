codeunit 50297 "SI Category Items Excel Export"
{
    procedure Export(CategoryCode: Code[20])
    var
        Category: Record "Item Category";
        Excel: Record "Excel Buffer" temporary;
        Visited: List of [Code[20]];
        SheetNameLbl: Label 'Аркуш1', Locked = true;
        FileNameLbl: Label 'Items_%1_%2.xlsx', Locked = true;
        InvalidCategoryErr: Label 'Категорію товарів не знайдено.';
        RowCount: Integer;
        SafeCode: Text;
    begin
        if CategoryCode = '' then
            Error(InvalidCategoryErr);
        if not Category.Get(CategoryCode) then
            Error(InvalidCategoryErr);

        Excel.NewRow();
        AddText(Excel, 'ItemCode', true);
        AddText(Excel, 'ItemName', true);
        AddText(Excel, 'VariantCode', true);
        AddText(Excel, 'VariantName', true);
        RowCount := 1;
        AddCategory(Excel, CategoryCode, Visited, RowCount);

        Excel.CreateNewBook(SheetNameLbl);
        Excel.WriteSheet(SheetNameLbl, CompanyName, UserId);
        Excel.CloseBook();
        SafeCode := ConvertStr(CategoryCode, '\/:*?"<>|', '_________');
        Excel.SetFriendlyFilename(StrSubstNo(FileNameLbl, SafeCode, Format(Today(), 0, '<Year4><Month,2><Day,2>')));
        Excel.OpenExcel();
    end;

    local procedure AddCategory(var Excel: Record "Excel Buffer" temporary; CategoryCode: Code[20]; var Visited: List of [Code[20]]; var RowCount: Integer)
    var
        Child: Record "Item Category";
        Item: Record Item;
        ItemVariant: Record "Item Variant";
    begin
        if Visited.Contains(CategoryCode) then
            exit;
        Visited.Add(CategoryCode);

        Item.SetRange("Item Category Code", CategoryCode);
        Item.SetCurrentKey("Item Category Code", "No.");
        if Item.FindSet() then
            repeat
                AddRow(Excel, Item."No.", Item.Description, '', '', RowCount);
                ItemVariant.SetRange("Item No.", Item."No.");
                ItemVariant.SetCurrentKey("Item No.", Code);
                if ItemVariant.FindSet() then
                    repeat
                        AddRow(Excel, Item."No.", Item.Description, ItemVariant.Code, ItemVariant.Description, RowCount);
                    until ItemVariant.Next() = 0;
            until Item.Next() = 0;

        Child.SetRange("Parent Category", CategoryCode);
        if Child.FindSet() then
            repeat
                AddCategory(Excel, Child.Code, Visited, RowCount);
            until Child.Next() = 0;
    end;

    local procedure AddRow(var Excel: Record "Excel Buffer" temporary; ItemCode: Text; ItemName: Text; VariantCode: Text; VariantName: Text; var RowCount: Integer)
    var
        RowLimitErr: Label 'Кількість рядків перевищує обмеження Excel.';
    begin
        if RowCount >= 1048576 then
            Error(RowLimitErr);
        Excel.NewRow();
        AddText(Excel, ItemCode, false);
        AddText(Excel, ItemName, false);
        AddText(Excel, VariantCode, false);
        AddText(Excel, VariantName, false);
        RowCount += 1;
    end;

    local procedure AddText(var Excel: Record "Excel Buffer" temporary; Value: Text; Bold: Boolean)
    begin
        Excel.AddColumn(Value, false, '', Bold, false, false, '@', Excel."Cell Type"::Text);
    end;
}
