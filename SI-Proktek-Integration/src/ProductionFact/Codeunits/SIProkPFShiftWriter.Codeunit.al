codeunit 57273 "SI Prok PF Shift Writer"
{
    // The styles are indexed in Resources/ShiftReportTemplate.xlsx.
    // B:F detail and B:E grand summary follow the accounting team's sample.
    var
        Rows: TextBuilder;
        Merges: TextBuilder;
        RowNo: Integer;
        MergeCount: Integer;

    procedure Start(FromDateTime: DateTime; ToDateTime: DateTime)
    begin
        Clear(Rows);
        Clear(Merges);
        RowNo := 1;
        MergeCount := 0;
        AddMergedTitle('ЗВІТ ВИРОБНИЦТВА ЗА ЗМІНУ ДЛЯ БУХГАЛТЕРІЇ', 16, '23');
        NextRow('22');
        AddTextCell('B', 'Початок зміни', 17);
        AddEmptyCell('C', 17);
        AddDateTimeCell('D', FromDateTime, 3);
        AddTextCell('E', 'Кінець зміни', 2);
        AddDateTimeCell('F', ToDateTime, 3);
        AddMerge('B', 'C');
        EndRow();
        BlankRow();
    end;

    procedure AddConcrete(CustomerName: Text; ConcreteName: Text; RecipeName: Text; ProducedM3: Decimal)
    begin
        NextRow('32');
        AddTextCell('B', 'ЗАМОВНИК', 4);
        AddTextCell('C', CustomerName, 18);
        AddEmptyCell('D', 18);
        AddEmptyCell('E', 18);
        AddEmptyCell('F', 18);
        AddMerge('C', 'F');
        EndRow();

        NextRow(WrappedHeight(ConcreteName, RecipeName, 22));
        AddTextCell('B', 'Бетон', 18);
        AddEmptyCell('C', 18);
        AddTextCell('D', ConcreteName, 5);
        AddTextCell('E', 'Рецептура', 4);
        AddTextCell('F', RecipeName, 5);
        AddMerge('B', 'C');
        EndRow();

        NextRow('18');
        AddTextCell('B', 'Вироблена кількість, м³', 19);
        AddEmptyCell('C', 19);
        AddNumberCell('D', ProducedM3, 6);
        AddMerge('B', 'C');
        EndRow();
        BlankRow();

        AddMergedTitle('ПІДСУМКОВІ ВИТРАТИ МАТЕРІАЛІВ', 20, '18');
        NextRow('18');
        AddTextCell('C', 'План, кг', 21);
        AddEmptyCell('D', 21);
        AddMerge('C', 'D');
        EndRow();
        NextRow('23');
        AddTextCell('B', 'Матеріал', 7);
        AddTextCell('C', 'на м³', 7);
        AddTextCell('D', 'на обсяг', 7);
        AddTextCell('E', 'Факт, кг', 7);
        AddTextCell('F', 'Відхилення, кг', 7);
        EndRow();
    end;

    procedure AddMaterial(MaterialName: Text; NormPerM3: Decimal; PlanKg: Decimal; ActualKg: Decimal; Highlight: Boolean)
    var
        NameStyle: Integer;
        NumberStyle: Integer;
        DeltaStyle: Integer;
    begin
        GetMaterialStyles(Highlight, NameStyle, NumberStyle, DeltaStyle);
        NextRow(WrappedHeight(MaterialName, '', 28));
        AddTextCell('B', MaterialName, NameStyle);
        AddNumberCell('C', NormPerM3, NumberStyle);
        AddNumberCell('D', PlanKg, NumberStyle);
        AddNumberCell('E', ActualKg, NumberStyle);
        AddNumberCell('F', ActualKg - PlanKg, DeltaStyle);
        EndRow();
    end;

    procedure AddVolumeTotal(Heading: Text; ProducedM3: Decimal)
    var
        NameStyle: Integer;
        NumberStyle: Integer;
    begin
        NameStyle := 22;
        NumberStyle := 14;
        if Heading = 'ВСЬОГО ЗА ЗМІНУ, м³' then begin
            NameStyle := 23;
            NumberStyle := 15;
        end;
        NextRow('18');
        AddTextCell('B', Heading, NameStyle);
        AddEmptyCell('C', NameStyle);
        AddNumberCell('D', ProducedM3, NumberStyle);
        AddMerge('B', 'C');
        EndRow();
    end;

    procedure AddGrandMaterialsTitle()
    begin
        AddMergedTitle('ЗАГАЛЬНІ ВИТРАТИ МАТЕРІАЛІВ НА ВИРОБНИЦТВО ЗА ПЕРІОД', 20, '18');
        NextRow('23');
        AddTextCell('B', 'Матеріал', 7);
        AddTextCell('C', 'План, кг', 7);
        AddTextCell('D', 'Факт, кг', 7);
        AddTextCell('E', 'Відхилення, кг', 7);
        EndRow();
    end;

    procedure AddGrandMaterial(MaterialName: Text; PlanKg: Decimal; ActualKg: Decimal; Highlight: Boolean)
    var
        NameStyle: Integer;
        NumberStyle: Integer;
        DeltaStyle: Integer;
    begin
        GetMaterialStyles(Highlight, NameStyle, NumberStyle, DeltaStyle);
        NextRow(WrappedHeight(MaterialName, '', 28));
        AddTextCell('B', MaterialName, NameStyle);
        AddNumberCell('C', PlanKg, NumberStyle);
        AddNumberCell('D', ActualKg, NumberStyle);
        AddNumberCell('E', ActualKg - PlanKg, DeltaStyle);
        EndRow();
    end;

    procedure AddSignatures()
    begin
        BlankRow();
        AddSignature('Директор заводу', 'ГІДЗУЛА Євген Володимирович');
        BlankRow();
        AddSignature('Менеджер', 'РЕШЕТНЯК Олена Юріївна');
        BlankRow();
        AddSignature('Технолог', 'БІЛИЙ Олександр Якович');
    end;

    local procedure AddSignature(RoleName: Text; FullName: Text)
    begin
        NextRow('22');
        AddTextCell('B', RoleName, 24);
        AddEmptyCell('C', 24);
        AddTextCell('E', FullName, 25);
        AddEmptyCell('F', 25);
        AddMerge('B', 'C');
        AddMerge('E', 'F');
        EndRow();
    end;

    local procedure GetMaterialStyles(Highlight: Boolean; var NameStyle: Integer; var NumberStyle: Integer; var DeltaStyle: Integer)
    begin
        NameStyle := 8;
        NumberStyle := 10;
        DeltaStyle := 11;
        if Highlight then begin
            NameStyle := 9;
            NumberStyle := 12;
            DeltaStyle := 13;
        end;
    end;

    local procedure WrappedHeight(FirstText: Text; SecondText: Text; CharactersPerLine: Integer): Text
    var
        LineCount: Decimal;
        TextLength: Integer;
    begin
        TextLength := StrLen(FirstText);
        if StrLen(SecondText) > TextLength then
            TextLength := StrLen(SecondText);
        LineCount := Round(TextLength / CharactersPerLine, 1, '>');
        if LineCount < 2 then
            LineCount := 2;
        exit(Format(LineCount * 16, 0, 9));
    end;

    local procedure AddMergedTitle(Value: Text; StyleId: Integer; Height: Text)
    begin
        NextRow(Height);
        AddTextCell('B', Value, StyleId);
        AddEmptyCell('C', StyleId);
        AddEmptyCell('D', StyleId);
        AddEmptyCell('E', StyleId);
        AddEmptyCell('F', StyleId);
        AddMerge('B', 'F');
        EndRow();
    end;

    local procedure AddMerge(FirstColumn: Text; LastColumn: Text)
    begin
        Merges.Append(StrSubstNo('<mergeCell ref="%1%2:%3%2"/>', FirstColumn, RowNo, LastColumn));
        MergeCount += 1;
    end;

    local procedure AddDateTimeCell(ColumnName: Text; Value: DateTime; StyleId: Integer)
    begin
        // A report caption, formatted in the same session time zone as the request page.
        AddTextCell(ColumnName, Format(Value, 0, '<Day,2>.<Month,2>.<Year4> <Hours24,2>:<Minutes,2>:<Seconds,2>'), StyleId);
    end;

    procedure BlankRow()
    begin
        RowNo += 1;
    end;

    procedure Download(FileName: Text)
    var
        Archive: Codeunit "Data Compression";
        XmlBlob: Codeunit "Temp Blob";
        ResultBlob: Codeunit "Temp Blob";
        TemplateStream: InStream;
        XmlOut: OutStream;
        XmlIn: InStream;
        ResultIn: InStream;
        DownloadName: Text;
    begin
        NavApp.GetResource('ShiftReportTemplate.xlsx', TemplateStream);
        Archive.OpenZipArchive(TemplateStream, true);
        Archive.RemoveEntry('xl/worksheets/sheet1.xml');
        XmlBlob.CreateOutStream(XmlOut, TextEncoding::UTF8);
        XmlOut.WriteText(BuildSheetXml());
        XmlBlob.CreateInStream(XmlIn);
        Archive.AddEntry(XmlIn, 'xl/worksheets/sheet1.xml');
        Archive.SaveZipArchive(ResultBlob);
        Archive.CloseZipArchive();
        ResultBlob.CreateInStream(ResultIn);
        DownloadName := FileName + '.xlsx';
        DownloadFromStream(ResultIn, '', '', 'Excel (*.xlsx)|*.xlsx', DownloadName);
    end;

    local procedure BuildSheetXml(): Text
    var
        Xml: TextBuilder;
    begin
        Xml.Append('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>');
        Xml.Append('<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">');
        Xml.Append('<sheetPr><pageSetUpPr fitToPage="1"/></sheetPr>');
        Xml.Append(StrSubstNo('<dimension ref="B2:F%1"/>', RowNo));
        Xml.Append('<sheetViews><sheetView workbookViewId="0" showGridLines="0"><pane ySplit="3" topLeftCell="A4" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews>');
        Xml.Append('<sheetFormatPr defaultRowHeight="15"/>');
        Xml.Append('<cols>');
        Xml.Append('<col min="1" max="1" width="5" customWidth="1"/>');
        Xml.Append('<col min="2" max="2" width="34" customWidth="1"/>');
        Xml.Append('<col min="3" max="3" width="18" customWidth="1"/>');
        Xml.Append('<col min="4" max="4" width="25" customWidth="1"/>');
        Xml.Append('<col min="5" max="5" width="26" customWidth="1"/>');
        Xml.Append('<col min="6" max="6" width="31" customWidth="1"/>');
        Xml.Append('</cols>');
        Xml.Append('<sheetData>');
        Xml.Append(Rows.ToText());
        Xml.Append('</sheetData>');
        Xml.Append(StrSubstNo('<mergeCells count="%1">', MergeCount));
        Xml.Append(Merges.ToText());
        Xml.Append('</mergeCells>');
        Xml.Append('<pageMargins left="0.25" right="0.25" top="0.25" bottom="0.25" header="0.15" footer="0.15"/>');
        Xml.Append('<pageSetup paperSize="9" orientation="landscape" fitToWidth="1" fitToHeight="0"/>');
        Xml.Append('</worksheet>');
        exit(Xml.ToText());
    end;

    local procedure NextRow(Height: Text)
    begin
        RowNo += 1;
        if Height = '' then
            Rows.Append(StrSubstNo('<row r="%1">', RowNo))
        else
            Rows.Append(StrSubstNo('<row r="%1" ht="%2" customHeight="1">', RowNo, Height));
    end;

    local procedure EndRow()
    begin
        Rows.Append('</row>');
    end;

    local procedure AddTextCell(ColumnName: Text; Value: Text; StyleId: Integer)
    begin
        Rows.Append(StrSubstNo('<c r="%1%2" s="%3" t="inlineStr"><is><t xml:space="preserve">%4</t></is></c>',
            ColumnName, RowNo, StyleId, EscapeXml(Value)));
    end;

    local procedure AddNumberCell(ColumnName: Text; Value: Decimal; StyleId: Integer)
    begin
        Rows.Append(StrSubstNo('<c r="%1%2" s="%3"><v>%4</v></c>',
            ColumnName, RowNo, StyleId, Format(Value, 0, 9)));
    end;

    local procedure AddEmptyCell(ColumnName: Text; StyleId: Integer)
    begin
        Rows.Append(StrSubstNo('<c r="%1%2" s="%3"/>', ColumnName, RowNo, StyleId));
    end;

    local procedure EscapeXml(Value: Text): Text
    var
        Result: TextBuilder;
        Character: Text[1];
        I: Integer;
    begin
        for I := 1 to StrLen(Value) do begin
            Character := CopyStr(Value, I, 1);
            case Character of
                '&': Result.Append('&amp;');
                '<': Result.Append('&lt;');
                '>': Result.Append('&gt;');
                '"': Result.Append('&quot;');
                else Result.Append(Character);
            end;
        end;
        exit(Result.ToText());
    end;
}
