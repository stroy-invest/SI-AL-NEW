codeunit 57070 "SI Concrete Supply Handler"
{
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"SI Supply Execution Mgt.", 'OnExecuteProductionAllocation', '', false, false)]
    local procedure OnExecuteProductionAllocation(Allocation: Record "SI Supply Allocation"; var ExecutionReference: Code[50]; var ExecutionSystemId: Guid; var Handled: Boolean)
    var
        ProdRequest: Record "SI Concrete Prod Request";
        RequestMgt: Codeunit "SI Concrete Prod Req Mgt.";
    begin
        if Handled or (Allocation."Supply Method" <> Allocation."Supply Method"::Production) then
            exit;
        RequestMgt.EnsureFromAllocation(Allocation, ProdRequest);
        ExecutionReference := CopyStr(Format(ProdRequest."Entry No."), 1, MaxStrLen(ExecutionReference));
        ExecutionSystemId := ProdRequest.SystemId;
        Handled := true;
    end;
}
