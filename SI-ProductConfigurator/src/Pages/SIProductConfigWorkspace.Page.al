page 53045 "SI Product Config Workspace"
{
    PageType = Card;
    ApplicationArea = All;
    UsageCategory = Administration;
    Caption = 'Конфігурації продуктів';
    Editable = false;

    layout
    {
        area(Content)
        {
            usercontrol(Workspace; "SI Config Workspace")
            {
                ApplicationArea = All;
                trigger ControlReady()
                begin
                    TreeReady := true;
                    RefreshConfigurationTree();
                end;

                trigger RefreshRequested()
                var
                    TreeJson: Text;
                begin
                    if not TreeReady then
                        exit;
                    TreeJson := GetTreeJson();
                    if TreeJson = LastTreeJson then
                        exit;
                    LastTreeJson := TreeJson;
                    CurrPage.Workspace.RenderTree(TreeJson);
                end;

                trigger NodeSelected(ConfigurationNo: Code[20]; RequestId: Integer)
                begin
                    SelectedConfigurationNo := ConfigurationNo;
                    UpdatePageState();
                    CurrPage.Update(false);
                    RenderDetails(SelectedConfigurationNo, RequestId);
                end;
                trigger NodeOpen(ConfigurationNo: Code[20])
                var
                    Config: Record "SI Product Config.";
                begin
                    if Config.Get(ConfigurationNo) then begin
                        Page.RunModal(Page::"SI Product Config. Card", Config);
                        RefreshConfigurationTree();
                    end;
                end;

                trigger NodeCommand(CommandName: Text; ConfigurationNo: Code[20])
                var
                    Config: Record "SI Product Config.";
                    ERPProjectionMgt: Codeunit "SI ERP Projection Mgt.";
                begin
                    if not Config.Get(ConfigurationNo) then
                        exit;
                    case CommandName of
                        'view': ERPProjectionMgt.OpenPreview(ConfigurationNo);
                        'delete':
                            begin
                                if not ERPProjectionMgt.CanDeleteProjection(ConfigurationNo) then
                                    exit;
                                if not ERPProjectionMgt.DeleteProjection(ConfigurationNo) then
                                    exit;
                            end;
                        else
                            exit;
                    end;
                    RefreshConfigurationTree();
                end;

                trigger ProjectionOpen(ConfigurationNo: Code[20]; Target: Text)
                var
                    Projection: Record "SI Config. ERP Projection";
                    Item: Record Item;
                    ItemVariant: Record "Item Variant";
                begin
                    if not Projection.Get(ConfigurationNo) then
                        exit;
                    case Target of
                        'item':
                            if Item.Get(Projection."Item No.") then
                                Page.Run(Page::"Item Card", Item);
                        'variant':
                            if ItemVariant.Get(Projection."Item No.", Projection."Variant Code") then begin
                                ItemVariant.SetRange("Item No.", Projection."Item No.");
                                ItemVariant.SetRange(Code, Projection."Variant Code");
                                Page.Run(Page::"Item Variants", ItemVariant);
                            end;
                    end;
                end;
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(CreateWithWizard)
            {
                ApplicationArea = All;
                Caption = 'Створити через майстер';
                Image = NewDocument;
                ToolTip = 'Відкриває покроковий майстер створення конкретної конфігурації продукту.';

                trigger OnAction()
                begin
                    Page.Run(Page::"SI Product Wizard V2");
                end;
            }
            group(View)
            {
                Caption = 'Подання';

                action(OpenListView)
                {
                    ApplicationArea = All;
                    Caption = 'Список';
                    ToolTip = 'Відкриває конфігурації продуктів у звичайному списковому поданні.';
                    Image = List;

                    trigger OnAction()
                    begin
                        Page.Run(Page::"SI Product Configs List");
                    end;
                }
            }

            action(ToggleDetails)
            {
                ApplicationArea = All;
                Caption = 'Показати/сховати деталі';
                Image = View;
                trigger OnAction()
                begin
                    if TreeReady then
                        CurrPage.Workspace.ToggleDetails();
                end;
            }

            group(Tree)
            {
                Caption = 'Дерево';

                action(ExpandAll)
                {
                    ApplicationArea = All;
                    Caption = 'Розгорнути все';
                    ToolTip = 'Розгортає всі рівні ієрархії конфігурацій продуктів.';
                    Image = ExpandAll;

                    trigger OnAction()
                    begin
                        if TreeReady then
                            CurrPage.Workspace.ExpandAll();
                    end;
                }

                action(CollapseAll)
                {
                    ApplicationArea = All;
                    Caption = 'Згорнути все';
                    ToolTip = 'Згортає всі рівні ієрархії конфігурацій продуктів.';
                    Image = CollapseAll;

                    trigger OnAction()
                    begin
                        if TreeReady then
                            CurrPage.Workspace.CollapseAll();
                    end;
                }
            }

            group(ERP)
            {
                Caption = 'ERP';

                action(CreateERPProjection)
                {
                    ApplicationArea = All;
                    Caption = 'Створити проєкцію';
                    ToolTip = 'Формує, перевіряє та зберігає ERP-проєкцію для поточної конфігурації без створення товару або варіанта.';
                    Image = NewDocument;
                    Enabled = CreateProjectionAllowed;

                    trigger OnAction()
                    var
                        ERPProjectionMgt: Codeunit "SI ERP Projection Mgt.";
                    begin
                        if not ConfigurationSelected or ERPProjectionMgt.HasProjection(SelectedConfigurationNo) then
                            exit;
                        ERPProjectionMgt.CreateProjection(SelectedConfigurationNo);
                        RefreshConfigurationTree();
                    end;
                }

                action(DeleteERPProjection)
                {
                    ApplicationArea = All;
                    Caption = 'Видалити проєкцію';
                    ToolTip = 'Примусово видаляє нематеріалізовану ERP-проєкцію поточної конфігурації. Матеріалізовані проєкції видаляти заборонено.';
                    Image = Delete;
                    Enabled = DeleteProjectionAllowed;
                    AccessByPermission = tabledata "SI Config. ERP Projection" = D;

                    trigger OnAction()
                    var
                        ERPProjectionMgt: Codeunit "SI ERP Projection Mgt.";
                    begin
                        if not ConfigurationSelected or not ERPProjectionMgt.CanDeleteProjection(SelectedConfigurationNo) then
                            exit;
                        if ERPProjectionMgt.DeleteProjection(SelectedConfigurationNo) then begin
                            RefreshConfigurationTree();
                        end;
                    end;
                }

                action(ViewERPProjection)
                {
                    ApplicationArea = All;
                    Caption = 'Перегляд ERP-проєкції';
                    ToolTip = 'Формує та відкриває попередній перегляд ERP-проєкції для поточної конфігурації.';
                    Image = View;
                    Enabled = ConfigurationSelected;

                    trigger OnAction()
                    var
                        ERPProjectionMgt: Codeunit "SI ERP Projection Mgt.";
                    begin
                        if not ConfigurationSelected then
                            exit;
                        ERPProjectionMgt.OpenPreview(SelectedConfigurationNo);
                        RefreshConfigurationTree();
                    end;
                }

                action(MaterializeERPProjection)
                {
                    ApplicationArea = All;
                    Caption = 'Матеріалізувати ERP-проєкцію';
                    ToolTip = 'Повторно формує, перевіряє та матеріалізує ERP-проєкцію у стандартні товар і варіант Business Central.';
                    Image = Process;
                    Enabled = ConfigurationSelected;

                    trigger OnAction()
                    var
                        ERPProjectionMgt: Codeunit "SI ERP Projection Mgt.";
                    begin
                        if not ConfigurationSelected then
                            exit;
                        ERPProjectionMgt.Materialize(SelectedConfigurationNo);
                        RefreshConfigurationTree();
                    end;
                }
            }
        }

        area(Promoted)
        {
            actionref(CreateWithWizardPromoted; CreateWithWizard) { }
            group(View_Process)
            {
                Caption = 'Подання';

                actionref(OpenListView_Promoted; OpenListView)
                {
                }
                actionref(ToggleDetails_Promoted; ToggleDetails)
                {
                }
            }

            group(Tree_Process)
            {
                Caption = 'Дерево';

                actionref(ExpandAll_Promoted; ExpandAll)
                {
                }

                actionref(CollapseAll_Promoted; CollapseAll)
                {
                }
            }

            group(Category_Process)
            {
                Caption = 'Процес';

                actionref(CreateERPProjection_Promoted; CreateERPProjection)
                {
                }

                actionref(DeleteERPProjection_Promoted; DeleteERPProjection)
                {
                }

                actionref(ViewERPProjection_Promoted; ViewERPProjection)
                {
                }

                actionref(MaterializeERPProjection_Promoted; MaterializeERPProjection)
                {
                }
            }
        }
    }

    procedure RefreshConfigurationTree()
    begin
        UpdatePageState();
        CurrPage.Update(false);
        if TreeReady then begin
            LastTreeJson := GetTreeJson();
            CurrPage.Workspace.RenderTree(LastTreeJson);
        end;
    end;

    local procedure UpdatePageState()
    var
        Config: Record "SI Product Config.";
        ERPProjectionMgt: Codeunit "SI ERP Projection Mgt.";
    begin
        ConfigurationSelected := (SelectedConfigurationNo <> '') and Config.Get(SelectedConfigurationNo);
        if not ConfigurationSelected then
            Clear(SelectedConfigurationNo);
        CreateProjectionAllowed := false;
        DeleteProjectionAllowed := false;
        if ConfigurationSelected then begin
            CreateProjectionAllowed := not ERPProjectionMgt.HasProjection(SelectedConfigurationNo);
            DeleteProjectionAllowed := ERPProjectionMgt.CanDeleteProjection(SelectedConfigurationNo);
        end;
    end;

    local procedure RenderDetails(ConfigurationNo: Code[20]; RequestId: Integer)
    var
        Config: Record "SI Product Config.";
        ConfigValue: Record "SI Product Config. Value";
        Parameter: Record "SI Product Parameter";
        Projection: Record "SI Config. ERP Projection";
        Data: JsonObject;
        Sections: JsonArray;
        Rows: JsonArray;
        CaptionText: Text;
        UnitText: Text;
        Payload: Text;
    begin
        Data.Add('configNo', ConfigurationNo);
        Data.Add('requestId', RequestId);
        if (ConfigurationNo <> '') and Config.Get(ConfigurationNo) then begin
            Data.Add('title', Config.Description);
            AddDetailRow(Rows, 'Код', Config."No.", '');
            AddDetailRow(Rows, 'Сімейство', Config."Family Code", '');
            if Config."Base Item No." = '' then
                AddDetailRow(Rows, 'Тип', 'Товар', '')
            else
                AddDetailRow(Rows, 'Тип', 'Варіант', '');
            AddDetailRow(Rows, 'Статус', Format(Config.Status), '');
            AddDetailRow(Rows, 'Заблоковано', Format(Config.Blocked), '');
            AddDetailRow(Rows, 'Результат перевірки', Config."Validation Message", '');
            AddDetailSection(Sections, Rows, 'Загальна інформація');
            ConfigValue.SetCurrentKey("Configuration No.", "Parameter Order", "Parameter Code");
            ConfigValue.SetRange("Configuration No.", Config."No.");
            if ConfigValue.FindSet() then
                repeat
                    CaptionText := ConfigValue."Parameter Code";
                    UnitText := '';
                    if Parameter.Get(ConfigValue."Parameter Code") then begin
                        if Parameter.Description <> '' then
                            CaptionText := Parameter.Description;
                        UnitText := Parameter."Unit of Measure Code";
                    end;
                    AddDetailRow(Rows, CaptionText, ConfigValue."Display Value", UnitText);
                until ConfigValue.Next() = 0;
            AddDetailSection(Sections, Rows, 'Параметри конфігурації');
            AddDetailRow(Rows, 'Готовність', GetProjectionReadinessStatus(Config."No."), '');
            if Projection.Get(Config."No.") then begin
                Projection.CalcFields("Item Description", "Variant Description");
                AddDetailRow(Rows, 'Статус', Format(Projection.Status), '');
                AddDetailRow(Rows, 'Код товару', Projection."Item No.", '');
                Data.Add('itemNo', Projection."Item No.");
                Data.Add('variantCode', Projection."Variant Code");
                AddDetailRow(Rows, 'Товар', Projection."Item Description", '');
                AddDetailRow(Rows, 'Код варіанта', Projection."Variant Code", '');
                AddDetailRow(Rows, 'Варіант', Projection."Variant Description", '');
                AddDetailRow(Rows, 'Базова одиниця вимірювання', Projection."Base UoM Code", '');
                AddDetailRow(Rows, 'Остання помилка', Projection."Last Error", '');
            end else
                AddDetailRow(Rows, 'Проєкція', 'Не створено', '');
            AddDetailSection(Sections, Rows, 'ERP-проєкція');
            AddDetailRow(Rows, 'Створено', FormatDateTime(Config.SystemCreatedAt), '');
            AddDetailRow(Rows, 'Змінено', FormatDateTime(Config.SystemModifiedAt), '');
            AddDetailSection(Sections, Rows, 'Системна інформація');
        end;
        Data.Add('sections', Sections);
        Data.WriteTo(Payload);
        CurrPage.Workspace.RenderDetails(Payload);
    end;

    local procedure AddDetailRow(var Rows: JsonArray; CaptionText: Text; ValueText: Text; UnitText: Text)
    var
        Row: JsonObject;
    begin
        Row.Add('caption', CaptionText);
        Row.Add('value', ValueText);
        Row.Add('unit', UnitText);
        Rows.Add(Row);
    end;

    local procedure AddDetailSection(var Sections: JsonArray; var Rows: JsonArray; CaptionText: Text)
    var
        Section: JsonObject;
    begin
        Section.Add('caption', CaptionText);
        Section.Add('rows', Rows);
        Sections.Add(Section);
        Clear(Rows);
    end;

    local procedure GetTreeJson(): Text
    var
        ProductFamily: Record "SI Product Family";
        JsonText: Text;
        IsFirst: Boolean;
    begin
        JsonText := '[';
        IsFirst := true;
        ProductFamily.SetCurrentKey(Code);
        if ProductFamily.FindSet() then
            repeat
                if HasFamilyConfigurations(ProductFamily.Code) then begin
                    if not IsFirst then
                        JsonText += ',';
                    JsonText += BuildFamilyNodeJson(ProductFamily);
                    IsFirst := false;
                end;
            until ProductFamily.Next() = 0;
        JsonText += ']';
        exit(JsonText);
    end;

    local procedure HasFamilyConfigurations(FamilyCode: Code[30]): Boolean
    var
        ProductConfig: Record "SI Product Config.";
    begin
        ProductConfig.SetRange("Family Code", FamilyCode);
        exit(not ProductConfig.IsEmpty());
    end;

    local procedure BuildFamilyNodeJson(ProductFamily: Record "SI Product Family"): Text
    var
        NodeName: Text;
    begin
        NodeName := ProductFamily.Description;
        if NodeName = '' then
            NodeName := ProductFamily.Code;
        exit('{"type":"family","configNo":"","name":"' + JsonEscape(ProductFamily.Code + ' — ' + NodeName) + '","children":' + BuildItemConfigurationsJson(ProductFamily.Code) + '}');
    end;

    local procedure BuildItemConfigurationsJson(FamilyCode: Code[30]): Text
    var
        ProductConfig: Record "SI Product Config.";
        JsonText: Text;
        IsFirst: Boolean;
    begin
        JsonText := '[';
        IsFirst := true;
        ProductConfig.SetCurrentKey("Family Code", Status, "No.");
        ProductConfig.SetRange("Family Code", FamilyCode);
        ProductConfig.SetRange("Base Item No.", '');
        if ProductConfig.FindSet() then
            repeat
                if not IsFirst then
                    JsonText += ',';
                JsonText += BuildConfigurationNodeJson(ProductConfig, 'item', BuildVariantConfigurationsJson(ProductConfig));
                IsFirst := false;
            until ProductConfig.Next() = 0;
        JsonText += ']';
        exit(JsonText);
    end;

    local procedure BuildVariantConfigurationsJson(ItemConfig: Record "SI Product Config."): Text
    var
        VariantConfig: Record "SI Product Config.";
        ItemNo: Code[20];
        JsonText: Text;
        IsFirst: Boolean;
    begin
        ItemNo := GetConfigurationItemNo(ItemConfig."No.");
        JsonText := '[';
        IsFirst := true;
        if ItemNo <> '' then begin
            VariantConfig.SetCurrentKey("Family Code", Status, "No.");
            VariantConfig.SetRange("Family Code", ItemConfig."Family Code");
            VariantConfig.SetRange("Base Item No.", ItemNo);
            if VariantConfig.FindSet() then
                repeat
                    if not IsFirst then
                        JsonText += ',';
                    JsonText += BuildConfigurationNodeJson(VariantConfig, 'variant', '[]');
                    IsFirst := false;
                until VariantConfig.Next() = 0;
        end;
        JsonText += ']';
        exit(JsonText);
    end;

    local procedure GetConfigurationItemNo(ConfigurationNo: Code[20]): Code[20]
    var
        ConfigProjection: Record "SI Config. ERP Projection";
    begin
        if ConfigProjection.Get(ConfigurationNo) then
            exit(ConfigProjection."Item No.");
        exit('');
    end;

    local procedure BuildConfigurationNodeJson(ProductConfig: Record "SI Product Config."; NodeType: Text; ChildrenJson: Text): Text
    var
        ERPProjectionMgt: Codeunit "SI ERP Projection Mgt.";
    begin
        exit(
            '{"type":"' + NodeType +
            '","configNo":"' + JsonEscape(ProductConfig."No.") +
            '","name":"' + JsonEscape(ProductConfig.Description) +
            '","status":"' + JsonEscape(Format(ProductConfig.Status)) +
            '","readinessStatus":"' + JsonEscape(GetProjectionReadinessStatus(ProductConfig."No.")) +
            '","canDeleteProjection":' + BooleanToJson(ERPProjectionMgt.CanDeleteProjection(ProductConfig."No.")) +
            ',"createdAt":"' + JsonEscape(FormatDateTime(ProductConfig.SystemCreatedAt)) +
            '","modifiedAt":"' + JsonEscape(FormatDateTime(ProductConfig.SystemModifiedAt)) +
            '","children":' + ChildrenJson + '}');
    end;

    local procedure GetProjectionReadinessStatus(ConfigurationNo: Code[20]): Text
    var
        ERPProjectionMgt: Codeunit "SI ERP Projection Mgt.";
    begin
        exit(ERPProjectionMgt.GetProjectionLifecycleStatus(ConfigurationNo));
    end;

    local procedure BooleanToJson(Value: Boolean): Text
    begin
        if Value then
            exit('true');
        exit('false');
    end;

    local procedure FormatDateTime(Value: DateTime): Text
    begin
        if Value = 0DT then
            exit('');
        exit(Format(Value, 0, '<Day,2>.<Month,2>.<Year4> <Hours24,2>:<Minutes,2>'));
    end;

    local procedure JsonEscape(Value: Text): Text
    begin
        Value := Value.Replace('\', '\\');
        Value := Value.Replace('"', '\"');
        Value := Value.Replace('/', '\/');
        Value := Value.Replace('<', '\u003C');
        Value := Value.Replace('>', '\u003E');
        Value := Value.Replace('&', '\u0026');
        exit(Value);
    end;

    var
        TreeReady: Boolean;
        LastTreeJson: Text;
        SelectedConfigurationNo: Code[20];
        ConfigurationSelected: Boolean;
        CreateProjectionAllowed: Boolean;
        DeleteProjectionAllowed: Boolean;
}
