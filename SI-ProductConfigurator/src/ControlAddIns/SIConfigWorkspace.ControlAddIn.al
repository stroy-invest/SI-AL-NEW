controladdin "SI Config Workspace"
{
    RequestedHeight = 650;
    RequestedWidth = 900;
    MinimumHeight = 300;
    MinimumWidth = 360;
    VerticalStretch = true;
    VerticalShrink = true;
    HorizontalStretch = true;
    Scripts = 'src/ControlAddIns/SIConfigWorkspace.js';
    StartupScript = 'src/ControlAddIns/SIConfigWorkspaceStartup.js';
    event ControlReady();
    event RefreshRequested();
    event NodeSelected(ConfigurationNo: Code[20]; RequestId: Integer);
    event NodeOpen(ConfigurationNo: Code[20]);
    event ProjectionOpen(ConfigurationNo: Code[20]; Target: Text);
    event NodeCommand(CommandName: Text; ConfigurationNo: Code[20]);
    procedure ToggleDetails();
    procedure ExpandAll();
    procedure CollapseAll();
    procedure RenderDetails(DetailsJson: Text);
    procedure RenderTree(TreeJson: Text);
}
