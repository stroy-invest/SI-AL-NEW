pageextension 57020 "SI Prok Project Card Ext." extends "SI Construction Project Card"
{
    actions
    {
        addlast(Processing)
        {
            group(ProktekMasterData)
            {
                Caption = 'Proktek';
                action(SyncProjectWithSites)
                {
                    ApplicationArea = All;
                    Caption = 'Синхронізувати проєкт та всі майданчики';
                    Image = Refresh;
                    trigger OnAction()
                    var
                        Connection: Record "SI Prok Connection";
                        Orchestration: Codeunit "SI Prok Project Sync";
                    begin
                        CurrPage.SaveRecord();
                        Commit();
                        if Orchestration.SelectConnection(Connection, true) then
                            Orchestration.SyncProjectWithSites(Connection.Code, Rec."No.");
                    end;
                }
                action(SyncProjectCustomerToProktek)
                {
                    ApplicationArea = All;
                    Caption = 'Синхронізувати проєкт з Proktek';
                    Image = Refresh;
                    trigger OnAction()
                    var
                        Connection: Record "SI Prok Connection";
                        Orchestration: Codeunit "SI Prok Project Sync";
                    begin
                        CurrPage.SaveRecord();
                        Commit();
                        if Orchestration.SelectConnection(Connection, true) then
                            Orchestration.SyncProject(Connection.Code, Rec."No.");
                    end;
                }
                action(ReadProjectCustomerFromProktek)
                {
                    ApplicationArea = All;
                    Caption = 'Прочитати клієнта з Proktek';
                    Image = View;
                    trigger OnAction()
                    var
                        Connection: Record "SI Prok Connection";
                        Orchestration: Codeunit "SI Prok Project Sync";
                        CustomerRead: Codeunit "SI Prok Customer Read";
                    begin
                        CurrPage.SaveRecord();
                        Commit();
                        if Orchestration.SelectConnection(Connection, false) then
                            CustomerRead.ReadProjectCustomerForConnection(Connection, Rec);
                    end;
                }
            }
        }
    }
}
