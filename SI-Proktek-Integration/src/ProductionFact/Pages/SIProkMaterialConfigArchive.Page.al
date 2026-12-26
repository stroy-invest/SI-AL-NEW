page 57282 "SI Prok Material Config Arch."
{
    PageType = List;
    SourceTable = "SI Prok Raw API Response";
    Caption = 'Архів конфігурацій матеріалів Proktek';
    ApplicationArea = All;
    UsageCategory = Lists;
    Editable = false;
    SourceTableView = sorting("Entry No.") order(descending);

    layout
    {
        area(Content)
        {
            repeater(Configurations)
            {
                field("Entry No."; Rec."Entry No.") { ApplicationArea = All; }
                field("Received At"; Rec."Received At") { ApplicationArea = All; }
                field("Connection Code"; Rec."Connection Code") { ApplicationArea = All; }
                field("API Operation"; Rec."API Operation") { ApplicationArea = All; }
                field("Capture Mode"; Rec."Capture Mode") { ApplicationArea = All; }
                field("Processing Status"; Rec."Processing Status") { ApplicationArea = All; }
                field("Error Message"; Rec."Error Message") { ApplicationArea = All; }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(DownloadRaw)
            {
                Caption = 'Завантажити первинний JSON';
                ApplicationArea = All;
                Image = Download;
                trigger OnAction()
                var
                    RawStream: InStream;
                    FileName: Text;
                begin
                    Rec.CalcFields("Raw JSON");
                    if not Rec."Raw JSON".HasValue() then
                        exit;
                    Rec."Raw JSON".CreateInStream(RawStream, TextEncoding::UTF8);
                    FileName := StrSubstNo('Proktek_Material_Config_%1.json', Rec."Entry No.");
                    DownloadFromStream(RawStream, '', '', '', FileName);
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
        Rec.SetRange("API Operation", 'GETMATERIALSCONFIG');
        Rec.FilterGroup(PreviousFilterGroup);
    end;
}
