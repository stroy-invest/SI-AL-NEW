controladdin "SI Product Config Tree"
{
    RequestedHeight = 620;
    RequestedWidth = 1100;
    MinimumHeight = 300;
    MinimumWidth = 360;
    VerticalStretch = true;
    VerticalShrink = true;
    HorizontalStretch = true;

    Scripts = 'src/ControlAddIns/SIProductConfigTree.js';
    StartupScript = 'src/ControlAddIns/SIProductConfigTreeStartup.js';

    event ControlReady();
    event NodeSelected(NodeType: Text; ConfigurationNo: Text);
    event NodeOpen(ConfigurationNo: Text);
    event NodeCommand(CommandName: Text; ConfigurationNo: Text);

    procedure RenderTree(TreeJson: Text);
    procedure RenderDetails(DetailsJson: Text);
    procedure ToggleDetails();
    procedure ExpandAll();
    procedure CollapseAll();
}
