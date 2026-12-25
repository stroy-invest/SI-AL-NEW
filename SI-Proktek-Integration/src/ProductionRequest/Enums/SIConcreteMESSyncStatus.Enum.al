enum 57017 "SI Concrete MES Sync Status"
{
    Extensible = false;
    Caption = 'Стан синхронізації виробничої заявки з MES';

    value(0; Undefined) { Caption = 'Не визначено'; }
    value(10; "Not Sent") { Caption = 'Не передано'; }
    value(20; "Transmission Pending") { Caption = 'Передача очікує'; }
    value(30; "Pending Reconciliation") { Caption = 'Очікує звіряння'; }
    value(40; Confirmed) { Caption = 'Передано до MES'; }
    value(50; Error) { Caption = 'Помилка'; }
    value(60; "Cancellation Pending") { Caption = 'Ануляція очікує підтвердження'; }
    value(70; "Cancellation Confirmed") { Caption = 'Припинення підтверджено'; }
}
