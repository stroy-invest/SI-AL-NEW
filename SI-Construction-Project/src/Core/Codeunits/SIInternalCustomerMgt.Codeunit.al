codeunit 60000 "SI Internal Customer Mgt."
{
    Permissions =
        tabledata Customer = rim,
        tabledata Job = rm,
        tabledata "Ship-to Address" = rim;

    procedure EnsureInternalSICustomer(var Project: Record Job; var InternalCustomer: Record Customer)
    begin
        Project.TestField("No.");
        Clear(InternalCustomer);

        if FindInternalSICustomer(Project, InternalCustomer) then begin
            EnsureLinks(Project, InternalCustomer);
            SyncInternalSICustomer(Project, InternalCustomer);
        end else begin
            CreateInternalSICustomer(Project, InternalCustomer);
            EnsureLinks(Project, InternalCustomer);
        end;

        EnsureProjectShipTo(Project, InternalCustomer);
    end;

    procedure FindInternalSICustomer(Project: Record Job; var InternalCustomer: Record Customer): Boolean
    begin
        Clear(InternalCustomer);

        // 1. Prefer the direct Project -> Customer link when it is valid.
        if Project."SI Internal Customer No." <> '' then
            if InternalCustomer.Get(Project."SI Internal Customer No.") then begin
                ValidateInternalCustomerType(InternalCustomer);

                if (InternalCustomer."SI Project No." <> '') and
                   (InternalCustomer."SI Project No." <> Project."No.")
                then
                    Error(
                        'Внутрішній SI-клієнт %1 уже пов''язаний з іншим проєктом %2.',
                        InternalCustomer."No.", InternalCustomer."SI Project No.");

                exit(true);
            end;

        // 2. Compatibility fallback for dependent apps compiled against the legacy field.
        if Project."SI Project Customer No." <> '' then
            if InternalCustomer.Get(Project."SI Project Customer No.") then begin
                ValidateInternalCustomerType(InternalCustomer);

                if (InternalCustomer."SI Project No." <> '') and
                   (InternalCustomer."SI Project No." <> Project."No.")
                then
                    Error(
                        'Внутрішній SI-клієнт %1 уже пов''язаний з іншим проєктом %2.',
                        InternalCustomer."No.", InternalCustomer."SI Project No.");

                exit(true);
            end;

        // 3. Recover by reverse identity if both direct links are missing/broken.
        InternalCustomer.Reset();
        InternalCustomer.SetRange("SI Customer Type", InternalCustomer."SI Customer Type"::"Internal Project");
        InternalCustomer.SetRange("SI Project No.", Project."No.");
        exit(InternalCustomer.FindFirst());
    end;

    procedure SyncInternalSICustomer(Project: Record Job; var InternalCustomer: Record Customer)
    var
        ExpectedName: Text[100];
        Changed: Boolean;
    begin
        Project.TestField("No.");
        InternalCustomer.TestField("No.");
        ValidateInternalCustomerType(InternalCustomer);

        ExpectedName := BuildInternalCustomerName(Project);
        if InternalCustomer.Name <> ExpectedName then begin
            InternalCustomer.Validate(Name, ExpectedName);
            Changed := true;
        end;

        if InternalCustomer."SI Project No." <> Project."No." then begin
            InternalCustomer.Validate("SI Project No.", Project."No.");
            Changed := true;
        end;

        // Existing internal customers may predate the address projection.
        // Fill missing values, without overwriting an address entered manually.
        if FillMissingAddress(Project, InternalCustomer) then
            Changed := true;

        if Changed then
            InternalCustomer.Modify(true);
    end;

    procedure RepairInternalSICustomer(var Project: Record Job; var InternalCustomer: Record Customer)
    begin
        EnsureInternalSICustomer(Project, InternalCustomer);
    end;

    // PROJECT is a dedicated project-level address, independent of the
    // SITE-xxxx addresses owned by individual construction sites.
    procedure EnsureProjectShipTo(Project: Record Job; InternalCustomer: Record Customer)
    var
        ShipTo: Record "Ship-to Address";
        PreviousShipTo: Record "Ship-to Address";
        Exists: Boolean;
    begin
        ShipTo.LockTable();
        Exists := ShipTo.Get(InternalCustomer."No.", 'PROJECT');
        if Exists then
            PreviousShipTo := ShipTo
        else begin
            ShipTo.Init();
            ShipTo.Validate("Customer No.", InternalCustomer."No.");
            ShipTo.Validate(Code, 'PROJECT');
        end;

        ShipTo.Name := CopyStr(Project.Description, 1, MaxStrLen(ShipTo.Name));
        // Copy the complete project address at creation, and refresh it during
        // an explicit projection sync when Job has a street address. If Job is
        // unfilled, do not erase a previously populated project Ship-to.
        if not Exists or (Project."SI Address" <> '') or (Project."SI Address 2" <> '') or
           ((ShipTo.Address = '') and (ShipTo."Address 2" = ''))
        then begin
            ShipTo."Country/Region Code" := Project."SI Country/Region Code";
            ShipTo."Post Code" := Project."SI Post Code";
            ShipTo.County := Project."SI County";
            ShipTo.City := Project."SI City";
            ShipTo.Address := Project."SI Address";
            ShipTo."Address 2" := Project."SI Address 2";
            ShipTo."SI District" := Project."SI District";
        end;

        // Internal Customer can be created before the system Location.
        // Infrastructure initialization calls this again after provisioning it.
        if Project."Location Code" <> '' then
            ShipTo."Location Code" := Project."Location Code";

        if not Exists then begin
            ShipTo.Insert(true);
            exit;
        end;

        if (ShipTo.Name <> PreviousShipTo.Name) or
           (ShipTo."Country/Region Code" <> PreviousShipTo."Country/Region Code") or
           (ShipTo."Post Code" <> PreviousShipTo."Post Code") or
           (ShipTo.County <> PreviousShipTo.County) or
           (ShipTo.City <> PreviousShipTo.City) or
           (ShipTo.Address <> PreviousShipTo.Address) or
           (ShipTo."Address 2" <> PreviousShipTo."Address 2") or
           (ShipTo."SI District" <> PreviousShipTo."SI District") or
           (ShipTo."Location Code" <> PreviousShipTo."Location Code")
        then
            ShipTo.Modify(true);
    end;

    procedure ValidateInternalSICustomer(Project: Record Job; var InternalCustomer: Record Customer)
    begin
        Project.TestField("No.");

        if Project."SI Internal Customer No." = '' then
            Error('Для будівельного проєкту %1 не створено внутрішнього SI-клієнта.', Project."No.");

        if not InternalCustomer.Get(Project."SI Internal Customer No.") then
            Error(
                'Для будівельного проєкту %1 вказано внутрішнього SI-клієнта %2, але такого Customer не існує.',
                Project."No.", Project."SI Internal Customer No.");

        ValidateInternalCustomerType(InternalCustomer);

        if InternalCustomer."SI Project No." <> Project."No." then
            Error(
                'Порушено зв''язок 1:1: внутрішній SI-клієнт %1 посилається на проєкт %2 замість %3.',
                InternalCustomer."No.", InternalCustomer."SI Project No.", Project."No.");

        CheckNoOtherInternalCustomer(Project, InternalCustomer);
    end;

    procedure GetProjectionState(Project: Record Job): Text[50]
    var
        InternalCustomer: Record Customer;
    begin
        if Project."SI Internal Customer No." = '' then begin
            if FindByReverseProjectNo(Project."No.", InternalCustomer) then
                exit('Потрібне відновлення зв''язку');
            exit('Не створено');
        end;

        if not InternalCustomer.Get(Project."SI Internal Customer No.") then
            exit('Пошкоджено зв''язок');

        if InternalCustomer."SI Customer Type" <> InternalCustomer."SI Customer Type"::"Internal Project" then
            exit('Некоректний тип Customer');

        if InternalCustomer."SI Project No." <> Project."No." then
            exit('Порушено зв''язок 1:1');

        if InternalCustomer.Name <> BuildInternalCustomerName(Project) then
            exit('Потрібна синхронізація');

        exit('Синхронізовано');
    end;

    local procedure CreateInternalSICustomer(Project: Record Job; var InternalCustomer: Record Customer)
    begin
        InternalCustomer.Init();
        InternalCustomer.Insert(true);
        InternalCustomer.Validate(Name, BuildInternalCustomerName(Project));
        InternalCustomer."SI Customer Type" := InternalCustomer."SI Customer Type"::"Internal Project";
        InternalCustomer.Validate("SI Project No.", Project."No.");
        // The new internal customer is the projection of this project.
        // Assign the complete address explicitly; no new mandatory fields.
        InternalCustomer."Country/Region Code" := Project."SI Country/Region Code";
        InternalCustomer."Post Code" := Project."SI Post Code";
        InternalCustomer.County := Project."SI County";
        InternalCustomer.City := Project."SI City";
        InternalCustomer.Address := Project."SI Address";
        InternalCustomer."Address 2" := Project."SI Address 2";
        InternalCustomer.Modify(true);
    end;

    local procedure FillMissingAddress(Project: Record Job; var InternalCustomer: Record Customer): Boolean
    var
        Changed: Boolean;
    begin
        if (InternalCustomer."Country/Region Code" = '') and (Project."SI Country/Region Code" <> '') then begin
            InternalCustomer."Country/Region Code" := Project."SI Country/Region Code";
            Changed := true;
        end;
        if (InternalCustomer."Post Code" = '') and (Project."SI Post Code" <> '') then begin
            InternalCustomer."Post Code" := Project."SI Post Code";
            Changed := true;
        end;
        if (InternalCustomer.County = '') and (Project."SI County" <> '') then begin
            InternalCustomer.County := Project."SI County";
            Changed := true;
        end;
        if (InternalCustomer.City = '') and (Project."SI City" <> '') then begin
            InternalCustomer.City := Project."SI City";
            Changed := true;
        end;
        if (InternalCustomer.Address = '') and (Project."SI Address" <> '') then begin
            InternalCustomer.Address := Project."SI Address";
            Changed := true;
        end;
        if (InternalCustomer."Address 2" = '') and (Project."SI Address 2" <> '') then begin
            InternalCustomer."Address 2" := Project."SI Address 2";
            Changed := true;
        end;
        exit(Changed);
    end;

    local procedure EnsureLinks(var Project: Record Job; var InternalCustomer: Record Customer)
    var
        Changed: Boolean;
    begin
        ValidateInternalCustomerType(InternalCustomer);

        if InternalCustomer."SI Project No." <> Project."No." then begin
            InternalCustomer.Validate("SI Project No.", Project."No.");
            InternalCustomer.Modify(true);
        end;

        if Project."SI Internal Customer No." <> InternalCustomer."No." then begin
            Project."SI Internal Customer No." := InternalCustomer."No.";
            Changed := true;
        end;

        // Temporary compatibility bridge for already published dependent extensions.
        if Project."SI Project Customer No." <> InternalCustomer."No." then begin
            Project."SI Project Customer No." := InternalCustomer."No.";
            Changed := true;
        end;

        if Changed then
            Project.Modify(true);
    end;

    local procedure ValidateInternalCustomerType(InternalCustomer: Record Customer)
    begin
        if InternalCustomer."SI Customer Type" <> InternalCustomer."SI Customer Type"::"Internal Project" then
            Error(
                'Customer %1 не є внутрішнім SI-клієнтом будівельного проєкту.',
                InternalCustomer."No.");
    end;

    local procedure CheckNoOtherInternalCustomer(Project: Record Job; InternalCustomer: Record Customer)
    var
        OtherCustomer: Record Customer;
    begin
        OtherCustomer.SetRange("SI Customer Type", OtherCustomer."SI Customer Type"::"Internal Project");
        OtherCustomer.SetRange("SI Project No.", Project."No.");
        OtherCustomer.SetFilter("No.", '<>%1', InternalCustomer."No.");
        if OtherCustomer.FindFirst() then
            Error(
                'Порушено зв''язок 1:1: проєкт %1 також пов''язаний з внутрішнім SI-клієнтом %2.',
                Project."No.", OtherCustomer."No.");
    end;

    local procedure FindByReverseProjectNo(ProjectNo: Code[20]; var InternalCustomer: Record Customer): Boolean
    begin
        InternalCustomer.Reset();
        InternalCustomer.SetRange("SI Customer Type", InternalCustomer."SI Customer Type"::"Internal Project");
        InternalCustomer.SetRange("SI Project No.", ProjectNo);
        exit(InternalCustomer.FindFirst());
    end;

    local procedure BuildInternalCustomerName(Project: Record Job): Text[100]
    begin
        exit(Project.Description);
    end;
}
