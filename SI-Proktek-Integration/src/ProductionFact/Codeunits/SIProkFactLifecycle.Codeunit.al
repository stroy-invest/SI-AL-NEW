codeunit 57233 "SI Prok Fact Lifecycle"
{
    // Canonical post-intake pipeline. No journals, printing, inventory or G/L.
    procedure AfterImported(FactEntryNo: Integer)
    begin
        RouteFact(FactEntryNo, true);
    end;

    procedure AfterExisting(FactEntryNo: Integer)
    begin
        RouteFact(FactEntryNo, false);
    end;

    local procedure RouteFact(FactEntryNo: Integer; IsNew: Boolean)
    var
        Fact: Record "SI Prok Production Fact";
        Revision: Record "SI Concrete Recipe Revision";
        Binding: Codeunit "SI Prok Fact BC Binding Mgt.";
        ShipmentMgt: Codeunit "SI Prok Shipment Mgt.";
        Completion: Codeunit "SI Prok Plan Completion Mgt.";
    begin
        Fact.Get(FactEntryNo);
        if not Revision.Get(Fact."Recipe No.", Fact."Recipe Revision No.") then
            exit; // No historical revision: preserve fact, do not create documents.
        case Revision."Recipe Purpose" of
            Revision."Recipe Purpose"::Technological:
                begin
                    TryAssignOperationalCustomer(Fact, 'TECH-RECIPE');
                    exit; // No Production Order binding or Shipment.
                end;
            Revision."Recipe Purpose"::Commercial:
                begin
                    // Only an explicitly absent Proktek order is treated as no-order production.
                    // A present but unmatched Order UUID must follow the existing Binding diagnostics.
                    if IsNullGuid(Fact."Order UUID") and (Fact."Order ID" = 0) and
                       (Fact."Prod. Request Entry No." = 0) and
                       (Fact."BC Prod. Order No." = '') and
                       (Fact."BC Bound At" = 0DT) then begin
                        TryAssignOperationalCustomer(Fact, 'NO-ORDER-PROD');
                        exit; // No fabricated Production Order or Shipment.
                    end;
                    // Operational customer context is separate from the actual order recipient.
                    // Keep the existing guard against conflicting order contexts.
                    if Fact."Internal Customer No." <> '' then
                        Error('Факт %1 має Operations Customer %2, але містить контекст замовлення. Потрібна ручна перевірка.',
                            Fact."Entry No.", Fact."Internal Customer No.");
                    Binding.BindFact(Fact);
                    ShipmentMgt.EnsureForFact(FactEntryNo);
                    Completion.UpdateForFact(FactEntryNo);
                end;
        end;
    end;

    local procedure TryAssignOperationalCustomer(var Fact: Record "SI Prok Production Fact"; Purpose: Code[30])
    var
        InternalResolver: Codeunit "SI Prok Internal Cust Resolver";
        CustomerNo: Code[20];
    begin
        // Operational customer is optional metadata, not an intake prerequisite.
        // The actual recipient (internal project or external customer) is resolved separately.
        // Preserve the original association on replay; never silently remap historical facts.
        if Fact."Internal Customer No." <> '' then
            exit;
        if not InternalResolver.TryResolveForPurpose(Purpose, CustomerNo) then
            exit;
        Fact."Internal Customer No." := CustomerNo;
        Fact.Modify(true);
    end;
}
