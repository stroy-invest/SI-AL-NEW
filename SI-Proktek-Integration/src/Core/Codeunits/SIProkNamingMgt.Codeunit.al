codeunit 57072 "SI Prok Naming Mgt."
{
    procedure BuildProjectCustomerName(Project: Record Job): Text
    begin
        exit(CopyStr(StrSubstNo('CUSTOMER: %1', Project.Description), 1, 250));
    end;

    procedure BuildProjectSiteName(Project: Record Job): Text
    begin
        exit(CopyStr(StrSubstNo('SI-PRJ: %1', Project.Description), 1, 250));
    end;

    procedure BuildDriverDisplayName(Employee: Record Employee): Text[100]
    var
        DriverName: Text;
        FirstName: Text;
        MiddleName: Text;
        InitialsText: Text;
    begin
        // Use the standard Employee name components, not a free-form initials field.
        DriverName := Employee."Last Name".Trim();
        if DriverName = '' then
            exit(CopyStr(Employee.FullName(), 1, 100));

        FirstName := Employee."First Name".Trim();
        MiddleName := Employee."Middle Name".Trim();
        if FirstName <> '' then
            InitialsText := UpperCase(CopyStr(FirstName, 1, 1)) + '.';
        if MiddleName <> '' then
            InitialsText += UpperCase(CopyStr(MiddleName, 1, 1)) + '.';
        if InitialsText <> '' then
            DriverName += ' ' + InitialsText;
        exit(CopyStr(DriverName, 1, 100));
    end;
}
