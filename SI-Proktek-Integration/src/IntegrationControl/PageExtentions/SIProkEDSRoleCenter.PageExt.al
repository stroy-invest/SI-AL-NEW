pageextension 57284 "SI Prok EDS Role Center Ext"
    extends "SI EDS Admin Role Center"
{
    actions
    {
        addafter(SetupWizardTop)
        {
            group(ProktekFactLogs)
            {
                Caption = 'Журнали фактів Proktek';

                action(ProktekFactArchive)
                {
                    ApplicationArea = All;
                    Caption = 'Архів виробничих фактів';
                    RunObject = page "SI Prok Raw API Responses";
                }

                action(ProktekTechnicalLog)
                {
                    ApplicationArea = All;
                    Caption = 'Технічний журнал';
                    RunObject = page "SI Prok Technical API Logs";
                }

                action(ProktekMaterialConfigArchive)
                {
                    ApplicationArea = All;
                    Caption = 'Архів конфігурацій матеріалів';
                    RunObject = page "SI Prok Material Config Arch.";
                }

                action(ProktekFactHierarchy)
                {
                    ApplicationArea = All;
                    Caption = 'Факти по заявках (дерево)';
                    RunObject = page "SI Prok Fact Hierarchy";
                }
            }
        }
    }
}
