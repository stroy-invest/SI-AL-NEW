page 60010 "SI Construction Projects"
{
    PageType = List;
    SourceTable = Job;
    SourceTableView = where("SI Construction Project" = const(true));
    CardPageId = "SI Construction Project Card";
    ApplicationArea = All;
    UsageCategory = Lists;
    Caption = 'Будівельні проєкти';
    Editable = false;

    layout
    {
        area(Content)
        {
            repeater(Projects)
            {
                field("No."; Rec."No.")
                {
                    ApplicationArea = All;
                    Caption = '№ проєкту';
                }
                field(Description; Rec.Description)
                {
                    ApplicationArea = All;
                    Caption = 'Коротка назва';
                }
                field(InternalCustomerNo; Rec."SI Internal Customer No.")
                {
                    ApplicationArea = All;
                    Caption = 'Код внутр. клієнта';
                    DrillDown = true;
                    Editable = false;

                    trigger OnDrillDown()
                    var
                        InternalCustomer: Record Customer;
                    begin
                        if (Rec."SI Internal Customer No." <> '') and InternalCustomer.Get(Rec."SI Internal Customer No.") then
                            Page.Run(Page::"Customer Card", InternalCustomer);
                    end;
                }
                field(InternalCustomerDisplayName; InternalCustomerDisplayName)
                {
                    ApplicationArea = All;
                    Caption = 'Внутрішній клієнт';
                    Editable = false;
                }
                field("SI Project Status"; Rec."SI Project Status")
                {
                    ApplicationArea = All;
                    Caption = 'Статус';
                }
                field(CustomerDisplayName; CustomerDisplayName)
                {
                    ApplicationArea = All;
                    Caption = 'Замовник';
                    Editable = false;
                    ToolTip = 'Визначає зовнішнього замовника будівельного проєкту.';
                }
                field(LocationDisplayName; LocationDisplayName)
                {
                    ApplicationArea = All;
                    Caption = 'Склад проєкту';
                    Editable = false;
                    ToolTip = 'Визначає склад/майданчик будівельного проєкту.';
                }
                field(ProjectManagerDisplayName; ProjectManagerDisplayName)
                {
                    ApplicationArea = All;
                    Caption = 'Керівник проєкту';
                    Editable = false;
                    ToolTip = 'Визначає чинного основного працівника в ролі керівника проєкту.';
                }
                field("Starting Date"; Rec."Starting Date")
                {
                    ApplicationArea = All;
                    Caption = 'Дата початку';
                }
                field("Ending Date"; Rec."Ending Date")
                {
                    ApplicationArea = All;
                    Caption = 'Планове завершення';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(CreateProjectWizard)
            {
                ApplicationArea = All;
                Caption = 'Створити проєкт';
                Image = New;
                trigger OnAction()
                begin
                    Page.RunModal(Page::"SI Project Creation Wizard");
                    CurrPage.Update(false);
                end;
            }
        }
    }

    trigger OnAfterGetRecord()
    begin
        RefreshDisplayValues();
    end;

    local procedure RefreshDisplayValues()
    var
        Customer: Record Customer;
        Location: Record Location;
        ProjectManager: Record Employee;
        AssignmentMgt: Codeunit "SI Project Assignment Mgt.";
    begin
        Clear(CustomerDisplayName);
        Clear(InternalCustomerDisplayName);
        Clear(LocationDisplayName);
        Clear(ProjectManagerDisplayName);

        if (Rec."Sell-to Customer No." <> '') and Customer.Get(Rec."Sell-to Customer No.") then
            CustomerDisplayName := Customer.Name;

        if (Rec."SI Internal Customer No." <> '') and Customer.Get(Rec."SI Internal Customer No.") then
            InternalCustomerDisplayName := Customer.Name;

        if (Rec."Location Code" <> '') and Location.Get(Rec."Location Code") then
            LocationDisplayName := Location.Name;

        if AssignmentMgt.TryGetPrimaryByPurpose(Rec."No.", "SI Project Role Purpose"::ProjectManager, WorkDate(), ProjectManager) then
            ProjectManagerDisplayName := ProjectManager.FullName();
    end;

    var
        CustomerDisplayName: Text[100];
        InternalCustomerDisplayName: Text[100];
        LocationDisplayName: Text[100];
        ProjectManagerDisplayName: Text[100];
}
