page 66000 "SI TD Import"
{
    PageType = Card;
    ApplicationArea = All;
    UsageCategory = Administration;
    Caption = 'Імпорт тестових відвантажень';
    layout
    {
        area(Content)
        {
            group(Information)
            {
                Caption = 'Лише для ізольованої тестової компанії';
                field(Notice; NoticeText)
                {
                    ApplicationArea = All;
                    Caption = 'Призначення';
                    Editable = false;
                    MultiLine = true;
                }
            }
        }
    }
    actions
    {
        area(Processing)
        {
            action(ImportData)
            {
                ApplicationArea = All;
                Caption = 'Імпортувати JSON';
                Image = Import;
                trigger OnAction()
                var
                    Transfer: Codeunit "SI TD Shipment Transfer";
                begin
                    Transfer.ImportPackage();
                end;
            }
        }
    }
    trigger OnOpenPage()
    begin
        NoticeText := NoticeLbl;
    end;

    var
        NoticeText: Text;
        NoticeLbl: Label 'Тестові записи для друку. Не проводити та не запускати інтеграційні процеси.';
}
