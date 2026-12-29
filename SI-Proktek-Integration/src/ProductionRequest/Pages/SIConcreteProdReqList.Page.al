page 57024 "SI Concrete Prod Req List"
{
    PageType = List;
    SourceTable = "SI Concrete Prod Request";
    CardPageId = "SI Concrete Prod Req Card";
    Caption = 'Заявки на виробництво бетону';
    ApplicationArea = All;
    UsageCategory = Lists;
    Editable = false;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Requests)
            {
                field("Entry No."; Rec."Entry No.")
                {
                    ApplicationArea = All;
                    DrillDown = true;
                    trigger OnDrillDown()
                    begin
                        OpenRequest(Rec);
                    end;
                }
                field("Lifecycle Status"; Rec."Lifecycle Status") { ApplicationArea = All; }
                field("MES Sync Status"; Rec."MES Sync Status") { ApplicationArea = All; }
                field("Creation Mode"; Rec."Creation Mode") { ApplicationArea = All; }
                field("Recipient Type"; Rec."Recipient Type") { ApplicationArea = All; }
                field("Construction Site Code"; Rec."Construction Site Code") { ApplicationArea = All; }
                field(Status; Rec.Status) { ApplicationArea = All; }
                field("Source Type"; Rec."Source Type") { ApplicationArea = All; }
                field("Source No."; Rec."Source No.") { ApplicationArea = All; }
                field("Customer No."; Rec."Customer No.") { ApplicationArea = All; }
                field("Item No."; Rec."Item No.") { ApplicationArea = All; }
                field("Variant Code"; Rec."Variant Code") { ApplicationArea = All; }
                field(Quantity; Rec.Quantity) { ApplicationArea = All; }
                field("Unit of Measure Code"; Rec."Unit of Measure Code") { ApplicationArea = All; }
                field("Required Date/Time"; Rec."Required Date/Time") { ApplicationArea = All; }
                field("Location Code"; Rec."Location Code") { ApplicationArea = All; }
                field("Recipe Snapshot Entry No."; Rec."Recipe Snapshot Entry No.") { ApplicationArea = All; }
                field("Formula Code"; Rec."Formula Code") { ApplicationArea = All; }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(OpenSelectedRequest)
            {
                ApplicationArea = All;
                Caption = 'Відкрити заявку';
                Image = View;
                trigger OnAction()
                begin
                    OpenRequest(Rec);
                end;
            }
            action(NewExternalRequest)
            {
                ApplicationArea = All;
                Caption = 'Нова заявка для зовнішнього клієнта';
                Image = NewDocument;
                trigger OnAction()
                var
                    Request: Record "SI Concrete Prod Request";
                    RequestMgt: Codeunit "SI Concrete Prod Req Mgt.";
                begin
                    RequestMgt.CreateManualExternal(Request);
                    Commit();
                    Page.Run(Page::"SI Prok External Prod Req Card", Request);
                end;
            }
        }
        area(Promoted)
        {
            actionref(NewExternalRequestPromoted; NewExternalRequest) { }
            actionref(OpenSelectedRequestPromoted; OpenSelectedRequest) { }
        }
    }
    local procedure OpenRequest(Request: Record "SI Concrete Prod Request")
    begin
        if Request.IsManualExternal() then
            Page.Run(Page::"SI Prok External Prod Req Card", Request)
        else
            Page.Run(Page::"SI Concrete Prod Req Card", Request);
    end;
}
