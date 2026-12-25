codeunit 57066 "SI Concrete Sales Handler"
{
    procedure CreateOrOpenFromLine(SalesLine: Record "Sales Line")
    var
        ProdRequest: Record "SI Concrete Prod Request";
        RequestMgt: Codeunit "SI Concrete Prod Req Mgt.";
    begin
        RequestMgt.EnsureFromSalesLine(SalesLine, ProdRequest);
        Page.Run(Page::"SI Concrete Prod Req Card", ProdRequest);
    end;
}
