codeunit 57202 "SI Prok Site Sync Worker"
{
    TableNo = "SI Construction Site";

    trigger OnRun()
    var
        Connection: Record "SI Prok Connection";
        Project: Record Job;
        Customer: Record Customer;
        CustomerMapping: Record "SI Prok Entity Mapping";
        SiteMapping: Record "SI Prok Entity Mapping";
        MasterData: Codeunit "SI Prok Master Data Mgt.";
    begin
        Connection.Get(ProfileCode);
        Project.Get(Rec."Project No.");
        Customer.Get(Project."SI Internal Customer No.");
        CustomerMapping.Get(ProfileCode, CustomerMapping."Entity Type"::Customer, Customer.SystemId);
        ResultText := MasterData.ProjectSite(Connection, Project, Rec, CustomerMapping, true, SiteMapping);
    end;

    procedure SetContext(ConnectionCode: Code[50])
    begin
        ProfileCode := ConnectionCode;
    end;

    procedure GetResult(): Text
    begin
        exit(ResultText);
    end;

    var
        ProfileCode: Code[50];
        ResultText: Text;
}
