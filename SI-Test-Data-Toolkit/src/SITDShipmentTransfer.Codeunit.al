codeunit 66000 "SI TD Shipment Transfer"
{
    procedure ExportSelection(var Shipment: Record "SI Prok Shipment")
    var
        Fact: Record "SI Prok Production Fact";
        Material: Record "SI Prok Prod Fact Material";
        Codec: Codeunit "SI TD Shipment Codec";
        TempBlob: Codeunit "Temp Blob";
        Package: JsonObject;
        Bundle: JsonObject;
        Bundles: JsonArray;
        Materials: JsonArray;
        OutS: OutStream;
        InS: InStream;
        FileName: Text;
    begin
        if not Shipment.FindSet() then
            Error('Виберіть документи відвантаження.');
        repeat
            Fact.Get(Shipment."Production Fact Entry No.");
            if (IsNullGuid(Fact."Production UUID")) or (Fact."Production UUID" <> Shipment."Production UUID") then
                Error('Некоректний зв’язок документа %1 з фактом.', Shipment."Entry No.");
            Clear(Bundle);
            Clear(Materials);
            Bundle.Add('shipment', Codec.EncodeShipment(Shipment));
            Bundle.Add('fact', Codec.EncodeFact(Fact));
            Material.SetRange("Production Fact Entry No.", Fact."Entry No.");
            if Material.FindSet() then
                repeat
                    Materials.Add(Codec.EncodeMaterial(Material));
                until Material.Next() = 0;
            Bundle.Add('materials', Materials);
            Bundles.Add(Bundle);
        until Shipment.Next() = 0;
        Package.Add('schema', 'SI-TD-SHIPMENT-1');
        Package.Add('sourceVersion', '1.1.0.4');
        Package.Add('bundles', Bundles);
        TempBlob.CreateOutStream(OutS, TextEncoding::UTF8);
        Package.WriteTo(OutS);
        TempBlob.CreateInStream(InS, TextEncoding::UTF8);
        FileName := 'ShipmentTestData.json';
        DownloadFromStream(InS, '', '', '', FileName);
    end;

    [CommitBehavior(CommitBehavior::Error)]
    procedure ImportPackage()
    var
        Environment: Codeunit "Environment Information";
        Package: JsonObject;
        T: JsonToken;
        BundleToken: JsonToken;
        Bundles: JsonArray;
        InS: InStream;
        FileName: Text;
        Imported: Integer;
        Skipped: Integer;
    begin
        if not Environment.IsSandbox() then
            Error('Імпорт дозволено лише в Sandbox.');
        if not UploadIntoStream('Імпорт тестових відвантажень', '', 'JSON (*.json)|*.json', FileName, InS) then
            exit;
        if not Package.ReadFrom(InS) then
            Error('Некоректний JSON.');
        Package.Get('schema', T);
        if T.AsValue().AsText() <> 'SI-TD-SHIPMENT-1' then
            Error('Непідтримуваний формат пакета.');
        Package.Get('sourceVersion', T);
        if T.AsValue().AsText() <> '1.1.0.4' then
            Error('Непідтримувана версія джерела.');
        Package.Get('bundles', T);
        Bundles := T.AsArray();
        if Bundles.Count() = 0 then
            Error('Пакет порожній.');
        if not Confirm('Документів у пакеті: %1. Імпортувати лише для тестування друку? Зовнішні залежності не переносяться. Використовуйте ізольовану тестову компанію без активних інтеграцій та облікових завдань.', false, Bundles.Count()) then
            exit;
        foreach BundleToken in Bundles do
            if ImportBundle(BundleToken.AsObject()) then
                Imported += 1
            else
                Skipped += 1;
        Message('Імпортовано: %1. Ідентичних пропущено: %2.', Imported, Skipped);
    end;

    local procedure ImportBundle(Bundle: JsonObject): Boolean
    var
        S: Record "SI Prok Shipment";
        F: Record "SI Prok Production Fact";
        M: Record "SI Prok Prod Fact Material";
        ExistingS: Record "SI Prok Shipment";
        ExistingF: Record "SI Prok Production Fact";
        ExistingM: Record "SI Prok Prod Fact Material";
        TempM: Record "SI Prok Prod Fact Material" temporary;
        Codec: Codeunit "SI TD Shipment Codec";
        T: JsonToken;
        MT: JsonToken;
        Materials: JsonArray;
        OldFactNo: Integer;
        Existing: Boolean;
    begin
        Bundle.Get('shipment', T);
        Codec.DecodeShipment(T.AsObject(), S);
        Bundle.Get('fact', T);
        Codec.DecodeFact(T.AsObject(), F);
        OldFactNo := F."Entry No.";
        if (OldFactNo <= 0) or (S."Entry No." <= 0) or IsNullGuid(F."Production UUID") or
           (S."Production UUID" <> F."Production UUID") or (S."Production Fact Entry No." <> OldFactNo) then
            Error('Некоректні ключі пакета.');
        Bundle.Get('materials', T);
        Materials := T.AsArray();
        foreach MT in Materials do begin
            Codec.DecodeMaterial(MT.AsObject(), M);
            if M."Production Fact Entry No." <> OldFactNo then
                Error('Рядок матеріалу належить іншому факту.');
            TempM := M;
            TempM.Insert(false);
        end;
        ExistingF.LockTable();
        ExistingS.LockTable();
        ExistingM.LockTable();
        ExistingF.SetRange("Production UUID", F."Production UUID");
        ExistingS.SetRange("Production UUID", F."Production UUID");
        Existing := ExistingF.FindFirst();
        if Existing <> ExistingS.FindFirst() then
            Error('Неповний наявний комплект для UUID %1.', F."Production UUID");
        if Existing then begin
            F."Entry No." := ExistingF."Entry No.";
            S."Entry No." := ExistingS."Entry No.";
            S."Production Fact Entry No." := F."Entry No.";
            if not Same(Codec.EncodeFact(F), Codec.EncodeFact(ExistingF)) or
               not Same(Codec.EncodeShipment(S), Codec.EncodeShipment(ExistingS)) then
                Error('Конфлікт даних UUID %1. Наявні записи не змінено.', F."Production UUID");
            ExistingM.SetRange("Production Fact Entry No.", F."Entry No.");
            if ExistingM.Count() <> TempM.Count() then
                Error('Конфлікт кількості матеріалів UUID %1.', F."Production UUID");
            if TempM.FindSet() then
                repeat
                    M := TempM;
                    M."Production Fact Entry No." := F."Entry No.";
                    if not ExistingM.Get(M."Production Fact Entry No.", M."Line No.") then
                        Error('Відсутній наявний рядок матеріалу.');
                    if not Same(Codec.EncodeMaterial(M), Codec.EncodeMaterial(ExistingM)) then
                        Error('Конфлікт рядка матеріалу.');
                until TempM.Next() = 0;
            exit(false);
        end;
        F."Entry No." := 0;
        F.Insert(false);
        if TempM.FindSet() then
            repeat
                M := TempM;
                M."Production Fact Entry No." := F."Entry No.";
                M.Insert(false);
            until TempM.Next() = 0;
        S."Entry No." := 0;
        S."Production Fact Entry No." := F."Entry No.";
        S.Insert(false);
        exit(true);
    end;

    local procedure Same(A: JsonObject; B: JsonObject): Boolean
    var
        AT: Text;
        BT: Text;
    begin
        A.WriteTo(AT);
        B.WriteTo(BT);
        exit(AT = BT);
    end;
}
