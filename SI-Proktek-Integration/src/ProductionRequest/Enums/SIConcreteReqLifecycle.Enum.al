enum 57016 "SI Concrete Req Lifecycle"
{
    Extensible = false;
    Caption = 'Життєвий цикл виробничої заявки';

    value(0; "Legacy Review") { Caption = 'Потребує класифікації'; }
    value(10; Draft) { Caption = 'Чернетка'; }
    value(20; Confirmed) { Caption = 'Підтверджена'; }
    value(30; "In Production") { Caption = 'У виробництві'; }
    value(40; Completed) { Caption = 'Виробничо виконана'; }
    value(50; Cancelled) { Caption = 'Анульована'; }
    value(60; "Emergency Cancelled") { Caption = 'Аварійно анульована'; }
}
