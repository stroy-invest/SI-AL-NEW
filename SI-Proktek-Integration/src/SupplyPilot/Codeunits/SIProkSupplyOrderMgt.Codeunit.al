codeunit 57076 "SI Prok Supply Order Mgt."
{
    procedure SendAllocation(var Allocation: Record "SI Supply Allocation")
    var
        ProdRequest: Record "SI Concrete Prod Request";
        Connection: Record "SI Prok Connection";
        ExecutionMgt: Codeunit "SI Supply Execution Mgt.";
        ConnectionMgt: Codeunit "SI Prok Connection Mgt.";
        EnsureMgt: Codeunit "SI Prok Pilot Ensure";
        OrderSync: Codeunit "SI Prok Order Sync";
        RequestMgt: Codeunit "SI Concrete Prod Req Mgt.";
    begin
        Allocation.TestField("Supply Method", Allocation."Supply Method"::Production);
        Allocation.TestField("Selected Recipe No.");
        Allocation.TestField("Selected Revision No.");
        if IsNullGuid(Allocation."Execution System ID") then begin
            ExecutionMgt.ExecuteProduction(Allocation);
            Allocation.Get(Allocation."Decision No.", Allocation."Decision Line No.", Allocation."Line No.");
        end;

        if not ProdRequest.GetBySystemId(Allocation."Execution System ID") then
            Error('Документ виконання для розподілу %1/%2/%3 не знайдено.', Allocation."Decision No.", Allocation."Decision Line No.", Allocation."Line No.");

        if ProdRequest."Proktek Order ID" <> 0 then
            Error('Для цього розподілу вже підтверджено Proktek Order ID %1. Повторний CREATE заблоковано.', ProdRequest."Proktek Order ID");

        if not IsNullGuid(ProdRequest."Proktek Order UUID") then begin
            if OrderSync.ReconcilePendingOrder(ProdRequest) then
                exit;

            Message('Повторна звірка не підтвердила Order %1. UUID збережено; повторний CREATE заблоковано.', ProdRequest."Proktek Order UUID");
            exit;
        end;

        RequestMgt.AssertMESExportAllowed(ProdRequest);
        AssertAllocationMatches(Allocation, ProdRequest);
        ValidateRecipeReadiness(Allocation);
        ConnectionMgt.GetActive(Connection);
        if Connection.Environment = Connection.Environment::Production then
            if not Confirm(
                'Буде перевірено/створено Customer і Site та створено реальний Order у ПРОДУКТИВНОМУ Proktek для розподілу %1/%2/%3. Продовжити?',
                false, Allocation."Decision No.", Allocation."Decision Line No.", Allocation."Line No.")
            then
                exit;

        EnsureMgt.EnsureForOrder(ProdRequest);
        OrderSync.SendPreparedOrder(ProdRequest);
    end;

    procedure ShowOrderDiagnostic(Allocation: Record "SI Supply Allocation")
    var
        ProdRequest: Record "SI Concrete Prod Request";
        OrderSync: Codeunit "SI Prok Order Sync";
        DiagnosticPage: Page "SI Prok Order Diagnostic";
        BaselineRequestBody: Text;
        BaselineResponseText: Text;
        TargetRequestBody: Text;
        TargetResponseText: Text;
        AnalysisText: Text;
    begin
        if IsNullGuid(Allocation."Execution System ID") then
            Error('Для розподілу %1/%2/%3 ще не створено документ виконання.', Allocation."Decision No.", Allocation."Decision Line No.", Allocation."Line No.");

        if not ProdRequest.GetBySystemId(Allocation."Execution System ID") then
            Error('Документ виконання для розподілу %1/%2/%3 не знайдено.', Allocation."Decision No.", Allocation."Decision Line No.", Allocation."Line No.");

        OrderSync.GetOrderDiagnostic(ProdRequest, BaselineRequestBody, BaselineResponseText, TargetRequestBody, TargetResponseText, AnalysisText);

        // GET-ORDERS goes through EDS and writes execution-log/response-buffer records.
        // End that write transaction before opening the modal diagnostic page.
        Commit();

        DiagnosticPage.SetDiagnostic(BaselineRequestBody, BaselineResponseText, TargetRequestBody, TargetResponseText, AnalysisText);
        DiagnosticPage.RunModal();
    end;

    local procedure ValidateRecipeReadiness(Allocation: Record "SI Supply Allocation")
    var
        Readiness: Codeunit "SI Prok Prod Readiness";
    begin
        Readiness.ValidateRecipe(Allocation."Selected Recipe No.", Allocation."Selected Revision No.");
    end;

    local procedure AssertAllocationMatches(Allocation: Record "SI Supply Allocation"; ProdRequest: Record "SI Concrete Prod Request")
    begin
        if (Allocation."Decision No." <> ProdRequest."Supply Decision No.") or
           (Allocation."Decision Line No." <> ProdRequest."Supply Decision Line No.") or
           (Allocation."Line No." <> ProdRequest."Supply Allocation Line No.") or
           (Allocation."Selected Recipe No." <> ProdRequest."Recipe No.") or
           (Allocation."Selected Revision No." <> ProdRequest."Recipe Revision No.") or
           (Allocation."Item No." <> ProdRequest."Item No.") or
           (Allocation."Variant Code" <> ProdRequest."Variant Code") or
           (Allocation.Quantity <> ProdRequest.Quantity) or
           (Allocation."Unit of Measure Code" <> ProdRequest."Unit of Measure Code") or
           (Allocation."Required on Site At" <> ProdRequest."Required Date/Time") or
           (Allocation."Source Location Code" <> ProdRequest."Source Location Code") or
           (Allocation."Target Location Code" <> ProdRequest."Location Code") or
           (Allocation."Construction Site Code" <> ProdRequest."Construction Site Code")
        then
            Error('Параметри розподілу не збігаються із зафіксованою заявкою %1. Зміна заявки та відправлення заборонені.', ProdRequest."Entry No.");
    end;

    local procedure IsNullGuid(Value: Guid): Boolean
    var
        EmptyGuid: Guid;
    begin
        exit(Value = EmptyGuid);
    end;
}
