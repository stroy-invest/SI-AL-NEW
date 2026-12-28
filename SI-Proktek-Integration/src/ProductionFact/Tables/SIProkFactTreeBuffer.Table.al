table 57220 "SI Prok Fact Tree Buffer"
{
    Caption = 'Ієрархія виробничих фактів';
    DataClassification = SystemMetadata;
    TableType = Temporary;

    fields
    {
        field(1; "Entry No."; Integer) { Caption = '№ рядка'; }
        field(10; "Node Type"; Option) { OptionMembers = Request,Fact,Party,Unlinked,Unmatched,BrokenLink,DateGroup,ConcreteGroup; OptionCaption = 'Заявка,Факт,Партія,Без замовлення,Незіставлене замовлення,Помилка прив’язки,Дата,Бетон'; }
        field(20; "Request Scope"; Option) { OptionMembers = None,SupplyRequest,ProductionRequest; OptionCaption = 'Немає,Заявка забезпечення,Виробнича заявка'; }
        field(30; Indentation; Integer) { Caption = 'Рівень'; }
        field(40; "Display Name"; Text[250]) { Caption = 'Заявка / факт'; }
        field(50; "Source No."; Code[30]) { Caption = 'Заявка'; }
        field(60; "Prod. Request Entry No."; Integer) { Caption = 'Виробнича заявка'; }
        field(70; "Fact Entry No."; Integer) { Caption = 'Факт'; }
        field(80; "Production Date/Time"; DateTime) { Caption = 'Дата/час'; }
        field(90; "Truck Plate"; Text[50]) { Caption = 'Автоміксер'; }
        field(100; "Item No."; Code[20]) { Caption = 'Бетон'; }
        field(110; "Planned Quantity M3"; Decimal) { Caption = 'План, м³'; DecimalPlaces = 0 : 5; }
        field(120; "Actual Quantity M3"; Decimal) { Caption = 'Факт MES, м³'; DecimalPlaces = 0 : 5; }
        field(130; "Quantity Known"; Boolean) { Caption = 'Обсяг відомий'; }
        field(140; "Plan Display"; Text[40]) { Caption = 'План, м³'; }
        field(150; "Actual Display"; Text[40]) { Caption = 'Факт MES, м³'; }
        field(160; "Link State"; Enum "SI Prok PF Link State") { Caption = 'Стан прив’язки'; }
        field(180; "Proktek Order No."; Text[150]) { Caption = 'Order No. Proktek'; }
        field(190; "Has Facts"; Boolean) { Caption = 'Є факти'; }
        // In-memory index fields; no changes to persistent production facts.
        field(200; "Production ID"; BigInteger) { Caption = 'Production ID'; }
        field(210; "Request Group Key"; Text[60]) { Caption = 'Група заявки'; }
        field(220; "Production Date"; Date) { Caption = 'Дата виробництва'; }
        field(230; "Concrete Group Key"; Text[250]) { Caption = 'Група бетону'; }
        field(240; "Concrete Name"; Text[150]) { Caption = 'Бетон'; }
        field(250; "Variant Code"; Code[10]) { Caption = 'Варіант'; }
    }
    keys
    {
        key(PK; "Entry No.") { Clustered = true; }
        key(RequestFacts; "Request Group Key", "Production ID", "Fact Entry No.") { }
        key(StateFacts; "Link State", "Production ID", "Fact Entry No.") { }
        key(DateConcreteFacts; "Link State", "Production Date", "Concrete Name", "Concrete Group Key", "Production ID", "Fact Entry No.") { }
    }
}
