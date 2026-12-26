page 57280 "SI Prok Technical API Logs"
{
    PageType = List;
    SourceTable = "SI Prok Technical API Log";
    Caption = 'Технічний журнал Proktek';
    ApplicationArea = All;
    UsageCategory = Lists;
    Editable = false;
    SourceTableView = sorting("Entry No.") order(descending);

    layout
    {
        area(Content)
        {
            repeater(Logs)
            {
                field("Entry No."; Rec."Entry No.") { ApplicationArea = All; }
                field("Received At"; Rec."Received At") { ApplicationArea = All; }
                field("Connection Code"; Rec."Connection Code") { ApplicationArea = All; }
                field("API Operation"; Rec."API Operation") { ApplicationArea = All; }
                field("Capture Mode"; Rec."Capture Mode") { ApplicationArea = All; }
                field("Processing Status"; Rec."Processing Status") { ApplicationArea = All; }
                field("Error Message"; Rec."Error Message") { ApplicationArea = All; }
                field("Source Archive Entry No."; Rec."Source Archive Entry No.") { ApplicationArea = All; }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(DownloadRaw)
            {
                Caption = 'Завантажити первинний JSON';
                ApplicationArea = All;
                Image = Download;
                trigger OnAction()
                var
                    RawStream: InStream;
                    FileName: Text;
                begin
                    Rec.CalcFields("Raw JSON");
                    if not Rec."Raw JSON".HasValue() then
                        exit;
                    Rec."Raw JSON".CreateInStream(RawStream, TextEncoding::UTF8);
                    FileName := StrSubstNo('Proktek_Technical_%1.json', Rec."Entry No.");
                    DownloadFromStream(RawStream, '', '', '', FileName);
                end;
            }
            action(CleanupLog)
            {
                Caption = 'Очистити технічний журнал';
                ApplicationArea = All;
                Image = Delete;
                AccessByPermission = tabledata "SI Prok Technical API Log" = D;
                trigger OnAction()
                var
                    Params: Page "SI Prok Log Cleanup Params";
                    LogMgt: Codeunit "SI Prok Technical Log Mgt.";
                    ConnectionCode: Code[50];
                    Deleted: Integer;
                    Cutoff: DateTime;
                begin
                    Params.SetDefaults(Rec."Connection Code");
                    if Params.RunModal() <> Action::OK then
                        exit;
                    ConnectionCode := Params.GetConnectionCode();
                    if ConnectionCode = '' then
                        Error('Виберіть профіль Proktek для очищення.');
                    if Params.GetUseRetention() then begin
                        Cutoff := LogMgt.GetRetentionCutoff(ConnectionCode);
                        if not Confirm('Видалити технічні записи профілю %1, отримані раніше %2? Архів фактів і конфігурацій не змінюється.', false,
                            ConnectionCode, Cutoff) then
                            exit;
                        Deleted := LogMgt.CleanupBefore(ConnectionCode, Cutoff);
                    end else begin
                        if (Params.GetDateFrom() = 0D) or (Params.GetDateTo() = 0D) or (Params.GetDateTo() < Params.GetDateFrom()) then
                            Error('Вкажіть коректний період очищення (дата з / дата по).');
                        if not Confirm('Видалити технічні записи профілю %1 за період %2–%3 включно? Архів фактів і конфігурацій не змінюється.', false,
                            ConnectionCode, Params.GetDateFrom(), Params.GetDateTo()) then
                            exit;
                        Deleted := LogMgt.CleanupPeriod(ConnectionCode, Params.GetDateFrom(), Params.GetDateTo());
                    end;
                    CurrPage.Update(false);
                    Message('Видалено технічних записів: %1.', Deleted);
                end;
            }
        }
    }
}
