table 57280 "SI Prok Technical API Log"
{
    Caption = 'Технічний журнал Proktek';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Entry No."; Integer) { AutoIncrement = true; Caption = '№ запису'; }
        field(10; "Received At"; DateTime) { Caption = 'Отримано'; Editable = false; }
        field(20; "Connection Code"; Code[50]) { Caption = 'Профіль Proktek'; Editable = false; }
        field(30; "API Operation"; Code[50]) { Caption = 'Операція API'; Editable = false; }
        field(40; "Capture Mode"; Enum "SI Prok Capture Mode") { Caption = 'Режим запиту'; Editable = false; }
        field(60; "Processing Status"; Option) { OptionMembers = Received,Processed,Error; OptionCaption = 'Отримано,Оброблено,Помилка'; Caption = 'Обробка'; Editable = false; }
        field(70; "Error Message"; Text[2048]) { Caption = 'Помилка'; Editable = false; }
        field(80; "Raw JSON"; Blob) { Caption = 'Первинна відповідь'; SubType = Memo; }
        field(90; "Source Archive Entry No."; Integer) { Caption = '№ вихідного архіву'; Editable = false; }
    }

    keys
    {
        key(PK; "Entry No.") { Clustered = true; }
        key(Retention; "Connection Code", "Received At") { }
        key(LegacySource; "Source Archive Entry No.") { }
    }

    procedure SetRaw(Value: Text)
    var
        Output: OutStream;
    begin
        "Raw JSON".CreateOutStream(Output, TextEncoding::UTF8);
        Output.WriteText(Value);
    end;
}
