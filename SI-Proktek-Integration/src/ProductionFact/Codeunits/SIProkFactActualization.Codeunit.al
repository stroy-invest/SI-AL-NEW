codeunit 57266 "SI Prok Fact Actualization"
{
    // PF: one explicit correction of an initially zero-measurement snapshot.
    // The original and subsequent API archives (including their intake results)
    // are preserved. No re-import, rebinding, shipment recreation or posting.
    procedure Actualize(FactEntryNo: Integer): Boolean
    var
        Fact: Record "SI Prok Production Fact";
        Source: Record "SI Prok Raw API Response";
        Original: Record "SI Prok Raw API Response";
        PreviousRoot: JsonObject;
        IncomingRoot: JsonObject;
        Canonical: Text;
        PreviousCanonical: Text;
        TotalActual: Decimal;
        SourceNo: Integer;
        OriginalNo: Integer;
        SourceAt: DateTime;
        CaptureMgt: Codeunit "SI Prok Capture Mgt.";
        Compare: Codeunit "SI Prok Fact Content Compare";
        Normalizer: Codeunit "SI Prok UoM Normalizer";
        Technical: Codeunit "SI Prok Technical Validator";
    begin
        Fact.Get(FactEntryNo);
        AssertEligible(Fact);
        FindOriginal(Fact, Original);
        OriginalNo := Original."Entry No.";
        PreviousCanonical := Fact.GetCanonicalJson();

        // Always query the selected MES UUID directly. The original historical
        // Material Config archive is reused; no daily index or intake worker.
        CaptureMgt.FetchDetailForActualization(Fact, Original, Source);
        Fact.Get(FactEntryNo);
        AssertEligible(Fact);
        if Fact.GetCanonicalJson() <> PreviousCanonical then
            Error('Первинний факт змінився. Повторіть актуалізацію.');
        FindOriginal(Fact, Original);
        if Original."Entry No." <> OriginalNo then
            Error('Первинний архів змінився. Повторіть актуалізацію.');
        AssertSource(Fact, Original, Source);
        ParseAndValidate(Fact, Original, Source, PreviousRoot, IncomingRoot, TotalActual);
        ValidateLines(Fact, PreviousRoot, IncomingRoot, false);

        SourceNo := Source."Entry No.";
        SourceAt := Source."Received At";
        Canonical := Source.GetRecoveryCanonical();
        if not Confirm(
            'Актуалізувати факт Proktek %1 (запис BC %2) з архіву №%3 від %4?\Поточні витрати: 0 кг. Нові витрати: %5 кг.\Перевірте у Proktek, що виробництво завершено. Відвантаження та облік не запускаються.',
            false, Fact."Production ID", Fact."Entry No.", SourceNo, SourceAt, TotalActual) then
            exit(false);

        // No write locks while the user confirms. Revalidate everything after
        // taking locks, in the same fact -> shipment order as shipment creation.
        Fact.LockTable();
        Fact.Get(FactEntryNo);
        AssertEligible(Fact);
        AssertNoAccountingOrClosedShipment(Fact);
        if Fact.GetCanonicalJson() <> PreviousCanonical then
            Error('Первинний факт змінився. Повторіть актуалізацію.');
        Source.LockTable();
        Source.Get(SourceNo);
        if Source.GetRecoveryCanonical() <> Canonical then
            Error('Архівна відповідь змінилася. Повторіть актуалізацію.');
        FindOriginal(Fact, Original);
        if Original."Entry No." <> OriginalNo then
            Error('Первинний архів змінився. Повторіть актуалізацію.');
        AssertSource(Fact, Original, Source);
        ParseAndValidate(Fact, Original, Source, PreviousRoot, IncomingRoot, TotalActual);

        // Keep the fact PK, production date/time, plan/order/recipe/recipient and
        // manually assigned driver. Existing material rows/keys/mappings stay intact.
        ValidateLines(Fact, PreviousRoot, IncomingRoot, true);
        Fact.SetCanonicalJson(Canonical);
        Compare.Assess(Fact, IncomingRoot);
        if Fact."Execution Evidence" <> Fact."Execution Evidence"::PositiveObserved then
            Error('Нові дані не підтверджують додатні фактичні витрати.');
        // Positive materials do not prove an exact finished-good volume.
        // Assess leaves Ready for Posting = false, as for a normal new fact.
        Fact."Accounting Readiness" := Fact."Accounting Readiness"::Outdated;
        Clear(Fact."Accounting Checked At");
        Clear(Fact."Accounting Output Qty");
        Clear(Fact."Accounting Material Lines");
        Fact."Accounting Diagnostics" := 'Після актуалізації потрібна повторна облікова перевірка.';
        Fact."Actualized Original Raw No." := OriginalNo;
        Fact."Actualized From Raw No." := SourceNo;
        Fact."Actualized At" := CurrentDateTime();
        Fact."Actualized By" := CopyStr(UserId(), 1, MaxStrLen(Fact."Actualized By"));
        Fact.Modify(true);
        Normalizer.NormalizeFact(Fact."Entry No.");
        Technical.Assess(Fact);
        // The raw payload and canonical evidence are not changed. Document
        // the outcome of this manual workflow, not a fictitious intake conflict.
        Source."Error Message" := CopyStr(
            StrSubstNo('Ручну актуалізацію факту BC №%1 застосовано; первинний архів №%2.', Fact."Entry No.", OriginalNo),
            1, MaxStrLen(Source."Error Message"));
        Source.Modify(true);
        Message('Факт Proktek %1 актуалізовано. Фактичні витрати: %2 кг. Документ відвантаження збережено без змін.',
            Fact."Production ID", TotalActual);
        exit(true);
    end;

    local procedure AssertEligible(Fact: Record "SI Prok Production Fact")
    begin
        Fact.TestField("Entry No.");
        Fact.TestField("Connection Code");
        if IsNullGuid(Fact."Production UUID") then
            Error('Факт не має Production UUID.');
        if Fact."Capture Mode" <> Fact."Capture Mode"::Normal then
            Error('Актуалізація призначена для звичайних виробничих фактів.');
        if Fact."Actualized From Raw No." <> 0 then
            Error('Факт уже актуалізовано з архіву №%1.', Fact."Actualized From Raw No.");
        if (Fact."Verification Status" <> Fact."Verification Status"::"Suspected Failure") or
           (Fact."Execution Evidence" <> Fact."Execution Evidence"::ZeroObserved) or
           (Fact."Produced Quantity M3" <= 0) then
            Error('Дія дозволена лише для фактів з додатним обсягом і початковими нульовими фактичними витратами.');
        if Fact."Ready for Posting" or (Fact."Accounting Document No." <> '') then
            Error('Факт уже підготовлено до обліку. Потрібен окремий розбір.');
    end;

    local procedure AssertNoAccountingOrClosedShipment(Fact: Record "SI Prok Production Fact")
    var
        Shipment: Record "SI Prok Shipment";
        JournalLink: Record "SI Prok Journal Link";
        Attempt: Record "SI Prok Posting Attempt";
        Ledger: Record "Item Ledger Entry";
        Journal: Record "Item Journal Line";
    begin
        Shipment.LockTable();
        Shipment.SetRange("Production UUID", Fact."Production UUID");
        if Shipment.FindFirst() then begin
            if (Shipment."Production Fact Entry No." <> Fact."Entry No.") or
               (Shipment."Connection Code" <> Fact."Connection Code") or
               (Shipment."Quantity M3" <> Fact."Produced Quantity M3") then
                Error('Документ відвантаження не відповідає факту.');
            if (Shipment.Status <> Shipment.Status::Open) or (Shipment."Closed At" <> 0DT) then
                Error('Документ відвантаження закрито. Актуалізацію заборонено.');
        end;
        Shipment.Reset();
        Shipment.SetRange("Production Fact Entry No.", Fact."Entry No.");
        if Shipment.FindSet() then
            repeat
                if Shipment."Production UUID" <> Fact."Production UUID" then
                    Error('Знайдено документ відвантаження з іншим Production UUID.');
            until Shipment.Next() = 0;

        JournalLink.LockTable();
        JournalLink.SetRange("Fact Entry No.", Fact."Entry No.");
        if not JournalLink.IsEmpty() then
            Error('Факт має облікові зв’язки.');
        JournalLink.Reset();
        JournalLink.SetRange("Production UUID", Fact."Production UUID");
        if not JournalLink.IsEmpty() then
            Error('UUID факту має облікові зв’язки.');
        Attempt.LockTable();
        Attempt.SetRange("Production UUID", Fact."Production UUID");
        if not Attempt.IsEmpty() then
            Error('За фактом уже була спроба проведення.');
        Attempt.Reset();
        Attempt.SetRange("Fact Entry No.", Fact."Entry No.");
        if not Attempt.IsEmpty() then
            Error('За фактом уже була спроба проведення.');

        // Conservative additional check for facts with standard production orders.
        // Legacy journals/ledger entries may exist outside our custom links.
        if Fact."BC Prod. Order No." <> '' then begin
            Ledger.SetRange("Order Type", Ledger."Order Type"::Production);
            Ledger.SetRange("Order No.", Fact."BC Prod. Order No.");
            if not Ledger.IsEmpty() then
                Error('Виробниче замовлення вже має товарні операції. Потрібен окремий розбір.');
            Journal.SetRange("Order Type", Journal."Order Type"::Production);
            Journal.SetRange("Order No.", Fact."BC Prod. Order No.");
            if not Journal.IsEmpty() then
                Error('Виробниче замовлення має підготовлені товарні журнали.');
        end;
    end;

    local procedure AssertSource(Fact: Record "SI Prok Production Fact"; Original: Record "SI Prok Raw API Response"; Source: Record "SI Prok Raw API Response")
    begin
        if (Source."Production Fact Entry No." <> Fact."Entry No.") or
           (Source."Connection Code" <> Fact."Connection Code") or
           (Source."Capture Mode" <> Fact."Capture Mode") or
           (UpperCase(Source."API Operation") <> 'GETPRODUCTIONDETAILS') or
           (Source."Config Archive Entry No." <> Original."Config Archive Entry No.") or
           (Source."Processing Status" <> Source."Processing Status"::Processed) or
           (Source.GetRecoveryCanonical() = '') then
            Error('Архівна відповідь не відповідає цьому факту та його первинній конфігурації.');
        // Intake Result is deliberately NOT used: this is a standalone
        // snapshot for actualization, not a daily-import conflict.
    end;

    local procedure FindOriginal(Fact: Record "SI Prok Production Fact"; var Original: Record "SI Prok Raw API Response")
    begin
        FilterArchive(Fact, Original);
        Original.SetRange("Intake Result", Original."Intake Result"::Imported);
        if not Original.FindFirst() then
            Error('Не знайдено первинний архів прийнятого факту.');
        if Original.GetRecoveryCanonical() <> Fact.GetCanonicalJson() then
            Error('Первинний Canonical JSON не збігається з архівом. Потрібен окремий розбір.');
    end;

    local procedure FilterArchive(Fact: Record "SI Prok Production Fact"; var Archive: Record "SI Prok Raw API Response")
    begin
        Archive.Reset();
        Archive.SetRange("Production Fact Entry No.", Fact."Entry No.");
        Archive.SetRange("Connection Code", Fact."Connection Code");
        Archive.SetRange("Capture Mode", Fact."Capture Mode");
        Archive.SetRange("API Operation", 'GETPRODUCTIONDETAILS');
    end;

    local procedure ParseAndValidate(Fact: Record "SI Prok Production Fact"; Original: Record "SI Prok Raw API Response"; Source: Record "SI Prok Raw API Response"; var OldRoot: JsonObject; var NewRoot: JsonObject; var TotalActual: Decimal)
    var
        Compare: Codeunit "SI Prok Fact Content Compare";
        OldTiming: JsonObject;
        NewTiming: JsonObject;
        OldUuid: Guid;
        NewUuid: Guid;
        RawUuid: Guid;
        OldStart: Text;
        NewFinish: Text;
        KeyName: Text;
        ContextKeys: List of [Text];
        Reason: Text;
        OldQty: Decimal;
        NewQty: Decimal;
        Id: Text;
    begin
        if Source."Entry No." <= Original."Entry No." then
            Error('Нова архівна відповідь не є пізнішою за первинну.');
        if not Evaluate(RawUuid, Source."Production UUID") or (RawUuid <> Fact."Production UUID") then
            Error('UUID архівної відповіді не відповідає факту.');
        if not Evaluate(RawUuid, Original."Production UUID") or (RawUuid <> Fact."Production UUID") then
            Error('UUID первинного архіву не відповідає факту.');
        Clear(OldRoot);
        Clear(NewRoot);
        if not OldRoot.ReadFrom(Fact.GetCanonicalJson()) or not NewRoot.ReadFrom(Source.GetRecoveryCanonical()) then
            Error('Не вдалося прочитати Canonical JSON.');
        if not Compare.ValidateMaterials(OldRoot, Reason) then
            Error('Первинний Canonical JSON: %1', Reason);
        if not Compare.ValidateMaterials(NewRoot, Reason) then
            Error('Новий Canonical JSON: %1', Reason);

        Id := ReadText(OldRoot, 'productionUuid');
        if not Evaluate(OldUuid, Id) then
            Error('Некоректний первинний UUID.');
        Id := ReadText(NewRoot, 'productionUuid');
        if not Evaluate(NewUuid, Id) then
            Error('Некоректний новий UUID.');
        if (OldUuid <> Fact."Production UUID") or (NewUuid <> OldUuid) then
            Error('Ідентичність виробничого факту змінилася.');
        if not Compare.ReadDecimal(OldRoot, 'quantityM3', OldQty) or
           not Compare.ReadDecimal(NewRoot, 'quantityM3', NewQty) then
            Error('Не визначено обсяг виробництва.');
        if not Compare.ReadBoolean(OldRoot, 'quantityM3Present') or
           not Compare.ReadBoolean(NewRoot, 'quantityM3Present') or
           (OldQty <= 0) or (OldQty <> NewQty) or (OldQty <> Fact."Produced Quantity M3") then
            Error('Обсяг виробництва змінився або відсутній.');

        // Do not resolve a different business identity using the material correction.
        // Compare the canonical context; production date/time may change from start to end.
        ContextKeys.Add('productionId');
        ContextKeys.Add('plantId');
        ContextKeys.Add('automatic');
        ContextKeys.Add('operator');
        ContextKeys.Add('formula');
        ContextKeys.Add('customer');
        ContextKeys.Add('constructionSite');
        ContextKeys.Add('transport');
        ContextKeys.Add('order');
        ContextKeys.Add('services');
        ContextKeys.Add('deliveryNote');
        foreach KeyName in ContextKeys do
            AssertSameProperty(OldRoot, NewRoot, KeyName);

        OldTiming := ReadObject(OldRoot, 'timing');
        NewTiming := ReadObject(NewRoot, 'timing');
        OldStart := ReadText(OldTiming, 'startedAt');
        NewFinish := ReadText(NewTiming, 'finishedAt');
        if (OldStart = '') or (ReadText(OldTiming, 'finishedAt') <> OldStart) or
           (ReadText(NewTiming, 'startedAt') <> OldStart) then
            Error('Не підтверджено сценарій початкового незавершеного циклу за архівними датами.');
        if (NewFinish = '') or (NewFinish <= OldStart) then
            Error('Proktek ще не повернув пізніший час завершення цього замісу. Перевірте його стан і повторіть актуалізацію саме цього факту пізніше.');
        // This is an operator-approved repair, not an automatic completion rule.
        ValidateHoppers(OldRoot, NewRoot, TotalActual);
        if TotalActual <= 0 then
            Error('Нова відповідь не містить додатних фактичних витрат.');
    end;

    local procedure ValidateHoppers(OldRoot: JsonObject; NewRoot: JsonObject; var TotalActual: Decimal)
    var
        OldRows: JsonArray;
        NewRows: JsonArray;
        OldRow: JsonObject;
        NewRow: JsonObject;
        Token: JsonToken;
        Compare: Codeunit "SI Prok Fact Content Compare";
        Requested: Decimal;
        OldActual: Decimal;
        Actual: Decimal;
        Adjusted: Decimal;
        Hopper: Text;
        I: Integer;
    begin
        TotalActual := 0;
        OldRows := ReadArray(OldRoot, 'hoppers');
        NewRows := ReadArray(NewRoot, 'hoppers');
        if (OldRows.Count() = 0) or (OldRows.Count() <> NewRows.Count()) then
            Error('Змінився склад бункерів.');
        for I := 0 to NewRows.Count() - 1 do begin
            NewRows.Get(I, Token);
            NewRow := Token.AsObject();
            Hopper := ReadText(NewRow, 'hopper');
            OldRow := FindRow(OldRows, 'hopper', Hopper);
            AssertSameProperty(OldRow, NewRow, 'requestedKg');
            if not Compare.ReadDecimal(OldRow, 'actualKg', OldActual) or
               not Compare.ReadDecimal(NewRow, 'actualKg', Actual) or
               not Compare.ReadDecimal(NewRow, 'requestedKg', Requested) or
               not Compare.ReadDecimal(NewRow, 'adjustedKg', Adjusted) then
                Error('Некоректні показники бункера %1.', Hopper);
            if (OldActual <> 0) or (Actual < 0) or Compare.ReadBoolean(NewRow, 'actualKgInvalid') then
                Error('Некоректні або вже ненульові показники бункера %1.', Hopper);
            if (Requested <> 0) or (Actual <> 0) or (Adjusted <> 0) then begin
                if not Compare.ReadBoolean(NewRow, 'actualKgPresent') then
                    Error('У бункері %1 відсутній фактичний показник.', Hopper);
                // Do not reinterpret the historical material with a new config.
                AssertSameProperty(OldRow, NewRow, 'entCode');
                AssertSameProperty(OldRow, NewRow, 'materialUuid');
                AssertSameProperty(OldRow, NewRow, 'itemNo');
                AssertSameProperty(OldRow, NewRow, 'variantCode');
            end;
            TotalActual += Actual;
        end;
    end;

    local procedure ValidateLines(Fact: Record "SI Prok Production Fact"; OldRoot: JsonObject; NewRoot: JsonObject; Apply: Boolean)
    var
        OldRows: JsonArray;
        NewRows: JsonArray;
        Hoppers: JsonArray;
        Token: JsonToken;
        OldRow: JsonObject;
        NewRow: JsonObject;
        Hopper: JsonObject;
        Line: Record "SI Prok Prod Fact Material";
        Compare: Codeunit "SI Prok Fact Content Compare";
        Requested: Decimal;
        OldActual: Decimal;
        Actual: Decimal;
        Adjusted: Decimal;
        EntCode: Text;
        I: Integer;
        J: Integer;
        Slots: Integer;
        Observed: Integer;
    begin
        OldRows := ReadArray(OldRoot, 'materials');
        NewRows := ReadArray(NewRoot, 'materials');
        Hoppers := ReadArray(NewRoot, 'hoppers');
        if (OldRows.Count() = 0) or (OldRows.Count() <> NewRows.Count()) then
            Error('Змінився склад матеріалів виробництва.');
        if Apply then
            Line.LockTable();
        Line.SetRange("Production Fact Entry No.", Fact."Entry No.");
        if Line.Count() <> OldRows.Count() then
            Error('Збережені рядки матеріалів не відповідають первинному Canonical JSON.');
        for I := 0 to NewRows.Count() - 1 do begin
            NewRows.Get(I, Token);
            NewRow := Token.AsObject();
            EntCode := ReadText(NewRow, 'entCode');
            OldRow := FindRow(OldRows, 'entCode', EntCode);
            AssertSameProperty(OldRow, NewRow, 'uuid');
            AssertSameProperty(OldRow, NewRow, 'itemNo');
            AssertSameProperty(OldRow, NewRow, 'variantCode');
            AssertSameProperty(OldRow, NewRow, 'requestedKg');
            if not Compare.ReadDecimal(OldRow, 'actualKg', OldActual) or
               not Compare.ReadDecimal(NewRow, 'requestedKg', Requested) or
               not Compare.ReadDecimal(NewRow, 'adjustedKg', Adjusted) or
               not Compare.ReadDecimal(NewRow, 'actualKg', Actual) or
               (OldActual <> 0) or (Actual < 0) then
                Error('Некоректні показники матеріалу %1.', EntCode);
            Line.SetRange("External Material Code", EntCode);
            if Line.Count() <> 1 then
                Error('Не знайдено однозначний рядок матеріалу %1.', EntCode);
            Line.FindFirst();
            if (Line."Requested Kg" <> Requested) or (Line."Actual Kg" <> 0) or
               (Line."Item No." <> ReadText(OldRow, 'itemNo')) or
               (Line."Variant Code" <> ReadText(OldRow, 'variantCode')) then
                Error('Збережений матеріал %1 не відповідає початковим даним.', EntCode);
            if Apply then begin
                Line."Adjusted Kg" := Adjusted;
                Line."Actual Kg" := Actual;
                Line."Variance Kg" := Actual - Requested;
                Clear(Line."Variance %");
                if Requested <> 0 then
                    Line."Variance %" := 100 * Line."Variance Kg" / Requested;
                Slots := 0;
                Observed := 0;
                for J := 0 to Hoppers.Count() - 1 do begin
                    Hoppers.Get(J, Token);
                    Hopper := Token.AsObject();
                    if ReadText(Hopper, 'entCode') = EntCode then begin
                        Slots += 1;
                        if Compare.ReadBoolean(Hopper, 'actualKgPresent') then
                            Observed += 1;
                    end;
                end;
                Line."Source Slot Count" := Slots;
                Line."Actual Observed Slot Count" := Observed;
                Line.Modify(true);
            end;
        end;
    end;

    local procedure AssertSameProperty(OldRow: JsonObject; NewRow: JsonObject; KeyName: Text)
    var
        OldToken: JsonToken;
        NewToken: JsonToken;
        OldText: Text;
        NewText: Text;
    begin
        if not OldRow.Get(KeyName, OldToken) or not NewRow.Get(KeyName, NewToken) then
            Error('Відсутній реквізит %1.', KeyName);
        OldToken.WriteTo(OldText);
        NewToken.WriteTo(NewText);
        if OldText <> NewText then
            Error('Змінився реквізит %1. Потрібен окремий розбір.', KeyName);
    end;

    local procedure FindRow(Rows: JsonArray; KeyName: Text; KeyValue: Text): JsonObject
    var
        Token: JsonToken;
        Row: JsonObject;
        I: Integer;
    begin
        if KeyValue = '' then
            Error('Порожній ключ %1.', KeyName);
        for I := 0 to Rows.Count() - 1 do begin
            Rows.Get(I, Token);
            Row := Token.AsObject();
            if ReadText(Row, KeyName) = KeyValue then
                exit(Row);
        end;
        Error('Не знайдено первинний рядок %1=%2.', KeyName, KeyValue);
    end;

    local procedure ReadObject(Root: JsonObject; KeyName: Text): JsonObject
    var
        Token: JsonToken;
    begin
        if not Root.Get(KeyName, Token) or not Token.IsObject() then
            Error('Відсутній об’єкт %1.', KeyName);
        exit(Token.AsObject());
    end;

    local procedure ReadArray(Root: JsonObject; KeyName: Text): JsonArray
    var
        Token: JsonToken;
    begin
        if not Root.Get(KeyName, Token) or not Token.IsArray() then
            Error('Відсутній масив %1.', KeyName);
        exit(Token.AsArray());
    end;

    local procedure ReadText(Root: JsonObject; KeyName: Text): Text
    var
        Token: JsonToken;
    begin
        if Root.Get(KeyName, Token) and Token.IsValue() then
            if not Token.AsValue().IsNull() then
                exit(Token.AsValue().AsText());
        exit('');
    end;
}
