codeunit 57265 "SI Prok Fact Driver Mgt."
{
    procedure Choose(FactEntryNo: Integer): Boolean
    var
        Fact: Record "SI Prok Production Fact";
        Shipment: Record "SI Prok Shipment";
        Selection: Record "SI Prok Driver Mapping" temporary;
        Mapping: Record "SI Prok Driver Mapping";
        Employee: Record Employee;
        DriverPage: Page "SI Prok Choose Driver";
        NamingMgt: Codeunit "SI Prok Naming Mgt.";
        OriginalUuid: Guid;
        OriginalConnection: Code[50];
        DriverName: Text[100];
    begin
        Fact.Get(FactEntryNo);
        ValidateFact(Fact, Shipment);
        OriginalUuid := Fact."Production UUID";
        OriginalConnection := Fact."Connection Code";

        // The selection page is isolated from both the fact and the persistent mapping.
        DriverPage.Load(OriginalConnection);
        DriverPage.LookupMode(true);
        if DriverPage.RunModal() <> Action::LookupOK then
            exit(false);
        DriverPage.GetRecord(Selection);

        // Do not hold write locks while the user selects a driver.
        // Re-read fact and shipment using the same lock order as shipment creation.
        Fact.LockTable();
        Fact.Get(FactEntryNo);
        if (Fact."Production UUID" <> OriginalUuid) or
           (Fact."Connection Code" <> OriginalConnection) then
            Error('Контекст виробничого факту змінився. Виберіть водія повторно.');
        Shipment.LockTable();
        ValidateFact(Fact, Shipment);

        Mapping.LockTable();
        if (Selection."Connection Code" <> Fact."Connection Code") or
           IsNullGuid(Selection."Driver UUID") then
            Error('Водій не належить до профілю Proktek цього факту.');
        if not Mapping.Get(Selection."Connection Code", Selection."Driver UUID") then
            Error('Зіставлення водія змінилося. Виберіть водія повторно.');
        if (Mapping."Employee No." = '') or (Mapping."Employee No." <> Selection."Employee No.") then
            Error('Зіставлення співробітника змінилося. Виберіть водія повторно.');
        if not Employee.Get(Mapping."Employee No.") then
            Error('Співробітника для вибраного водія не знайдено.');
        if not Employee."SI Is Driver" then
            Error('Вибраний співробітник більше не позначений як водій Proktek.');
        DriverName := NamingMgt.BuildDriverDisplayName(Employee);
        if DriverName = '' then
            Error('Не вдалося визначити ім’я водія.');
        if DriverName <> Selection."Driver Name" then
            Error('Ім’я водія змінилося. Виберіть водія повторно.');

        Fact."Manual Driver UUID" := Mapping."Driver UUID";
        Fact."Manual Driver Employee No." := Employee."No.";
        Fact."Manual Driver Name" := DriverName;
        Fact."Manual Driver Assigned At" := CurrentDateTime();
        Fact."Manual Driver Assigned By" := CopyStr(UserId(), 1, MaxStrLen(Fact."Manual Driver Assigned By"));
        Fact.Modify(true);

        // Update the existing operational snapshot in the same transaction.
        // If no shipment exists yet, TryCreateForFact will use the fact's selection.
        if Shipment."Entry No." <> 0 then begin
            Shipment."Driver UUID" := Fact."Manual Driver UUID";
            Shipment."Employee No." := Fact."Manual Driver Employee No.";
            Shipment."Driver Name" := Fact."Manual Driver Name";
            Shipment.Modify(true);
        end;
        exit(true);
    end;

    local procedure ValidateFact(Fact: Record "SI Prok Production Fact"; var Shipment: Record "SI Prok Shipment")
    begin
        Fact.TestField("Entry No.");
        Fact.TestField("Connection Code");
        if IsNullGuid(Fact."Production UUID") then
            Error('Виробничий факт не має Production UUID.');

        Shipment.Reset();
        Shipment.SetRange("Production UUID", Fact."Production UUID");
        if not Shipment.FindFirst() then begin
            Shipment.Init();
            Shipment."Entry No." := 0;
            exit;
        end;
        if (Shipment."Production Fact Entry No." <> Fact."Entry No.") or
           (Shipment."Connection Code" <> Fact."Connection Code") then
            Error('Документ відвантаження не відповідає виробничому факту.');
        if (Shipment.Status <> Shipment.Status::Open) or (Shipment."Closed At" <> 0DT) then
            Error('Не можна змінювати водія в закритому документі відвантаження.');

        // Do not replace a complete driver received through the normal MES flow.
        // A manual selection may be corrected again until the shipment is closed.
        if (Fact."Manual Driver Name" = '') and
           (Shipment."Driver Name" <> '') and (Shipment."Employee No." <> '') then
            Error('У документі відвантаження вже визначено водія.');
    end;
}
