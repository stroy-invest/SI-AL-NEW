pageextension 60004 "SI Customer Card Ext." extends "Customer Card"
{
    layout
    {
        addlast(General)
        {
            field("SI Customer Type"; Rec."SI Customer Type")
            {
                ApplicationArea = All;
                Caption = 'Тип клієнта';
                Editable = false;
                Importance = Promoted;
            }
        }
    }
}