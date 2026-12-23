page 57264 "SI Prok Choose Driver"
{
    PageType = List;
    SourceTable = "SI Prok Driver Mapping";
    SourceTableTemporary = true;
    Caption = 'Вибрати водія';
    ApplicationArea = All;
    UsageCategory = None;
    Editable = false;
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Drivers)
            {
                field("Driver Name"; Rec."Driver Name")
                {
                    ApplicationArea = All;
                    Caption = 'Водій';
                    ToolTip = 'Прізвище та ініціали водія.';
                }
            }
        }
    }

    procedure Load(ConnectionCode: Code[50])
    var
        Mapping: Record "SI Prok Driver Mapping";
        Employee: Record Employee;
        NamingMgt: Codeunit "SI Prok Naming Mgt.";
        DriverName: Text[100];
    begin
        Rec.Reset();
        Rec.DeleteAll();
        Mapping.SetRange("Connection Code", ConnectionCode);
        Mapping.SetFilter("Employee No.", '<>%1', '');
        if Mapping.FindSet() then
            repeat
                if not IsNullGuid(Mapping."Driver UUID") then
                    if Employee.Get(Mapping."Employee No.") then
                        if Employee."SI Is Driver" then begin
                            DriverName := NamingMgt.BuildDriverDisplayName(Employee);
                            if DriverName <> '' then begin
                                Rec := Mapping;
                                Rec."Driver Name" := DriverName;
                                Rec.Insert();
                            end;
                        end;
            until Mapping.Next() = 0;
        if not Rec.FindFirst() then
            Error('Для профілю %1 немає зіставлених водіїв. Перевірте зіставлення водіїв Proktek.', ConnectionCode);
    end;
}
