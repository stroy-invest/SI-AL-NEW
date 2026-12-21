controladdin "SI Config Wizard V2"
{
    RequestedHeight = 650;
    RequestedWidth = 900;
    MinimumHeight = 300;
    MinimumWidth = 360;
    VerticalStretch = true;
    VerticalShrink = true;
    HorizontalStretch = true;
    Scripts = 'src/ControlAddIns/SIConfigWizardV2.js';
    StartupScript = 'src/ControlAddIns/SIConfigWizardV2Startup.js';
    event ControlReady();
    event FamilyLookupRequested();
    event BaseLookupRequested();
    event ClearBaseRequested();
    event ParameterLookupRequested();
    event ControlledValueLookupRequested(ParameterCode: Text);
    event ReferenceValueLookupRequested(ParameterCode: Text);
    event ValueChanged(ParameterCode: Text; ValueField: Text; NewValue: Text);
    event DeleteRowRequested(ParameterCode: Text);
    event NamingOptionChanged(OptionName: Text; Enabled: Boolean);
    event NextRequested();
    event BackRequested();
    event FinishRequested();
    event CancelRequested();
    procedure RenderState(Data: Text);
}
