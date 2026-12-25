pageextension 57200 "SI Prok Construction Site Ext" extends "SI Construction Site Card"
{
    actions
    {
        addlast(Processing)
        {
            group(ProktekMasterData)
            {
                Caption = 'Proktek';
                action(SyncCurrentSiteToProktek)
                {
                    ApplicationArea = All;
                    Caption = 'Синхронізувати майданчик з Proktek';
                    Image = Refresh;

                    trigger OnAction()
                    var
                        Connection: Record "SI Prok Connection";
                        Orchestration: Codeunit "SI Prok Project Sync";
                    begin
                        CurrPage.SaveRecord();
                        Commit();
                        if Orchestration.SelectConnection(Connection, true) then
                            Orchestration.SyncProjectSite(Connection.Code, Rec."Project No.", Rec."Site Code");
                    end;
                }
            }
        }
    }
}
