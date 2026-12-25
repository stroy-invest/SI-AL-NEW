using System.Upgrade;

codeunit 57071 "SI Prok CPR Ctx Upgrade"
{
    Subtype = Upgrade;

    trigger OnUpgradePerCompany()
    var
        AppInfo: ModuleInfo;
        UpgradeTag: Codeunit "Upgrade Tag";
    begin
        // Preserve the historical context upgrade for earlier data versions.
        // From the audited 1.1.0.13 baseline it has already been applied;
        // do not rewrite existing business fields on the TC-01.01 upgrade.
        NavApp.GetCurrentModuleInfo(AppInfo);
        if AppInfo.DataVersion < Version.Create(1, 1, 0, 13) then
            BackfillSupplyRequestContext();

        if not UpgradeTag.HasUpgradeTag(GetUniversalContextUpgradeTag()) then begin
            BackfillUniversalContext();
            UpgradeTag.SetUpgradeTag(GetUniversalContextUpgradeTag());
        end;

        if UpgradeTag.HasUpgradeTag(GetLifecycleUpgradeTag()) then
            exit;
        // Catch rows created by the unchanged .14 legacy handlers after the schema upgrade.
        BackfillUniversalContext();
        ReconcileInterimStates();
        UpgradeTag.SetUpgradeTag(GetLifecycleUpgradeTag());
    end;

    local procedure GetLifecycleUpgradeTag(): Code[250]
    begin
        exit('SI-PROK-CPR-TC01-02-LIFECYCLE-1.1.0.15');
    end;

    local procedure ReconcileInterimStates()
    var
        ProdRequest: Record "SI Concrete Prod Request";
        Plan: Record "SI Prok Production Plan";
        Fact: Record "SI Prok Production Fact";
        OldMESStatus: Enum "SI Concrete MES Sync Status";
        OldLifecycle: Enum "SI Concrete Req Lifecycle";
    begin
        if not ProdRequest.FindSet(true) then
            exit;
        repeat
            OldMESStatus := ProdRequest."MES Sync Status";
            OldLifecycle := ProdRequest."Lifecycle Status";
            if (ProdRequest."Proktek Order ID" > 0) and (not IsNullGuid(ProdRequest."Proktek Order UUID")) then
                ProdRequest."MES Sync Status" := ProdRequest."MES Sync Status"::Confirmed
            else
                if (ProdRequest."Proktek Order ID" = 0) and (not IsNullGuid(ProdRequest."Proktek Order UUID")) then
                    ProdRequest."MES Sync Status" := ProdRequest."MES Sync Status"::"Pending Reconciliation";

            if ProdRequest."Lifecycle Status" = ProdRequest."Lifecycle Status"::Draft then begin
                Fact.SetRange("Prod. Request Entry No.", ProdRequest."Entry No.");
                if (not Fact.IsEmpty()) or Plan.Get(ProdRequest."Entry No.") or
                   (ProdRequest."Proktek Order ID" <> 0) or (not IsNullGuid(ProdRequest."Proktek Order UUID")) or
                   (ProdRequest."Proktek Last Message" <> '') or (ProdRequest."Proktek Order Synced At" <> 0DT) or
                   (not (ProdRequest.Status in [ProdRequest.Status::New, ProdRequest.Status::"Recipe Resolved"]))
                then
                    ProdRequest."Lifecycle Status" := ProdRequest."Lifecycle Status"::"Legacy Review"
                else
                    if ProdRequest."MES Sync Status" = ProdRequest."MES Sync Status"::Undefined then
                        ProdRequest."MES Sync Status" := ProdRequest."MES Sync Status"::"Not Sent";
            end;

            if (OldMESStatus <> ProdRequest."MES Sync Status") or (OldLifecycle <> ProdRequest."Lifecycle Status") then
                ProdRequest.Modify(false);
        until ProdRequest.Next() = 0;
    end;

    local procedure GetUniversalContextUpgradeTag(): Code[250]
    begin
        exit('SI-PROK-CPR-TC01-01-UNIVERSAL-CONTEXT-1.1.0.14');
    end;

    local procedure BackfillUniversalContext()
    var
        ProdRequest: Record "SI Concrete Prod Request";
        OldRequest: Record "SI Concrete Prod Request";
        Allocation: Record "SI Supply Allocation";
        SourceResolved: Boolean;
        ExecutedAllocation: Boolean;
    begin
        if not ProdRequest.FindSet(true) then
            exit;

        repeat
            OldRequest := ProdRequest;
            Clear(Allocation);
            ExecutedAllocation := false;

            // Do not reclassify a non-legacy request or infer a retrospective
            // origin from a fact linked later in the legacy process.
            if ProdRequest."Creation Mode" = ProdRequest."Creation Mode"::Undefined then begin
                SourceResolved := false;
                case ProdRequest."Source Type" of
                    ProdRequest."Source Type"::"Supply Request":
                        SourceResolved := TryBackfillInternal(ProdRequest, Allocation, ExecutedAllocation);
                    ProdRequest."Source Type"::"External Sale":
                        SourceResolved := TryBackfillExternal(ProdRequest);
                end;

                if SourceResolved then
                    ProdRequest."Creation Mode" := ProdRequest."Creation Mode"::Planned;
            end;

            BackfillMESStatus(ProdRequest);
            BackfillLifecycle(ProdRequest, ExecutedAllocation);

            if (OldRequest."Creation Mode" <> ProdRequest."Creation Mode") or
               (OldRequest."Recipient Type" <> ProdRequest."Recipient Type") or
               (OldRequest."Construction Site Code" <> ProdRequest."Construction Site Code") or
               (OldRequest."Source System ID" <> ProdRequest."Source System ID") or
               (OldRequest."Lifecycle Status" <> ProdRequest."Lifecycle Status") or
               (OldRequest."MES Sync Status" <> ProdRequest."MES Sync Status")
            then
                ProdRequest.Modify(false);
        until ProdRequest.Next() = 0;
    end;

    local procedure TryBackfillInternal(
        var ProdRequest: Record "SI Concrete Prod Request";
        var Allocation: Record "SI Supply Allocation";
        var ExecutedAllocation: Boolean): Boolean
    var
        DecisionHeader: Record "SI Supply Decision Header";
        DecisionLine: Record "SI Supply Decision Line";
        RequestHeader: Record "SI Supply Req Header";
        RequestLine: Record "SI Supply Req Line";
        Project: Record Job;
        Customer: Record Customer;
        Site: Record "SI Construction Site";
        OtherRequest: Record "SI Concrete Prod Request";
    begin
        if (ProdRequest."Source No." = '') or (ProdRequest."Source Line No." = 0) then
            exit(false);
        if not TryResolveAllocation(ProdRequest, Allocation) then
            exit(false);
        if Allocation."Supply Method" <> Allocation."Supply Method"::Production then
            exit(false);
        if (Allocation."Item No." <> ProdRequest."Item No.") or
           (Allocation."Variant Code" <> ProdRequest."Variant Code")
        then
            exit(false);

        OtherRequest.SetRange("Supply Decision No.", Allocation."Decision No.");
        OtherRequest.SetRange("Supply Decision Line No.", Allocation."Decision Line No.");
        OtherRequest.SetRange("Supply Allocation Line No.", Allocation."Line No.");
        OtherRequest.SetFilter("Entry No.", '<>%1', ProdRequest."Entry No.");
        if not OtherRequest.IsEmpty() then
            exit(false);

        if not DecisionHeader.Get(Allocation."Decision No.") then
            exit(false);
        if not DecisionLine.Get(Allocation."Decision No.", Allocation."Decision Line No.") then
            exit(false);
        if (DecisionHeader."Request No." <> ProdRequest."Source No.") or
           (DecisionLine."Request Line No." <> ProdRequest."Source Line No.")
        then
            exit(false);
        if not RequestHeader.Get(DecisionHeader."Request No.") then
            exit(false);
        if not RequestLine.Get(DecisionHeader."Request No.", DecisionLine."Request Line No.") then
            exit(false);
        if (RequestLine."Line Type" <> RequestLine."Line Type"::Item) or
           (RequestLine."Item No." <> ProdRequest."Item No.") or
           (RequestLine."Variant Code" <> ProdRequest."Variant Code")
        then
            exit(false);

        if (ProdRequest."Project No." = '') or
           (ProdRequest."Project No." <> DecisionHeader."Project No.") or
           (ProdRequest."Project No." <> RequestHeader."Project No.")
        then
            exit(false);
        if not Project.Get(ProdRequest."Project No.") then
            exit(false);
        if (ProdRequest."Customer No." = '') or
           (Project."SI Internal Customer No." <> ProdRequest."Customer No.")
        then
            exit(false);
        if (ProdRequest."Integration Customer No." <> '') and
           (ProdRequest."Integration Customer No." <> ProdRequest."Customer No.")
        then
            exit(false);
        if not Customer.Get(ProdRequest."Customer No.") then
            exit(false);
        if Customer."SI Customer Type" <> Customer."SI Customer Type"::"Internal Project" then
            exit(false);

        if (not IsNullGuid(ProdRequest."Source System ID")) and
           (ProdRequest."Source System ID" <> RequestLine.SystemId)
        then
            exit(false);
        if (ProdRequest."Recipient Type" <> ProdRequest."Recipient Type"::None) and
           (ProdRequest."Recipient Type" <> ProdRequest."Recipient Type"::InternalProject)
        then
            exit(false);

        // Site selection is authoritative only when the explicit decision line,
        // allocation and original request line do not conflict. Historic sites
        // may now be inactive: do not apply current active-site validation.
        if (DecisionLine."Construction Site Code" <> '') and
           (DecisionLine."Construction Site Code" = Allocation."Construction Site Code") and
           (DecisionLine."Construction Site Code" = RequestLine."Construction Site Code")
        then
            if Site.Get(ProdRequest."Project No.", DecisionLine."Construction Site Code") then
                if ProdRequest."Construction Site Code" = '' then
                    ProdRequest."Construction Site Code" := Site."Site Code";

        if IsNullGuid(ProdRequest."Source System ID") then
            ProdRequest."Source System ID" := RequestLine.SystemId;
        if ProdRequest."Recipient Type" = ProdRequest."Recipient Type"::None then
            ProdRequest."Recipient Type" := ProdRequest."Recipient Type"::InternalProject;

        // A reciprocal execution link is evidence of a legacy handoff, not
        // evidence of a particular date/user or of physical production.
        ExecutedAllocation := (Allocation."Execution System ID" = ProdRequest.SystemId) and
            (Allocation.Status in [Allocation.Status::Released, Allocation.Status::"In Progress", Allocation.Status::Fulfilled]);
        exit(true);
    end;

    local procedure TryResolveAllocation(
        ProdRequest: Record "SI Concrete Prod Request";
        var Allocation: Record "SI Supply Allocation"): Boolean
    var
        ByExecution: Record "SI Supply Allocation";
        HasTuple: Boolean;
    begin
        HasTuple := (ProdRequest."Supply Decision No." <> '') and
            (ProdRequest."Supply Decision Line No." <> 0) and
            (ProdRequest."Supply Allocation Line No." <> 0);

        ByExecution.SetRange("Execution System ID", ProdRequest.SystemId);
        if ByExecution.Count() > 1 then
            exit(false);

        if HasTuple then begin
            if not Allocation.Get(ProdRequest."Supply Decision No.", ProdRequest."Supply Decision Line No.", ProdRequest."Supply Allocation Line No.") then
                exit(false);
            if ByExecution.FindFirst() then
                if ByExecution.SystemId <> Allocation.SystemId then
                    exit(false);
        end else begin
            if not ByExecution.FindFirst() then
                exit(false);
            Allocation := ByExecution;
            // A partial tuple may be historical, but must not contradict the
            // reverse link. Never repair the old tuple in this migration.
            if (ProdRequest."Supply Decision No." <> '') and
               (ProdRequest."Supply Decision No." <> Allocation."Decision No.")
            then
                exit(false);
            if (ProdRequest."Supply Decision Line No." <> 0) and
               (ProdRequest."Supply Decision Line No." <> Allocation."Decision Line No.")
            then
                exit(false);
            if (ProdRequest."Supply Allocation Line No." <> 0) and
               (ProdRequest."Supply Allocation Line No." <> Allocation."Line No.")
            then
                exit(false);
        end;

        if (not IsNullGuid(Allocation."Execution System ID")) and
           (Allocation."Execution System ID" <> ProdRequest.SystemId)
        then
            exit(false);
        exit(true);
    end;

    local procedure TryBackfillExternal(var ProdRequest: Record "SI Concrete Prod Request"): Boolean
    var
        SalesLine: Record "Sales Line";
        Customer: Record Customer;
        OtherRequest: Record "SI Concrete Prod Request";
    begin
        if (ProdRequest."Source No." = '') or (ProdRequest."Source Line No." = 0) or (ProdRequest."Project No." <> '') then
            exit(false);
        if StrLen(ProdRequest."Source No.") > MaxStrLen(SalesLine."Document No.") then
            exit(false);
        if not SalesLine.Get(SalesLine."Document Type"::Order, ProdRequest."Source No.", ProdRequest."Source Line No.") then
            exit(false);
        if (SalesLine.Type <> SalesLine.Type::Item) or
           (SalesLine."No." <> ProdRequest."Item No.") or
           (SalesLine."Variant Code" <> ProdRequest."Variant Code") or
           (SalesLine."Sell-to Customer No." <> ProdRequest."Customer No.")
        then
            exit(false);
        if not Customer.Get(ProdRequest."Customer No.") then
            exit(false);
        if Customer."SI Customer Type" <> Customer."SI Customer Type"::External then
            exit(false);
        OtherRequest.SetRange("Source Type", ProdRequest."Source Type");
        OtherRequest.SetRange("Source No.", ProdRequest."Source No.");
        OtherRequest.SetRange("Source Line No.", ProdRequest."Source Line No.");
        OtherRequest.SetFilter("Entry No.", '<>%1', ProdRequest."Entry No.");
        if not OtherRequest.IsEmpty() then
            exit(false);
        if (not IsNullGuid(ProdRequest."Source System ID")) and
           (ProdRequest."Source System ID" <> SalesLine.SystemId)
        then
            exit(false);
        if (ProdRequest."Recipient Type" <> ProdRequest."Recipient Type"::None) and
           (ProdRequest."Recipient Type" <> ProdRequest."Recipient Type"::ExternalCustomer)
        then
            exit(false);

        if IsNullGuid(ProdRequest."Source System ID") then
            ProdRequest."Source System ID" := SalesLine.SystemId;
        if ProdRequest."Recipient Type" = ProdRequest."Recipient Type"::None then
            ProdRequest."Recipient Type" := ProdRequest."Recipient Type"::ExternalCustomer;
        // Do not copy mutable current Ship-to/contact data into history.
        exit(true);
    end;

    local procedure BackfillMESStatus(var ProdRequest: Record "SI Concrete Prod Request")
    begin
        if ProdRequest."MES Sync Status" <> ProdRequest."MES Sync Status"::Undefined then
            exit;

        if (ProdRequest."Proktek Order ID" > 0) and (not IsNullGuid(ProdRequest."Proktek Order UUID")) then begin
            ProdRequest."MES Sync Status" := ProdRequest."MES Sync Status"::Confirmed;
            exit;
        end;
        if (ProdRequest."Proktek Order ID" = 0) and (not IsNullGuid(ProdRequest."Proktek Order UUID")) then
            ProdRequest."MES Sync Status" := ProdRequest."MES Sync Status"::"Pending Reconciliation";

        // No locally stored ID/UUID does not prove the remote Order is absent.
        // In particular a legacy SAVE timeout is not authorization to retry.
    end;

    local procedure BackfillLifecycle(
        var ProdRequest: Record "SI Concrete Prod Request";
        ExecutedAllocation: Boolean)
    var
        Plan: Record "SI Prok Production Plan";
        Fact: Record "SI Prok Production Fact";
    begin
        if ProdRequest."Lifecycle Status" <> ProdRequest."Lifecycle Status"::"Legacy Review" then
            exit;
        if ProdRequest."Creation Mode" <> ProdRequest."Creation Mode"::Planned then
            exit;

        Fact.SetRange("Prod. Request Entry No.", ProdRequest."Entry No.");
        if not Fact.IsEmpty() then
            exit; // TC-08 verifies physical execution; never infer Completed from legacy batches.
        if ProdRequest.Status in [ProdRequest.Status::Completed, ProdRequest.Status::"In Production"] then
            exit;
        if ProdRequest.Status = ProdRequest.Status::Cancelled then begin
            // A local cancelled status is insufficient if a remote Order may exist.
            if (ProdRequest."Proktek Order ID" = 0) and IsNullGuid(ProdRequest."Proktek Order UUID") and
               (not Plan.Get(ProdRequest."Entry No.")) and (not ExecutedAllocation) and
               (ProdRequest."Proktek Last Message" = '') and (ProdRequest."Proktek Order Synced At" = 0DT)
            then
                ProdRequest."Lifecycle Status" := ProdRequest."Lifecycle Status"::Cancelled;
            exit;
        end;
        if ExecutedAllocation or
           (ProdRequest."MES Sync Status" in [ProdRequest."MES Sync Status"::Confirmed, ProdRequest."MES Sync Status"::"Pending Reconciliation"])
        then begin
            ProdRequest."Lifecycle Status" := ProdRequest."Lifecycle Status"::Confirmed;
            exit;
        end;
        if Plan.Get(ProdRequest."Entry No.") then
            exit; // Creating a legacy plan was not a formal confirmation.

        if (ProdRequest."Source Type" = ProdRequest."Source Type"::"External Sale") and
           (ProdRequest.Status in [ProdRequest.Status::New, ProdRequest.Status::"Recipe Resolved"]) and
           (ProdRequest."Proktek Order ID" = 0) and IsNullGuid(ProdRequest."Proktek Order UUID") and
           (ProdRequest."Proktek Last Message" = '') and (ProdRequest."Proktek Order Synced At" = 0DT)
        then
            ProdRequest."Lifecycle Status" := ProdRequest."Lifecycle Status"::Draft;

        // No historical Confirmed At/By is fabricated.
    end;

    local procedure IsNullGuid(Value: Guid): Boolean
    var
        EmptyGuid: Guid;
    begin
        exit(Value = EmptyGuid);
    end;

    local procedure BackfillSupplyRequestContext()
    var
        ProdRequest: Record "SI Concrete Prod Request";
        Allocation: Record "SI Supply Allocation";
        DecisionHeader: Record "SI Supply Decision Header";
        RequestHeader: Record "SI Supply Req Header";
        Project: Record Job;
        Changed: Boolean;
    begin
        ProdRequest.SetRange("Source Type", ProdRequest."Source Type"::"Supply Request");
        if not ProdRequest.FindSet(true) then
            exit;

        repeat
            Clear(Allocation);
            Allocation.SetRange("Execution System ID", ProdRequest.SystemId);
            if not Allocation.FindFirst() then begin
                Allocation.Reset();
                if (ProdRequest."Supply Decision No." <> '') and
                   (ProdRequest."Supply Decision Line No." <> 0) and
                   (ProdRequest."Supply Allocation Line No." <> 0)
                then
                    if not Allocation.Get(
                        ProdRequest."Supply Decision No.",
                        ProdRequest."Supply Decision Line No.",
                        ProdRequest."Supply Allocation Line No.")
                    then
                        Clear(Allocation);
            end;

            if Allocation."Decision No." <> '' then begin
                Changed := false;

                if ProdRequest."Supply Decision No." = '' then begin
                    ProdRequest."Supply Decision No." := Allocation."Decision No.";
                    Changed := true;
                end;
                if ProdRequest."Supply Decision Line No." = 0 then begin
                    ProdRequest."Supply Decision Line No." := Allocation."Decision Line No.";
                    Changed := true;
                end;
                if ProdRequest."Supply Allocation Line No." = 0 then begin
                    ProdRequest."Supply Allocation Line No." := Allocation."Line No.";
                    Changed := true;
                end;
                if ProdRequest."Source Location Code" = '' then begin
                    ProdRequest."Source Location Code" := Allocation."Source Location Code";
                    Changed := true;
                end;
                ProdRequest."Supply Method" := Allocation."Supply Method";
                Changed := true;

                if ProdRequest."Location Code" = '' then begin
                    ProdRequest."Location Code" := Allocation."Target Location Code";
                    Changed := true;
                end;

                if DecisionHeader.Get(Allocation."Decision No.") then begin
                    if ProdRequest."Project No." = '' then begin
                        ProdRequest."Project No." := DecisionHeader."Project No.";
                        Changed := true;
                    end;
                    if ProdRequest."Project Location Code" = '' then begin
                        ProdRequest."Project Location Code" := DecisionHeader."Project Location Code";
                        Changed := true;
                    end;

                    if RequestHeader.Get(DecisionHeader."Request No.") then begin
                        ProdRequest."Request Type" := RequestHeader."Request Type";
                        Changed := true;
                    end;

                    if (DecisionHeader."Project No." <> '') and Project.Get(DecisionHeader."Project No.") then begin
                        if ProdRequest."Integration Customer No." = '' then begin
                            ProdRequest."Integration Customer No." := Project."SI Internal Customer No.";
                            Changed := true;
                        end;
                        if ProdRequest."Customer No." = '' then begin
                            ProdRequest."Customer No." := Project."SI Internal Customer No.";
                            Changed := true;
                        end;
                    end;
                end;

                if Changed then
                    ProdRequest.Modify(false);
            end;
        until ProdRequest.Next() = 0;
    end;
}
