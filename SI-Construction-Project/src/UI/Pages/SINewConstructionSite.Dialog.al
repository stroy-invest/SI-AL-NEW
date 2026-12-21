page 60022 "SI New Construction Site"
{
    PageType = StandardDialog;
    ApplicationArea = All;
    Caption = 'Новий будівельний майданчик';

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'Загальне';

                field(SiteName; SiteName)
                {
                    ApplicationArea = All;
                    Caption = 'Назва';
                    ToolTip = 'Вкажіть бізнес-назву нового будівельного майданчика.';
                }
                field(ForemanNo; ForemanNo)
                {
                    ApplicationArea = All;
                    Caption = 'Виконроб';
                    ShowMandatory = true;
                    trigger OnLookup(var Text: Text): Boolean
                    var
                        Role: Record "SI Project Role";
                        Eligible: Record Employee;
                        EmployeeList: Page "Employee List";
                        AssignmentMgt: Codeunit "SI Project Assignment Mgt.";
                    begin
                        AssignmentMgt.RequireRoleByPurpose("SI Project Role Purpose"::SiteSupervisor, Role);
                        if not AssignmentMgt.CollectEligibleEmployees(Role.Code, WorkDate(), Eligible) then
                            Error('Немає співробітників із компетенцією для ролі "%1".', Role.Description);
                        EmployeeList.LookupMode(true);
                        EmployeeList.SetTableView(Eligible);
                        if EmployeeList.RunModal() <> Action::LookupOK then
                            exit(false);
                        EmployeeList.GetRecord(Eligible);
                        ForemanNo := Eligible."No.";
                        Text := ForemanNo;
                        exit(true);
                    end;
                }
                field(SiteDescription; SiteDescription)
                {
                    ApplicationArea = All;
                    Caption = 'Опис';
                    ToolTip = 'Необов''язковий розширений опис будівельного майданчика.';
                }
            }
        }
    }

    trigger OnQueryClosePage(CloseAction: Action): Boolean
    var
        Role: Record "SI Project Role";
        AssignmentMgt: Codeunit "SI Project Assignment Mgt.";
    begin
        if CloseAction in [Action::OK, Action::LookupOK] then begin
            if SiteName = '' then
                Error('Вкажіть назву будівельного майданчика.');
            if ForemanNo = '' then
                Error('Вкажіть виконроба будівельного майданчика.');
            AssignmentMgt.RequireRoleByPurpose("SI Project Role Purpose"::SiteSupervisor, Role);
            AssignmentMgt.ValidateEmployeeRoleOnDate(ForemanNo, Role.Code, WorkDate());
        end;

        exit(true);
    end;

    procedure GetSiteName(): Text[100]
    begin
        exit(SiteName);
    end;

    procedure GetSiteDescription(): Text[250]
    begin
        exit(SiteDescription);
    end;

    procedure GetForemanNo(): Code[20]
    begin
        exit(ForemanNo);
    end;

    var
        ForemanNo: Code[20];
        SiteName: Text[100];
        SiteDescription: Text[250];
}
