page 57098 "SI Prok Raw API Responses"
{
    PageType = List;
    SourceTable = "SI Prok Raw API Response";
    Caption = 'Архів виробничих фактів Proktek';
    ApplicationArea = All;
    UsageCategory = Tasks;
    Editable = false;
    CardPageId = "SI Prok Raw API Response Card";
    SourceTableView = sorting("Entry No.") order(descending);
    layout
    {
        area(Content)
        {
            repeater(Responses)
            {
                field("Entry No."; Rec."Entry No.") { ApplicationArea = All; }
                field("Received At"; Rec."Received At") { ApplicationArea = All; }
                field("Connection Code"; Rec."Connection Code") { ApplicationArea = All; }
                field("API Operation"; Rec."API Operation") { ApplicationArea = All; }
                field("Production UUID"; Rec."Production UUID") { ApplicationArea = All; }
                field("Capture Mode"; Rec."Capture Mode") { ApplicationArea = All; }
                field("Intake Result"; Rec."Intake Result") { ApplicationArea = All; }
                field("Awaiting Completion"; Rec."Awaiting Completion") { ApplicationArea = All; }
                field("Production Fact Entry No."; Rec."Production Fact Entry No.") { ApplicationArea = All; }
                field("Processing Status"; Rec."Processing Status") { ApplicationArea = All; }
                field("Error Message"; Rec."Error Message") { ApplicationArea = All; }
            }
        }
    }
    actions
    {
        area(Processing)
        {
            action(OpenTechnicalLogs)
            {
                Caption = 'Технічний журнал Proktek';
                ApplicationArea = All;
                Image = Archive;
                RunObject = page "SI Prok Technical API Logs";
            }
            action(OpenConfigArchive)
            {
                Caption = 'Архів конфігурацій матеріалів';
                ApplicationArea = All;
                Image = Archive;
                RunObject = page "SI Prok Material Config Arch.";
            }
            action(RecoverProductionFact)
            {
                Caption = 'Прив’язати до заявки та повторити обробку';
                ApplicationArea = All;
                AccessByPermission = codeunit "SI Prok Fact Recovery" = X;
                trigger OnAction()
                var Recovery: Codeunit "SI Prok Fact Recovery";
                begin
                    Recovery.RecoverArchive(Rec);
                    CurrPage.Update(false);
                end;
            }
            action(DownloadRaw)
            {
                Caption = 'Завантажити первинний JSON';
                ApplicationArea = All;
                Image = Download;
                trigger OnAction()
                var I: InStream; FileName: Text;
                begin
                    Rec.CalcFields("Raw JSON");
                    if not Rec."Raw JSON".HasValue() then exit;
                    Rec."Raw JSON".CreateInStream(I, TextEncoding::UTF8);
                    FileName := StrSubstNo('Proktek_Raw_%1.json', Rec."Entry No.");
                    DownloadFromStream(I, '', '', '', FileName);
                end;
            }
        }
    }

    trigger OnOpenPage()
    var
        PreviousFilterGroup: Integer;
    begin
        // Keep the archive classification separate from user/page filters.
        PreviousFilterGroup := Rec.FilterGroup();
        Rec.FilterGroup(100);
        Rec.SetFilter("API Operation", '%1|%2', 'GETPRODUCTIONDETAILS', 'RECOVERY');
        Rec.FilterGroup(PreviousFilterGroup);
    end;
}
