page 57141 "SI Prok Driver Mappings"
{
    PageType = List;
    SourceTable = "SI Prok Driver Mapping";
    Caption = 'Зіставлення водіїв Proktek';
    ApplicationArea = All;
    UsageCategory = Lists;
    InsertAllowed = false;
    DeleteAllowed = false;
    layout
    {
        area(Content)
        {
            repeater(Drivers)
            {
                field("Connection Code"; Rec."Connection Code") { ApplicationArea = All; Editable = false; }
                field("Driver UUID"; Rec."Driver UUID") { ApplicationArea = All; Editable = false; }
                field("External Driver ID"; Rec."External Driver ID") { ApplicationArea = All; Editable = false; }
                field("Employee No."; Rec."Employee No.") { ApplicationArea = All; Editable = false; }
                field("Driver Name"; Rec."Driver Name") { ApplicationArea = All; Editable = false; }
            }
        }
    }
    actions
    {
        area(Processing)
        {
            action(SyncAllDrivers)
            {
                Caption = 'Синхронізувати всіх водіїв';
                ApplicationArea = All;
                Image = Refresh;
                trigger OnAction()
                var
                    Sync: Codeunit "SI Prok Driver Sync Manager";
                    Connection: Record "SI Prok Connection";
                    ConnectionMgt: Codeunit "SI Prok Connection Mgt.";
                    ConnectionCode: Code[50];
                begin
                    ConnectionCode := Rec."Connection Code";
                    // An empty mapping list has no current connection code.
                    // Use the existing resolver, not a hard-coded environment.
                    if ConnectionCode = '' then begin
                        ConnectionMgt.GetActive(Connection);
                        ConnectionCode := Connection.Code;
                    end;
                    Sync.SyncAll(ConnectionCode);
                    CurrPage.Update(false);
                end;
            }
            action(SyncOneDriver)
            {
                Caption = 'Синхронізувати водія';
                ApplicationArea = All;
                Image = RefreshLines;
                trigger OnAction()
                var
                    Sync: Codeunit "SI Prok Driver Sync Manager";
                    Mapping: Record "SI Prok Driver Mapping";
                begin
                    if Rec."Connection Code" = '' then
                        Error('Спочатку виберіть водія в реєстрі зіставлень.');
                    if not Mapping.Get(Rec."Connection Code", Rec."Driver UUID") then
                        Error('Спочатку виберіть водія в реєстрі зіставлень.');
                    if Mapping."Employee No." = '' then
                        Error('Для вибраного водія не визначено співробітника BC.');
                    Sync.SyncOne(Mapping."Connection Code", Mapping."Employee No.");
                    CurrPage.Update(false);
                end;
            }
        }
    }
}
