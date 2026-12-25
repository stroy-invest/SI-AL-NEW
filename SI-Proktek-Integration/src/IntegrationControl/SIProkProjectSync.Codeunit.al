codeunit 57201 "SI Prok Project Sync"
{
    procedure SelectConnection(var Connection: Record "SI Prok Connection"; WriteRemote: Boolean): Boolean
    var
        Profile: Record "SI Prok Connection";
        ProfilesPage: Page "SI Prok Connections";
    begin
        Clear(Connection);
        Profile.SetFilter("EDS Service Code", '<>%1', '');
        Profile.SetFilter("EDS Provider Code", '<>%1', '');
        Profile.SetFilter("EDS Login Operation", '<>%1', '');
        Profile.SetFilter("Company Code", '<>%1', '');
        Profile.SetFilter(Username, '<>%1', '');
        Profile.SetFilter("Password Credential Code", '<>%1', '');
        case Profile.Count() of
            0:
                Error('Не налаштовано жодного профілю підключення Proktek.');
            1:
                begin
                    Profile.FindFirst();
                    Connection := Profile;
                end;
            else begin
                ProfilesPage.SetTableView(Profile);
                ProfilesPage.LookupMode(true);
                ProfilesPage.Editable(false);
                if ProfilesPage.RunModal() <> Action::LookupOK then
                    exit(false);
                ProfilesPage.GetRecord(Connection);
            end;
        end;
        if WriteRemote and (Connection.Environment = Connection.Environment::Production) then
            if not Confirm('Синхронізувати Master Data з ПРОДУКТИВНИМ Proktek через профіль %1? Дані MES буде створено або оновлено.', false, Connection.Code) then
                exit(false);
        exit(true);
    end;

    procedure SyncProject(ProfileCode: Code[50]; ProjectNo: Code[20])
    var
        Project: Record Job;
        Connection: Record "SI Prok Connection";
        Mapping: Record "SI Prok Entity Mapping";
        MasterData: Codeunit "SI Prok Master Data Mgt.";
        ResultText: Text;
    begin
        Connection.Get(ProfileCode);
        Project.Get(ProjectNo);
        ResultText := MasterData.ProjectCustomer(Connection, Project, true, false, Mapping);
        Commit();
        Message('Профіль %1\Customer %2: %3\UUID: %4', Connection.Code, Mapping."BC No.", ResultText, Mapping."Proktek UUID");
    end;

    procedure SyncProjectWithSites(ProfileCode: Code[50]; ProjectNo: Code[20])
    var
        Project: Record Job;
        Site: Record "SI Construction Site";
        Connection: Record "SI Prok Connection";
        CustomerMapping: Record "SI Prok Entity Mapping";
        MasterData: Codeunit "SI Prok Master Data Mgt.";
        Worker: Codeunit "SI Prok Site Sync Worker";
        SiteCodes: List of [Code[20]];
        SiteCode: Code[20];
        Summary: Text;
        ResultText: Text;
        CreatedCount: Integer;
        UpdatedCount: Integer;
        LinkedCount: Integer;
        UnchangedCount: Integer;
        FailureCount: Integer;
        SkippedCount: Integer;
    begin
        Connection.Get(ProfileCode);
        Project.Get(ProjectNo);
        ResultText := MasterData.ProjectCustomer(Connection, Project, true, false, CustomerMapping);
        // Remote Customer confirmed: persist mapping before independent site operations.
        Commit();
        Summary := StrSubstNo('Профіль %1\Customer %2: %3', Connection.Code, CustomerMapping."BC No.", ResultText);
        Site.SetRange("Project No.", ProjectNo);
        if Site.FindSet() then
            repeat
                SiteCodes.Add(Site."Site Code");
            until Site.Next() = 0;
        foreach SiteCode in SiteCodes do begin
            Clear(Worker);
            if Site.Get(ProjectNo, SiteCode) then begin
                Worker.SetContext(ProfileCode);
                ClearLastError();
                Commit();
                if Worker.Run(Site) then begin
                    ResultText := Worker.GetResult();
                    case ResultText of
                        'Створено':
                            CreatedCount += 1;
                        'Оновлено':
                            UpdatedCount += 1;
                        'Прив’язано / актуалізовано Mapping':
                            LinkedCount += 1;
                        'Без змін':
                            UnchangedCount += 1;
                        else
                            SkippedCount += 1;
                    end;
                end else begin
                    ResultText := 'Помилка: ' + GetLastErrorText();
                    FailureCount += 1;
                end;
            end else begin
                ResultText := 'Помилка: майданчик не знайдено.';
                FailureCount += 1;
            end;
            Summary += StrSubstNo('\%1: %2', SiteCode, ResultText);
        end;
        Message('%1\\Майданчики: створено %2; оновлено %3; прив’язано %4; без змін %5; пропущено %6; помилки %7.', Summary, CreatedCount, UpdatedCount, LinkedCount, UnchangedCount, SkippedCount, FailureCount);
    end;

    procedure SyncProjectSite(ProfileCode: Code[50]; ProjectNo: Code[20]; SiteCode: Code[20])
    var
        Connection: Record "SI Prok Connection";
        Project: Record Job;
        Site: Record "SI Construction Site";
        CustomerMapping: Record "SI Prok Entity Mapping";
        SiteMapping: Record "SI Prok Entity Mapping";
        MasterData: Codeunit "SI Prok Master Data Mgt.";
        ResultText: Text;
    begin
        Connection.Get(ProfileCode);
        Project.Get(ProjectNo);
        Site.Get(ProjectNo, SiteCode);
        MasterData.ProjectCustomer(Connection, Project, false, false, CustomerMapping);
        Commit(); // Preserve the independent confirmed Customer mapping.
        ResultText := MasterData.ProjectSite(Connection, Project, Site, CustomerMapping, true, SiteMapping);
        Commit();
        Message('Профіль %1\Майданчик %2: %3', ProfileCode, SiteCode, ResultText);
    end;
}
