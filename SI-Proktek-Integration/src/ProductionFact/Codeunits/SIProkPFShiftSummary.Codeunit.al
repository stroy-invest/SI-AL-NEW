codeunit 57272 "SI Prok PF Shift Summary"
{
    // Read-only shift report. Normative consumption is based on the exact historical
    // recipe revision and actual produced volume, never on MES Requested Kg.
    procedure Export(FromDateTime: DateTime; ToDateTime: DateTime)
    var
        Groups: Record "SI Prok PF Shift Group" temporary;
        FactIndex: Record "SI Prok PF Sum Fact Index" temporary;
        Materials: Record "SI Prok PF Material Buffer" temporary;
        Grand: Record "SI Prok PF Material Buffer" temporary;
        Fact: Record "SI Prok Production Fact";
        Recipe: Record "SI Concrete Recipe";
        Revision: Record "SI Concrete Recipe Revision";
        Request: Record "SI Concrete Prod Request";
        Customer: Record Customer;
        Resolver: Codeunit "SI Prok PF Link Resolver";
        Writer: Codeunit "SI Prok PF Shift Writer";
        LinkState: Enum "SI Prok PF Link State";
        CustomerNo: Code[20];
        PrevCustomerNo: Code[20];
        CustomerM3: Decimal;
        TotalM3: Decimal;
        GroupCount: Integer;
        FirstGroup: Boolean;
    begin
        if (FromDateTime = 0DT) or (ToDateTime = 0DT) then
            Error('Укажіть дату й час початку та кінця зміни.');
        if ToDateTime <= FromDateTime then
            Error('Кінець зміни має бути пізнішим за початок.');

        Fact.SetFilter("Production Date/Time", '>=%1&<%2', FromDateTime, ToDateTime);
        if not Fact.FindSet() then
            Error('За вибраний період виробничих фактів Proktek не знайдено.');
        repeat
            ResolveHistoricalRecipe(Fact, Recipe, Revision);
            LinkState := Resolver.Resolve(Fact, Request);
            if LinkState = LinkState::Broken then
                Error('Факт #%1 має некоректний зв’язок із виробничою заявкою.', Fact."Entry No.");
            CustomerNo := Fact."Recipient Customer No.";
            if LinkState = LinkState::Linked then begin
                if (Request."Item No." <> Recipe."Item No.") or
                    (Request."Variant Code" <> Recipe."Variant Code") then
                    Error('Факт #%1: продукція рецептури не відповідає заявці.', Fact."Entry No.");
                if (CustomerNo <> '') and (Request."Customer No." <> '') and
                    (CustomerNo <> Request."Customer No.") then
                    Error('Факт #%1: замовник не відповідає виробничій заявці.', Fact."Entry No.");
                if Request."Customer No." <> '' then
                    CustomerNo := Request."Customer No.";
            end;
            if not Groups.Get(CustomerNo, Recipe."Item No.", Recipe."Variant Code",
                Recipe."Recipe No.", Revision."Revision No.") then begin
                Groups.Init();
                Groups."Customer No." := CustomerNo;
                Groups."Item No." := Recipe."Item No.";
                Groups."Variant Code" := Recipe."Variant Code";
                Groups."Recipe No." := Recipe."Recipe No.";
                Groups."Revision No." := Revision."Revision No.";
                GroupCount += 1;
                Groups."Group No." := GroupCount;
                Groups."Customer Name" := 'Без замовника';
                if CustomerNo <> '' then begin
                    Groups."Customer Name" := CustomerNo;
                    if Customer.Get(CustomerNo) then
                        Groups."Customer Name" := Customer.Name;
                end;
                Groups."Concrete Name" := GetConcreteName(Recipe);
                Groups."Recipe Name" := CopyStr(StrSubstNo('%1 v.%2', Recipe."Recipe No.",
                    Revision."Revision No."), 1, MaxStrLen(Groups."Recipe Name"));
                if Recipe.Description <> '' then
                    Groups."Recipe Name" := CopyStr(StrSubstNo('%1 v.%2', Recipe.Description,
                        Revision."Revision No."), 1, MaxStrLen(Groups."Recipe Name"));
                // Prefer the linked request's product caption, but never use a name as a key.
                if LinkState = LinkState::Linked then
                    if Request.GetProductDescription() <> '' then
                        Groups."Concrete Name" := CopyStr(Request.GetProductDescription(), 1, MaxStrLen(Groups."Concrete Name"));
                Groups.Insert();
            end;
            Groups."Produced M3" += Fact."Produced Quantity M3";
            Groups.Modify();
            FactIndex.Init();
            FactIndex."Group Key" := Format(Groups."Group No.", 0, 9);
            FactIndex."Fact Entry No." := Fact."Entry No.";
            FactIndex.Insert();
        until Fact.Next() = 0;

        Writer.Start(FromDateTime, ToDateTime);
        FirstGroup := true;
        if Groups.FindSet() then
            repeat
                if not FirstGroup and (PrevCustomerNo <> Groups."Customer No.") then begin
                    Writer.AddVolumeTotal('Разом за замовником, м³', CustomerM3);
                    Writer.BlankRow();
                    CustomerM3 := 0;
                end;
                FirstGroup := false;
                PrevCustomerNo := Groups."Customer No.";

                // A customer row precedes every concrete/revision block, as in the provided sample.
                Writer.AddConcrete(Groups."Customer Name", Groups."Concrete Name",
                    Groups."Recipe Name", Groups."Produced M3");
                Materials.Reset();
                Materials.DeleteAll();
                Recipe.Get(Groups."Recipe No.");
                Revision.Get(Groups."Recipe No.", Groups."Revision No.");
                AccumulateNormPerM3(Recipe, Revision, Materials);
                FactIndex.SetRange("Group Key", Format(Groups."Group No.", 0, 9));
                if FactIndex.FindSet() then
                    repeat
                        AccumulateActual(FactIndex."Fact Entry No.", Materials);
                    until FactIndex.Next() = 0;
                WriteMaterials(Writer, Materials, Grand, Groups."Produced M3");
                CustomerM3 += Groups."Produced M3";
                TotalM3 += Groups."Produced M3";
                Writer.BlankRow();
            until Groups.Next() = 0;
        Writer.AddVolumeTotal('Разом за замовником, м³', CustomerM3);
        Writer.AddVolumeTotal('ВСЬОГО ЗА ЗМІНУ, м³', TotalM3);
        Writer.BlankRow();
        Writer.AddGrandMaterialsTitle();
        if Grand.FindSet() then
            repeat
                Writer.AddGrandMaterial(Grand."Material Name", Grand."Norm Kg", Grand."Actual Kg",
                    false);
            until Grand.Next() = 0;
        Writer.AddSignatures();
        Writer.Download(StrSubstNo('ShiftReport_%1_%2',
            Format(FromDateTime, 0, '<Year4><Month,2><Day,2>_<Hours24,2><Minutes,2><Seconds,2>'),
            Format(ToDateTime, 0, '<Year4><Month,2><Day,2>_<Hours24,2><Minutes,2><Seconds,2>')));
    end;

    local procedure ResolveHistoricalRecipe(Fact: Record "SI Prok Production Fact"; var Recipe: Record "SI Concrete Recipe"; var Revision: Record "SI Concrete Recipe Revision")
    begin
        if (Fact."Recipe No." = '') or (Fact."Recipe Revision No." = 0) then
            Error('Факт #%1: не визначено історичну ревізію рецептури.', Fact."Entry No.");
        if not Recipe.Get(Fact."Recipe No.") then
            Error('Факт #%1: рецептуру %2 не знайдено.', Fact."Entry No.", Fact."Recipe No.");
        if not Revision.Get(Fact."Recipe No.", Fact."Recipe Revision No.") then
            Error('Факт #%1: історичну ревізію %2/%3 не знайдено.', Fact."Entry No.", Fact."Recipe No.", Fact."Recipe Revision No.");
        Recipe.TestField("Item No.");
        Recipe.TestField("Production BOM No.");
        Revision.TestField("Production BOM Version Code");
        if (Fact."Item No." <> '') and
            ((Fact."Item No." <> Recipe."Item No.") or (Fact."Variant Code" <> Recipe."Variant Code")) then
            Error('Факт #%1: продукція не відповідає історичній рецептурі.', Fact."Entry No.");
        if (Fact."Production BOM No." <> '') and (Fact."Production BOM No." <> Recipe."Production BOM No.") then
            Error('Факт #%1: конфлікт виробничої специфікації.', Fact."Entry No.");
        if (Fact."Production BOM Version Code" <> '') and
            (Fact."Production BOM Version Code" <> Revision."Production BOM Version Code") then
            Error('Факт #%1: конфлікт версії виробничої специфікації.', Fact."Entry No.");
    end;

    local procedure GetConcreteName(Recipe: Record "SI Concrete Recipe"): Text[150]
    var
        Item: Record Item;
        ItemVariant: Record "Item Variant";
    begin
        if (Recipe."Variant Code" <> '') and ItemVariant.Get(Recipe."Item No.", Recipe."Variant Code") and
            (ItemVariant.Description <> '') then
            exit(CopyStr(ItemVariant.Description, 1, 150));
        if Item.Get(Recipe."Item No.") then begin
            if Recipe."Variant Code" <> '' then
                exit(CopyStr(Item.Description + ' ' + Recipe."Variant Code", 1, 150));
            exit(CopyStr(Item.Description, 1, 150));
        end;
        exit(CopyStr(Recipe."Item No." + ' ' + Recipe."Variant Code", 1, 150));
    end;

    local procedure AccumulateNormPerM3(Recipe: Record "SI Concrete Recipe"; Revision: Record "SI Concrete Recipe Revision"; var Buffer: Record "SI Prok PF Material Buffer" temporary)
    var
        BOMVersion: Record "Production BOM Version";
        BOMLine: Record "Production BOM Line";
        Item: Record Item;
        Converter: Codeunit "SI Item UoM Conversion";
        M3Resolver: Codeunit "SI Prok Concrete M3 UoM";
        OutputQty: Decimal;
        SourceUoM: Code[10];
        M3UoM: Code[10];
        NormKg: Decimal;
        MaterialName: Text[150];
    begin
        Recipe.TestField("Output UoM Code");
        BOMVersion.Get(Recipe."Production BOM No.", Revision."Production BOM Version Code");
        M3UoM := M3Resolver.Resolve(Recipe."Item No.");
        if not Converter.CanConvertItemQuantity(Recipe."Item No.", Recipe."Variant Code", M3UoM, Recipe."Output UoM Code") then
            Error('Немає перерахунку M3 → %1 для рецептури %2.', Recipe."Output UoM Code", Recipe."Recipe No.");
        OutputQty := Converter.ConvertItemQuantity(Recipe."Item No.", Recipe."Variant Code", 1, M3UoM, Recipe."Output UoM Code");
        if OutputQty <= 0 then
            Error('Некоректна одиниця випуску рецептури %1.', Recipe."Recipe No.");

        BOMLine.SetRange("Production BOM No.", Recipe."Production BOM No.");
        BOMLine.SetRange("Version Code", Revision."Production BOM Version Code");
        if not BOMLine.FindSet() then
            Error('BOM історичної ревізії %1/%2 не має рядків.', Recipe."Recipe No.", Revision."Revision No.");
        repeat
            if BOMLine.Type <> BOMLine.Type::Item then
                Error('Непідтримуваний тип BOM Line %1 у рецептурі %2.', BOMLine."Line No.", Recipe."Recipe No.");
            BOMLine.TestField("No.");
            if BOMLine."Quantity per" < 0 then
                Error('Від’ємна норма матеріалу %1 у рецептурі %2.', BOMLine."No.", Recipe."Recipe No.");
            Item.Get(BOMLine."No.");
            SourceUoM := BOMLine."Unit of Measure Code";
            if SourceUoM = '' then
                SourceUoM := Item."Base Unit of Measure";
            if not Converter.CanConvertItemQuantity(BOMLine."No.", BOMLine."Variant Code", SourceUoM, 'KG') then
                Error('Немає перерахунку %1 → KG для матеріалу %2.', SourceUoM, BOMLine."No.");
            NormKg := Converter.ConvertItemQuantity(BOMLine."No.", BOMLine."Variant Code", BOMLine."Quantity per" * OutputQty, SourceUoM, 'KG');
            MaterialName := CopyStr(BOMLine.Description, 1, MaxStrLen(MaterialName));
            if MaterialName = '' then
                MaterialName := CopyStr(Item.Description, 1, MaxStrLen(MaterialName));
            if MaterialName = '' then
                MaterialName := BOMLine."No.";
            AddMaterial(Buffer, BCKey(BOMLine."No.", BOMLine."Variant Code"), MaterialName, NormKg, 0, true, false);
        until BOMLine.Next() = 0;
    end;

    local procedure AccumulateActual(FactEntryNo: Integer; var Buffer: Record "SI Prok PF Material Buffer" temporary)
    var
        Fact: Record "SI Prok Production Fact";
        Material: Record "SI Prok Prod Fact Material";
        MaterialKey: Text[250];
        MaterialName: Text[150];
    begin
        Fact.Get(FactEntryNo);
        Material.SetRange("Production Fact Entry No.", FactEntryNo);
        if not Material.FindSet() then
            Error('Факт #%1 не містить матеріалів.', FactEntryNo);
        repeat
            if Material."BC Material Resolved" and (Material."Item No." <> '') then
                MaterialKey := BCKey(Material."Item No.", Material."Variant Code")
            else
                MaterialKey := ExternalKey(Material, Fact."Connection Code");
            MaterialName := Material."Material Name";
            if MaterialName = '' then
                MaterialName := CopyStr(Material."External Material Code", 1, MaxStrLen(MaterialName));
            if MaterialName = '' then
                MaterialName := CopyStr(MaterialKey, 1, MaxStrLen(MaterialName));
            AddMaterial(Buffer, MaterialKey, MaterialName, 0, Material."Actual Kg", false, true);
        until Material.Next() = 0;
    end;

    local procedure AddMaterial(var Buffer: Record "SI Prok PF Material Buffer" temporary; MaterialKey: Text[250]; MaterialName: Text[150]; NormKg: Decimal; ActualKg: Decimal; HasNorm: Boolean; HasActual: Boolean)
    begin
        if not Buffer.Get(MaterialKey) then begin
            Buffer.Init();
            Buffer."Material Key" := MaterialKey;
            Buffer."Material Name" := MaterialName;
            Buffer.Insert();
        end;
        Buffer."Norm Kg" += NormKg;
        Buffer."Actual Kg" += ActualKg;
        Buffer."Has Norm" := Buffer."Has Norm" or HasNorm;
        Buffer."Has Actual Line" := Buffer."Has Actual Line" or HasActual;
        Buffer.Modify();
    end;

    local procedure WriteMaterials(var Writer: Codeunit "SI Prok PF Shift Writer"; var Buffer: Record "SI Prok PF Material Buffer" temporary; var Grand: Record "SI Prok PF Material Buffer" temporary; ProducedM3: Decimal)
    var
        PlanKg: Decimal;
        MaterialName: Text;
        GrandKey: Text[250];
        Highlight: Boolean;
    begin
        if Buffer.FindSet() then
            repeat
                PlanKg := Buffer."Norm Kg" * ProducedM3;
                MaterialName := Buffer."Material Name";
                Highlight := false;
                if Buffer."Has Norm" and (Buffer."Actual Kg" = 0) and (PlanKg > 0) then begin
                    MaterialName += ' · нормативний';
                    Highlight := true;
                end else
                    if not Buffer."Has Norm" and (Buffer."Actual Kg" <> 0) then begin
                        MaterialName := '↳ ' + MaterialName + ' · фактичний';
                        Highlight := true;
                    end;
                Writer.AddMaterial(MaterialName, Buffer."Norm Kg", PlanKg, Buffer."Actual Kg", Highlight);

                // Same grand-total display-name contract as the accepted period report (R6).
                GrandKey := CopyStr('NAME|' + UpperCase(DelChr(Buffer."Material Name", '<>', ' ')), 1, 250);
                if Buffer."Material Name" = '' then
                    GrandKey := Buffer."Material Key";
                AddMaterial(Grand, GrandKey, Buffer."Material Name", PlanKg, Buffer."Actual Kg",
                    Buffer."Has Norm", Buffer."Has Actual Line");
            until Buffer.Next() = 0;
    end;

    local procedure BCKey(ItemNo: Code[20]; VariantCode: Code[10]): Text[250]
    begin
        exit(CopyStr(StrSubstNo('BC|%1|%2', ItemNo, VariantCode), 1, 250));
    end;

    local procedure ExternalKey(Material: Record "SI Prok Prod Fact Material"; ConnectionCode: Code[50]): Text[250]
    begin
        if Material."Material UUID" <> '00000000-0000-0000-0000-000000000000' then
            exit(CopyStr('EXT|UUID|' + ConnectionCode + '|' + Format(Material."Material UUID"), 1, 250));
        if Material."External Material Code" <> '' then
            exit(CopyStr('EXT|CODE|' + ConnectionCode + '|' + Material."External Material Code", 1, 250));
        exit(CopyStr(StrSubstNo('EXT|UNIDENTIFIED|%1|%2|%3', ConnectionCode,
            Material."Production Fact Entry No.", Material."Line No."), 1, 250));
    end;
}
