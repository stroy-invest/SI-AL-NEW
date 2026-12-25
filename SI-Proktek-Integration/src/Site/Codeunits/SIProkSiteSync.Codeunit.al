codeunit 57073 "SI Prok Site Sync"
{
    // Legacy public entry point: explicitly synchronize the default site.
    // New UI actions call the project orchestration or the selected site.
    procedure SyncProjectSite(var Project: Record Job; var Mapping: Record "SI Prok Entity Mapping")
    var
        Connection: Record "SI Prok Connection";
        CustomerMapping: Record "SI Prok Entity Mapping";
        Site: Record "SI Construction Site";
        SiteIdentity: Codeunit "SI Prok Site Identity";
        Orchestration: Codeunit "SI Prok Project Sync";
        CustomerSync: Codeunit "SI Prok Customer Sync";
    begin
        Clear(Mapping);
        if not Orchestration.SelectConnection(Connection, true) then
            exit;
        SiteIdentity.ResolveDefault(Project."No.", Site);
        CustomerSync.EnsureProjectCustomer(Connection, Project, false, CustomerMapping);
        SyncSite(Connection, Project, Site, CustomerMapping, Mapping);
    end;

    procedure SyncSite(var Connection: Record "SI Prok Connection"; var Project: Record Job; Site: Record "SI Construction Site"; CustomerMapping: Record "SI Prok Entity Mapping"; var Mapping: Record "SI Prok Entity Mapping")
    var
        MasterData: Codeunit "SI Prok Master Data Mgt.";
    begin
        MasterData.ProjectSite(Connection, Project, Site, CustomerMapping, true, Mapping);
    end;

    procedure EnsureSite(var Connection: Record "SI Prok Connection"; Project: Record Job; Site: Record "SI Construction Site"; CustomerMapping: Record "SI Prok Entity Mapping"; var Mapping: Record "SI Prok Entity Mapping")
    var
        MasterData: Codeunit "SI Prok Master Data Mgt.";
    begin
        MasterData.ProjectSite(Connection, Project, Site, CustomerMapping, false, Mapping);
    end;
}
