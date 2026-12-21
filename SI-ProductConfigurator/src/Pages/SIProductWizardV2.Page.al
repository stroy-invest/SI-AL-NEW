page 53046 "SI Product Wizard V2"
{
    PageType = Card;
    ApplicationArea = All;
    UsageCategory = Administration;
    Caption = 'Майстер конфігурації — V2 (тест)';
    Editable = true;

    layout
    {
        area(Content)
        {
            usercontrol(Wizard; "SI Config Wizard V2")
            {
                ApplicationArea = All;
                trigger ControlReady()
                begin
                    RefreshValuesStep();
                end;

                trigger FamilyLookupRequested()
                begin
                    SelectFamily();
                end;

                trigger BaseLookupRequested()
                begin
                    SelectBaseItem(LookupText);
                end;

                trigger ClearBaseRequested()
                begin
                    TestDraftExists();
                    if Confirm('Змінити базовий товар? Значення параметрів буде переініціалізовано.', false) then begin
                        Draft.Validate("Base Item No.", '');
                        SaveBaseItemFromRec();
                    end;
                    RefreshValuesStep();
                end;

                trigger ParameterLookupRequested()
                begin
                    AddConfigValueFromLookup();
                end;

                trigger ControlledValueLookupRequested(ParameterCode: Text)
                begin
                    SelectControlledValue(CopyStr(ParameterCode, 1, 30));
                end;

                trigger ReferenceValueLookupRequested(ParameterCode: Text)
                begin
                    SelectReferenceValue(CopyStr(ParameterCode, 1, 30));
                end;

                trigger ValueChanged(ParameterCode: Text; ValueField: Text; NewValue: Text)
                begin
                    UpdateConfigValue(CopyStr(ParameterCode, 1, 30), ValueField, NewValue);
                end;

                trigger DeleteRowRequested(ParameterCode: Text)
                begin
                    DeleteConfigValue(CopyStr(ParameterCode, 1, 30));
                end;

                trigger NamingOptionChanged(OptionName: Text; Enabled: Boolean)
                begin
                    TestDraftExists();
                    Draft.Get(CreatedConfigurationNo);
                    case OptionName of
                        'includeBase':
                            Draft.Validate("Include Base Name", Enabled);
                        'compact':
                            Draft.Validate("Compact Description Parts", Enabled);
                        else
                            exit;
                    end;
                    Draft.Modify(true);
                    RefreshValuesStep();
                end;

                trigger NextRequested()
                var
                    ValidationEngine: Codeunit "SI Validation Engine";
                    DuplicateNo: Code[20];
                begin
                    TestDraftExists();
                    ClearLastError();
                    if not ValidationEngine.TryValidateForWizard(CreatedConfigurationNo, DuplicateNo) then
                        Error('%1', GetLastErrorText());
                    if DuplicateNo <> '' then begin
                        ValidationEngine.ConfirmDuplicate(DuplicateNo);
                        exit;
                    end;
                    CurrentStep := CurrentStep::Configuration;
                    RefreshValuesStep();
                end;

                trigger BackRequested()
                begin
                    CurrentStep := CurrentStep::Values;
                    RefreshValuesStep();
                end;

                trigger FinishRequested()
                begin
                    FinishConfiguration();
                end;

                trigger CancelRequested()
                begin
                    DeleteWizardDraft();
                    CurrPage.Close();
                end;

            }
        }
    }

    trigger OnClosePage()
    begin
        if not WizardCompleted then
            DeleteWizardDraft();
    end;

    procedure GetCreatedConfigurationNo(): Code[20]
    begin
        if WizardCompleted then
            exit(CreatedConfigurationNo);
        exit('');
    end;

    procedure SetOpenCardByCaller()
    begin
        OpenCardByCaller := true;
    end;

    local procedure FinishConfiguration()
    var
        ConfigMgt: Codeunit "SI Product Config. Mgt.";
    begin
        if WizardCompleted then
            exit;
        TestDraftExists();
        if CurrentStep <> CurrentStep::Configuration then
            exit;
        if not ConfigMgt.ValidateConfiguration(CreatedConfigurationNo) then begin
            Draft.Get(CreatedConfigurationNo);
            Error('%1', Draft."Validation Message");
        end;
        Draft.Get(CreatedConfigurationNo);
        WizardCompleted := true;
        CurrPage.Close();
        if not OpenCardByCaller then
            Page.Run(Page::"SI Product Config. Card", Draft);
    end;

    local procedure SelectFamily()
    var
        Family: Record "SI Product Family";
        Families: Page "SI Product Families";
        ConfigMgt: Codeunit "SI Product Config. Mgt.";
    begin
        Family.SetRange(Blocked, false);
        Families.SetTableView(Family);
        Families.LookupMode(true);
        if Families.RunModal() <> Action::LookupOK then
            exit;
        Families.GetRecord(Family);
        if Family.Code = SelectedFamilyCode then
            exit;
        if CreatedConfigurationNo <> '' then
            if not Confirm('Змінити сімейство? Поточну чернетку буде видалено.', false) then
                exit;
        DeleteWizardDraft();
        SelectedFamilyCode := Family.Code;
        LoadSelectedFamily();
        CreatedConfigurationNo := ConfigMgt.CreateDraftConfiguration(SelectedFamilyCode);
        CurrentStep := CurrentStep::Values;
        ApplyInitializedDefaults();
        Draft.Get(CreatedConfigurationNo);
        LoadBaseItem();
        RefreshValuesStep();
    end;

    local procedure DeleteWizardDraft()
    var
        ConfigMgt: Codeunit "SI Product Config. Mgt.";
    begin
        if CreatedConfigurationNo <> '' then
            ConfigMgt.CancelDraftConfiguration(CreatedConfigurationNo);
        Clear(CreatedConfigurationNo);
        Clear(Draft);
        Clear(BaseItemDescription);
        Clear(BaseItemAvailable);
        Clear(VariantMode);
    end;

    local procedure ApplyInitializedDefaults()
    var
        ProductConfig: Record "SI Product Config.";
        ConfigValue: Record "SI Product Config. Value";
        FamilyParameter: Record "SI Family Parameter";
    begin
        ProductConfig.Get(CreatedConfigurationNo);
        ConfigValue.SetRange("Configuration No.", CreatedConfigurationNo);
        if ConfigValue.FindSet(true) then
            repeat
                if FamilyParameter.Get(ProductConfig."Family Code", ConfigValue."Parameter Code") then
                    ApplyMissingDefault(ConfigValue, FamilyParameter);
            until ConfigValue.Next() = 0;
    end;

    local procedure ApplyMissingDefault(var ConfigValue: Record "SI Product Config. Value"; FamilyParameter: Record "SI Family Parameter")
    begin
        if ConfigValue."Value Type" <> ConfigValue."Value Type"::"Controlled Value" then
            exit;
        if FamilyParameter."Default Value Code" = '' then
            exit;
        if ConfigValue."Parameter Value Code" <> '' then
            exit;
        if ConfigValue."Display Value" <> '' then
            exit;

        ConfigValue.Validate("Parameter Value Code", FamilyParameter."Default Value Code");
        ConfigValue.Modify(true);
    end;

    local procedure RefreshValuesStep()
    var
        V: Record "SI Product Config. Value";
        P: Record "SI Product Parameter";
        AvailableParameter: Record "SI Family Parameter";
        HasAvailableParameters: Boolean;
        Payload: JsonObject;
        Rows: JsonArray;
        Row: JsonObject;
        Data: Text;
        PreviewName: Text;
        PreviewError: Text;
    begin
        if CreatedConfigurationNo <> '' then
            Draft.Get(CreatedConfigurationNo);
        Payload.Add('review', CurrentStep = CurrentStep::Configuration);
        Payload.Add('family', SelectedFamilyCode);
        Payload.Add('base', BaseItemDescription);
        Payload.Add('hasDraft', CreatedConfigurationNo <> '');
        Payload.Add('baseAvailable', BaseItemAvailable);
        Payload.Add('includeBase', Draft."Include Base Name");
        Payload.Add('compact', Draft."Compact Description Parts");
        if CreatedConfigurationNo <> '' then begin
            V.SetRange("Configuration No.", CreatedConfigurationNo);
            V.SetCurrentKey("Configuration No.", "Parameter Order", "Parameter Code");
            if V.FindSet() then
                repeat
                    Clear(Row);
                    Row.Add('code', V."Parameter Code");
                    Row.Add('mandatory', IsMandatoryParameter(V."Parameter Code"));
                    if P.Get(V."Parameter Code") then
                        Row.Add('name', P.Description)
                    else
                        Row.Add('name', V."Parameter Code");
                    Row.Add('type', GetValueTypeToken(V."Value Type"));
                    Row.Add('caption', Format(V."Value Type"));
                    Row.Add('display', V."Display Value");
                    Row.Add('controlled', V."Parameter Value Code");
                    Row.Add('decimal', Format(V."Decimal Value"));
                    Row.Add('integer', Format(V."Integer Value"));
                    Row.Add('text', V."Text Value");
                    Row.Add('boolean', V."Boolean Value");
                    if V."Date Value" <> 0D then
                        Row.Add('date', Format(V."Date Value", 0, 9))
                    else
                        Row.Add('date', '');
                    Rows.Add(Row);
                until V.Next() = 0;
        end;
        if CreatedConfigurationNo <> '' then
            HasAvailableParameters := FilterAvailableParameters(Draft, AvailableParameter);
        Payload.Add('canAddParameter', HasAvailableParameters);
        if CreatedConfigurationNo <> '' then begin
            ClearLastError();
            if not TryBuildNamePreview(PreviewName) then begin
                Clear(PreviewName);
                PreviewError := GetLastErrorText();
            end;
        end;
        Payload.Add('previewName', PreviewName);
        Payload.Add('previewError', PreviewError);
        Payload.Add('variantMode', Draft."Base Item No." <> '');
        Payload.Add('rows', Rows);
        Payload.WriteTo(Data);
        CurrPage.Wizard.RenderState(Data);
    end;

    [TryFunction]
    local procedure TryBuildNamePreview(var PreviewName: Text)
    var
        NamingEngine: Codeunit "SI Naming Engine";
    begin
        PreviewName := NamingEngine.BuildDescription(CreatedConfigurationNo);
    end;

    local procedure LoadSelectedFamily()
    var
        ProductFamily: Record "SI Product Family";
    begin
        Clear(SelectedFamilyDescription);
        Clear(SelectedFamilyItemCategoryCode);
        Clear(SelectedFamilyNamePrefix);

        if SelectedFamilyCode = '' then
            exit;

        ProductFamily.Get(SelectedFamilyCode);

        if ProductFamily.Blocked then
            Error(BlockedFamilyErr, ProductFamily.Code);

        SelectedFamilyDescription := ProductFamily.Description;
        SelectedFamilyItemCategoryCode := ProductFamily."Item Category Code";
        SelectedFamilyNamePrefix := ProductFamily."Name Prefix";

        DetermineConfigurationMode();
    end;
    local procedure TestDraftExists()
    var
        ProductConfig: Record "SI Product Config.";
    begin
        if CreatedConfigurationNo = '' then
            Error(ConfigurationDraftMissingErr);

        if not ProductConfig.Get(CreatedConfigurationNo) then
            Error(ConfigurationDraftMissingErr);
    end;
    local procedure DetermineConfigurationMode()
    var
        Item: Record Item;
    begin
        Clear(BaseItemAvailable);
        Clear(VariantMode);

        if SelectedFamilyItemCategoryCode = '' then
            exit;

        Item.SetRange("Item Category Code", SelectedFamilyItemCategoryCode);
        Item.SetRange(Blocked, false);
        BaseItemAvailable := not Item.IsEmpty();

        VariantMode := Draft."Base Item No." <> '';
    end;
    local procedure SelectBaseItem(var LookupText: Text): Boolean
    var
        Item: Record Item;
        CurrentItem: Record Item;
        ItemList: Page "Item List";
    begin
        TestDraftExists();
        if not BaseItemAvailable then
            exit(false);

        Item.SetRange("Item Category Code", SelectedFamilyItemCategoryCode);
        Item.SetRange(Blocked, false);

        ItemList.SetTableView(Item);
        ItemList.LookupMode(true);

        if (Draft."Base Item No." <> '') and CurrentItem.Get(Draft."Base Item No.") then
            ItemList.SetRecord(CurrentItem);

        if ItemList.RunModal() <> Action::LookupOK then
            exit(false);

        ItemList.GetRecord(Item);
        if Item."No." = Draft."Base Item No." then
            exit(false);
        if not Confirm('Змінити базовий товар? Значення параметрів буде переініціалізовано.', false) then
            exit(false);
        LookupText := Item."No.";
        Draft.Validate("Base Item No.", Item."No.");
        SaveBaseItemFromRec();
        exit(true);
    end;
    local procedure SaveBaseItemFromRec()
    var
        ProductConfig: Record "SI Product Config.";
        ProductConfigMgt: Codeunit "SI Product Config. Mgt.";
        Item: Record Item;
        NewBaseItemNo: Code[20];
    begin
        TestDraftExists();
        NewBaseItemNo := Draft."Base Item No.";

        ProductConfig.Get(CreatedConfigurationNo);
        if ProductConfig."Base Item No." = NewBaseItemNo then begin
            LoadBaseItem();
            DetermineConfigurationMode();
            exit;
        end;

        ProductConfig.Validate("Base Item No.", NewBaseItemNo);
        ProductConfig.Modify(true);
        ProductConfigMgt.ReinitializeConfigValues(ProductConfig."No.");
        ApplyInitializedDefaults();

        ProductConfig.Get(CreatedConfigurationNo);
        Draft := ProductConfig;

        if NewBaseItemNo <> '' then begin
            Item.Get(NewBaseItemNo);
            BaseItemDescription := Item.Description;
        end else
            Clear(BaseItemDescription);

        DetermineConfigurationMode();
        RefreshValuesStep();
    end;
    local procedure GetValueTypeToken(ValueType: Enum "SI Param. Value Type"): Text
    begin
        case ValueType of
            ValueType::"Controlled Value":
                exit('Controlled Value');
            ValueType::Decimal:
                exit('Decimal');
            ValueType::Integer:
                exit('Integer');
            ValueType::Text:
                exit('Text');
            ValueType::Boolean:
                exit('Boolean');
            ValueType::Date:
                exit('Date');
            ValueType::Reference:
                exit('Reference');
        end;

        exit('');
    end;

    local procedure FilterAvailableParameters(ProductConfig: Record "SI Product Config."; var FamilyParameter: Record "SI Family Parameter"): Boolean
    var
        ExistingValue: Record "SI Product Config. Value";
        HasAvailable: Boolean;
        AvailableFilter: Text;
        ParameterCodeText: Text;
    begin
        FamilyParameter.Reset();
        FamilyParameter.SetRange("Family Code", ProductConfig."Family Code");
        FamilyParameter.SetRange(Blocked, false);

        if ProductConfig."Base Item No." <> '' then
            FamilyParameter.SetRange(
                "ERP Projection Role",
                FamilyParameter."ERP Projection Role"::"Variant Identity")
        else
            FamilyParameter.SetRange(
                "ERP Projection Role",
                FamilyParameter."ERP Projection Role"::"Item Identity");

        if FamilyParameter.FindSet() then
            repeat
                if not ExistingValue.Get(ProductConfig."No.", FamilyParameter."Parameter Code") then begin
                    if AvailableFilter <> '' then
                        AvailableFilter += '|';
                    ParameterCodeText := FamilyParameter."Parameter Code";
                    AvailableFilter += '''' + ParameterCodeText.Replace('''', '''''') + '''';
                    HasAvailable := true;
                end;
            until FamilyParameter.Next() = 0;
        if HasAvailable then
            FamilyParameter.SetFilter("Parameter Code", AvailableFilter);
        exit(HasAvailable);
    end;

    local procedure IsMandatoryParameter(ParameterCode: Code[30]): Boolean
    var
        FamilyParameter: Record "SI Family Parameter";
    begin
        Draft.Get(CreatedConfigurationNo);
        FamilyParameter.Get(Draft."Family Code", ParameterCode);
        exit(FamilyParameter.Mandatory);
    end;

    local procedure AddConfigValueFromLookup()
    var
        ProductConfig: Record "SI Product Config.";
        ProductConfigValue: Record "SI Product Config. Value";
        FamilyParameter: Record "SI Family Parameter";
        FamilyParametersPage: Page "SI Family Parameters";
    begin
        TestDraftExists();
        ProductConfig.Get(CreatedConfigurationNo);

        if not FilterAvailableParameters(ProductConfig, FamilyParameter) then begin
            RefreshValuesStep();
            exit;
        end;

        Clear(FamilyParametersPage);
        FamilyParametersPage.SetTableView(FamilyParameter);
        FamilyParametersPage.LookupMode(true);
        FamilyParametersPage.Editable(false);

        if FamilyParametersPage.RunModal() <> Action::LookupOK then
            exit;

        FamilyParametersPage.GetRecord(FamilyParameter);

        if ProductConfigValue.Get(
            CreatedConfigurationNo,
            FamilyParameter."Parameter Code")
        then
            Error(ParameterAlreadyAddedErr, FamilyParameter."Parameter Code");

        ProductConfigValue.Init();
        ProductConfigValue."Configuration No." := CreatedConfigurationNo;
        ProductConfigValue.Validate(
            "Parameter Code",
            FamilyParameter."Parameter Code");
        ProductConfigValue.Insert(true);
        ApplyMissingDefault(ProductConfigValue, FamilyParameter);

        ShowNewConfigValueRow := false;
        RefreshValuesStep();
    end;
    local procedure SelectControlledValue(ParameterCode: Code[30])
    var
        ProductConfigValue: Record "SI Product Config. Value";
        ParameterValue: Record "SI Parameter Value";
        CurrentParameterValue: Record "SI Parameter Value";
        ParameterValuesPage: Page "SI Parameter Values";
        Source: Codeunit "SI Dynamic Value Source";
        SelectedCode: Code[30];
    begin
        TestDraftExists();
        ProductConfigValue.Get(CreatedConfigurationNo, ParameterCode);
        ProductConfigValue.TestField(
            "Value Type",
            ProductConfigValue."Value Type"::"Controlled Value");

        if Source.IsDynamic(ParameterCode) then begin
            if Source.Lookup(ParameterCode, SelectedCode) then begin
                ProductConfigValue.Validate("Parameter Value Code", SelectedCode);
                ProductConfigValue.Modify(true);
                RefreshValuesStep();
            end;
            exit;
        end;
        ParameterValue.SetRange("Parameter Code", ParameterCode);
        ParameterValue.SetRange(Blocked, false);

        Clear(ParameterValuesPage);
        ParameterValuesPage.SetTableView(ParameterValue);
        ParameterValuesPage.LookupMode(true);

        if (ProductConfigValue."Parameter Value Code" <> '') and
           CurrentParameterValue.Get(
                ParameterCode,
                ProductConfigValue."Parameter Value Code")
        then
            ParameterValuesPage.SetRecord(CurrentParameterValue);

        if ParameterValuesPage.RunModal() <> Action::LookupOK then
            exit;

        ParameterValuesPage.GetRecord(ParameterValue);
        ProductConfigValue.Validate(
            "Parameter Value Code",
            ParameterValue.Code);
        ProductConfigValue.Modify(true);

        RefreshValuesStep();
    end;
    local procedure SelectReferenceValue(ParameterCode: Code[30])
    var
        ProductConfig: Record "SI Product Config.";
        ProductConfigValue: Record "SI Product Config. Value";
        ProductParameter: Record "SI Product Parameter";
        FamilyParameter: Record "SI Family Parameter";
        ReferenceParameterMgt: Codeunit "SI Reference Parameter Mgt.";
        SelectedSystemId: Guid;
        SelectedKey: Text[250];
        SelectedDisplayValue: Text[250];
    begin
        TestDraftExists();
        ProductConfig.Get(CreatedConfigurationNo);
        ProductConfigValue.Get(CreatedConfigurationNo, ParameterCode);
        ProductConfigValue.TestField(
            "Value Type",
            ProductConfigValue."Value Type"::Reference);
        ProductParameter.Get(ParameterCode);
        ProductParameter.TestField("Reference Type");
        FamilyParameter.Get(ProductConfig."Family Code", ParameterCode);

        if not ReferenceParameterMgt.LookupValue(
            ProductConfig,
            FamilyParameter,
            ProductParameter."Reference Type",
            ProductConfigValue."Reference SystemId",
            SelectedSystemId,
            SelectedKey,
            SelectedDisplayValue)
        then
            exit;

        ProductConfigValue.SetReferenceValue(
            SelectedSystemId,
            SelectedKey,
            SelectedDisplayValue);
        ProductConfigValue.Modify(true);
        RefreshValuesStep();
    end;
    local procedure UpdateConfigValue(
        ParameterCode: Code[30];
        ValueField: Text;
        NewValue: Text)
    var
        ProductConfigValue: Record "SI Product Config. Value";
        DecimalValue: Decimal;
        IntegerValue: Integer;
        BooleanValue: Boolean;
        DateValue: Date;
    begin
        TestDraftExists();
        ProductConfigValue.Get(CreatedConfigurationNo, ParameterCode);

        case ValueField of
            'Decimal Value':
                begin
                    if not Evaluate(DecimalValue, NewValue) then
                        Error(InvalidDecimalValueErr, NewValue);
                    ProductConfigValue.Validate("Decimal Value", DecimalValue);
                end;
            'Integer Value':
                begin
                    if not Evaluate(IntegerValue, NewValue) then
                        Error(InvalidIntegerValueErr, NewValue);
                    ProductConfigValue.Validate("Integer Value", IntegerValue);
                end;
            'Text Value':
                ProductConfigValue.Validate(
                    "Text Value",
                    CopyStr(NewValue, 1, MaxStrLen(ProductConfigValue."Text Value")));
            'Boolean Value':
                begin
                    BooleanValue := LowerCase(NewValue) = 'true';
                    ProductConfigValue.Validate("Boolean Value", BooleanValue);
                end;
            'Date Value':
                begin
                    if NewValue = '' then
                        DateValue := 0D
                    else
                        if not Evaluate(DateValue, NewValue, 9) then
                            Error(InvalidDateValueErr, NewValue);
                    ProductConfigValue.Validate("Date Value", DateValue);
                end;
            else
                Error(UnknownValueFieldErr, ValueField);
        end;

        ProductConfigValue.Modify(true);
        RefreshValuesStep();
    end;
    local procedure DeleteConfigValue(ParameterCode: Code[30])
    var
        ProductConfigValue: Record "SI Product Config. Value";
    begin
        TestDraftExists();
        if not ProductConfigValue.Get(CreatedConfigurationNo, ParameterCode) then
            exit;

        if IsMandatoryParameter(ParameterCode) then
            Error(MandatoryParameterDeleteErr, ParameterCode);

        ProductConfigValue.Delete(true);
        RefreshValuesStep();
    end;
    local procedure LoadBaseItem()
    var
        ProductConfig: Record "SI Product Config.";
        Item: Record Item;
    begin
        Clear(Draft."Base Item No.");
        Clear(BaseItemDescription);

        if CreatedConfigurationNo = '' then
            exit;

        if not ProductConfig.Get(CreatedConfigurationNo) then
            exit;

        Draft := ProductConfig;

        if (Draft."Base Item No." <> '') and Item.Get(Draft."Base Item No.") then
            BaseItemDescription := Item.Description;

        DetermineConfigurationMode();
    end;
    var
        Draft: Record "SI Product Config.";
        LookupText: Text;
        CurrentStep: Enum "SI Product Wizard Step";
        SelectedFamilyCode: Code[30];
        SelectedFamilyDescription: Text[100];
        SelectedFamilyItemCategoryCode: Code[20];
        SelectedFamilyNamePrefix: Text[50];
        CreatedConfigurationNo: Code[20];
        BaseItemDescription: Text[100];
        BaseItemAvailable: Boolean;
        VariantMode: Boolean;
        WizardCompleted: Boolean;
        OpenCardByCaller: Boolean;
        ConfigValuesGridReady: Boolean;
        ShowNewConfigValueRow: Boolean;

        FamilyStepText: Text[100];
        ValuesStepText: Text[100];
        ReviewStepText: Text[100];
        FamilyInstructionText: Text[500];
        ValuesInstructionText: Text[500];
        ReviewInstructionText: Text[500];
        ReviewNoteText: Text[500];
        PreviewObjectTypeText: Text[30];
        PreviewDescriptionText: Text[250];

        FamilyStepVisible: Boolean;
        ValuesStepVisible: Boolean;
        ReviewStepVisible: Boolean;
        FamilyStepCurrent: Boolean;
        ValuesStepCurrent: Boolean;
        ReviewStepCurrent: Boolean;
        BackVisible: Boolean;
        NextVisible: Boolean;
        FinishVisible: Boolean;

        FamilyRequiredErr: Label 'Виберіть сімейство продукту.';
        BlockedFamilyErr: Label 'Сімейство %1 заблоковане й не може використовуватися.';
        ConfigurationDraftMissingErr: Label 'Чернетку конфігурації не створено. Поверніться до вибору сімейства.';
        BaseItemRequiredErr: Label 'Для сімейства %1 конфігурація визначає варіант. Виберіть базовий товар із категорії %2.';
        FamilyCategoryRequiredErr: Label 'Для сімейства %1 не визначено категорію товару Business Central.';
        BaseItemBlockedErr: Label 'Базовий товар %1 заблокований.';
        BaseItemCategoryMismatchErr: Label 'Товар %1 належить до категорії %2, але потрібно вибрати товар категорії %3.';
        MandatoryParameterDeleteErr: Label 'Обов’язковий параметр %1 не можна видалити.';
        ParameterAlreadyAddedErr: Label 'Параметр %1 уже додано до цієї конфігурації.';
        InvalidDecimalValueErr: Label 'Значення «%1» не є коректним десятковим числом.';
        InvalidIntegerValueErr: Label 'Значення «%1» не є коректним цілим числом.';
        InvalidDateValueErr: Label 'Значення «%1» не є коректною датою.';
        UnknownValueFieldErr: Label 'Невідоме поле значення %1.';
}
