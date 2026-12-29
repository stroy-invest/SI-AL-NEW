pageextension 57030 "SI Prok Req Order Send" extends "SI Concrete Prod Req Card"
{

    actions
    {
        addlast(Processing)
        {
            action(SendProktekOrder)
            {
                ApplicationArea = All;
                Caption = 'Proktek: створити / звірити Order';
                Image = SendTo;
                Enabled = CanSendMES;
                ToolTip = 'Створює реальний Order у Proktek з поточної виробничої заявки.';

                trigger OnAction()
                var
                    OrderSync: Codeunit "SI Prok Order Sync";
                begin
                    CurrPage.SaveRecord();
                    OrderSync.SendOrder(Rec);
                    CurrPage.Update(false);
                end;
            }
        }
    }
    trigger OnAfterGetCurrRecord()
    var
        RequestMgt: Codeunit "SI Concrete Prod Req Mgt.";
    begin
        CanSendMES := RequestMgt.CanMESExport(Rec) or
            (Rec.IsManualExternal() and (Rec."MES Sync Status" = Rec."MES Sync Status"::"Pending Reconciliation"));
    end;

    var
        CanSendMES: Boolean;
}
