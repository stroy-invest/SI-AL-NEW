enum 57015 "SI Concrete Creation Mode"
{
    Extensible = false;
    Caption = 'Режим створення виробничої заявки';

    value(0; Undefined) { Caption = 'Не визначено'; }
    value(10; Planned) { Caption = 'Планове'; }
    value(20; Retrospective) { Caption = 'Ретроспективне'; }
}
