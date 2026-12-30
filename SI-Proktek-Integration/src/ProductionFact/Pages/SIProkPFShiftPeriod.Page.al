page 57271 "SI Prok PF Shift Period"
{
    PageType = NavigatePage;
    Caption = 'Звіт виробництва за зміну';
    ApplicationArea = All;
    UsageCategory = None;

    layout
    {
        area(Content)
        {
            group(Period)
            {
                Caption = 'Період виробництва';
                field(FromDateTime; FromDateTime)
                {
                    ApplicationArea = All;
                    Caption = 'Початок зміни';
                    ShowMandatory = true;
                    ToolTip = 'Дата й час початку (включно).';
                }
                field(ToDateTime; ToDateTime)
                {
                    ApplicationArea = All;
                    Caption = 'Кінець зміни';
                    ShowMandatory = true;
                    ToolTip = 'Дата й час кінця (не включається). Факт на межі потрапить до наступної зміни.';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(Generate)
            {
                ApplicationArea = All;
                Caption = 'ОК';
                InFooterBar = true;
                Image = Approve;
                trigger OnAction()
                begin
                    if (FromDateTime = 0DT) or (ToDateTime = 0DT) then
                        Error('Укажіть дату й час початку та кінця зміни.');
                    if ToDateTime <= FromDateTime then
                        Error('Кінець зміни має бути пізнішим за початок.');
                    Accepted := true;
                    CurrPage.Close();
                end;
            }
            action(CloseDialog)
            {
                ApplicationArea = All;
                Caption = 'Закрити';
                InFooterBar = true;
                Image = Cancel;
                trigger OnAction()
                begin
                    Accepted := false;
                    CurrPage.Close();
                end;
            }
        }
    }

    procedure SetDefaults(NewFromDateTime: DateTime; NewToDateTime: DateTime)
    begin
        FromDateTime := NewFromDateTime;
        ToDateTime := NewToDateTime;
        Accepted := false;
    end;

    procedure WasAccepted(): Boolean
    begin
        exit(Accepted);
    end;

    procedure GetFromDateTime(): DateTime
    begin
        exit(FromDateTime);
    end;

    procedure GetToDateTime(): DateTime
    begin
        exit(ToDateTime);
    end;

    var
        FromDateTime: DateTime;
        ToDateTime: DateTime;
        Accepted: Boolean;
}
