using STROYINVEST.ConcreteRecipeEngine;

codeunit 57075 "SI Prok Pilot Ensure"
{
    procedure EnsureForOrder(ProdRequest: Record "SI Concrete Prod Request")
    var
        Connection: Record "SI Prok Connection";
        Project: Record Job;
        Site: Record "SI Construction Site";
        CustomerMapping: Record "SI Prok Entity Mapping";
        SiteMapping: Record "SI Prok Entity Mapping";
        ConnectionMgt: Codeunit "SI Prok Connection Mgt.";
        CustomerSync: Codeunit "SI Prok Customer Sync";
        SiteSync: Codeunit "SI Prok Site Sync";
        SiteIdentity: Codeunit "SI Prok Site Identity";
        Readiness: Codeunit "SI Prok Prod Readiness";
    begin
        ProdRequest.TestField("Project No.");
        Project.Get(ProdRequest."Project No.");
        Project.TestField("SI Internal Customer No.", ProdRequest."Customer No.");
        SiteIdentity.ResolveForOrder(ProdRequest, Site);
        ConnectionMgt.GetActive(Connection);
        // Validate local formula readiness before any remote master-data creation.
        ProdRequest.TestField("Recipe No.");
        ProdRequest.TestField("Recipe Revision No.");
        Readiness.ValidateRecipeForConnection(Connection, ProdRequest."Recipe No.", ProdRequest."Recipe Revision No.");
        CustomerSync.EnsureProjectCustomer(Connection, Project, true, CustomerMapping);
        SiteSync.EnsureSite(Connection, Project, Site, CustomerMapping, SiteMapping);
    end;
}
