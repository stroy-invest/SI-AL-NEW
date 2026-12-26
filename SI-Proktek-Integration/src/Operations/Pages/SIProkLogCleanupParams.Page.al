page 57281 "SI Prok Log Cleanup Params"
{
    PageType = StandardDialog;
    Caption = 'Очистити технічний журнал';
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            group(Profile)
            {
                Caption = 'Профіль';
                field(ConnectionCode; ConnectionCode)
                {
                    ApplicationArea = All;
                    Caption = 'Профіль Proktek';
                    TableRelation = "SI Prok Connection".Code;
                    trigger OnValidate()
                    begin
                        UpdateRetention();
                    end;
                }
                field(RetentionDays; RetentionDays)
                {
                    ApplicationArea = All;
                    Editable = false;
                    Caption = 'Налаштований термін зберігання, днів';
                }
            }
            group(Period)
            {
                Caption = 'Період очищення (за датою отримання)';
                field(UseRetention; UseRetention)
                {
                    ApplicationArea = All;
                    Caption = 'Використати налаштований термін';
                    ToolTip = 'Вимкніть, щоб задати довільний період включно з обома датами.';
                }
                field(DefaultDeleteThrough; DefaultDeleteThrough)
                {
                    ApplicationArea = All;
                    Caption = 'Видалити записи по дату включно';
                    Editable = false;
                    Visible = UseRetention;
                }
                field(DateFrom; DateFrom)
                {
                    ApplicationArea = All;
                    Caption = 'Дата з';
                    Enabled = not UseRetention;
                }
                field(DateTo; DateTo)
                {
                    ApplicationArea = All;
                    Caption = 'Дата по';
                    Enabled = not UseRetention;
                }
            }
        }
    }

    procedure SetDefaults(NewConnectionCode: Code[50])
    begin
        ConnectionCode := NewConnectionCode;
        UseRetention := true;
        DateFrom := 0D;
        UpdateRetention();
    end;

    local procedure UpdateRetention()
    var
        LogMgt: Codeunit "SI Prok Technical Log Mgt.";
    begin
        RetentionDays := LogMgt.GetRetentionDays(ConnectionCode);
        DefaultDeleteThrough := Today - RetentionDays - 1;
        if UseRetention then
            DateTo := DefaultDeleteThrough;
    end;

    procedure GetConnectionCode(): Code[50]
    begin
        exit(ConnectionCode);
    end;

    procedure GetUseRetention(): Boolean
    begin
        exit(UseRetention);
    end;

    procedure GetDateFrom(): Date
    begin
        exit(DateFrom);
    end;

    procedure GetDateTo(): Date
    begin
        exit(DateTo);
    end;

    var
        ConnectionCode: Code[50];
        UseRetention: Boolean;
        RetentionDays: Integer;
        DefaultDeleteThrough: Date;
        DateFrom: Date;
        DateTo: Date;
}
