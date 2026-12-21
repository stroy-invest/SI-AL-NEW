pageextension 66000 "SI TD Shipment List" extends "SI Prok Shipments"
{
    actions
    {
        addlast(Processing)
        {
            action(SITDExport)
            {
                ApplicationArea = All;
                Caption = 'Експортувати тестові дані';
                Image = Export;
                AccessByPermission = tabledata "SI Prok Shipment" = R;
                trigger OnAction()
                var
                    Selected: Record "SI Prok Shipment";
                    Transfer: Codeunit "SI TD Shipment Transfer";
                begin
                    CurrPage.SetSelectionFilter(Selected);
                    Transfer.ExportSelection(Selected);
                end;
            }
        }
    }
}
