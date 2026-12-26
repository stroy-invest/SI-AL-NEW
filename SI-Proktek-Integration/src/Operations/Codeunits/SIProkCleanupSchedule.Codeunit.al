codeunit 57282 "SI Prok Cleanup Schedule"
{
    Permissions = tabledata "Job Queue Entry" = RIMD;

    procedure Apply(ConnectionCode: Code[50])
    var
        Setup: Record "SI Prok Operations Setup";
        Job: Record "Job Queue Entry";
        IntervalMinutes: Integer;
    begin
        Setup.Get(ConnectionCode);
        // Disabled setup is respected by the runner even if an entry exists.
        if not Setup."Technical Cleanup Enabled" then
            exit;
        if Setup."Cleanup Interval Hours" < 1 then
            Error('Інтервал очищення технічного журналу має бути не менше однієї години.');
        IntervalMinutes := Setup."Cleanup Interval Hours" * 60;
        Job.SetRange("Object Type to Run", Job."Object Type to Run"::Codeunit);
        Job.SetRange("Object ID to Run", Codeunit::"SI Prok Log Cleanup Job");
        Job.SetRange("Parameter String", ConnectionCode);
        if Job.FindFirst() then begin
            if Job.Next() <> 0 then
                Error('Для профілю %1 знайдено декілька Job Queue очищення. Усуньте дублікати.', ConnectionCode);
            Job.FindFirst();
            if Job."No. of Minutes between Runs" = IntervalMinutes then
                exit;
            if Job.Status <> Job.Status::"On Hold" then
                Error('Для зміни інтервалу переведіть Job Queue %1 у стан On Hold, застосуйте налаштування та відновіть чергу.', Job.ID);
            Job.Validate("No. of Minutes between Runs", IntervalMinutes);
            Job.Modify(true);
            exit;
        end;
        // Reset filters before inserting the independent scheduled entry.
        Job.Reset();
        Job.Init();
        Job."Object Type to Run" := Job."Object Type to Run"::Codeunit;
        Job."Object ID to Run" := Codeunit::"SI Prok Log Cleanup Job";
        Job."Parameter String" := ConnectionCode;
        Job.Description := CopyStr(StrSubstNo('SI Proktek Log Cleanup / %1', ConnectionCode), 1, MaxStrLen(Job.Description));
        Job."Recurring Job" := true;
        Job.Validate("No. of Minutes between Runs", IntervalMinutes);
        Job."Run on Mondays" := true;
        Job."Run on Tuesdays" := true;
        Job."Run on Wednesdays" := true;
        Job."Run on Thursdays" := true;
        Job."Run on Fridays" := true;
        Job."Run on Saturdays" := true;
        Job."Run on Sundays" := true;
        Job."Maximum No. of Attempts to Run" := 1;
        if not Codeunit.Run(Codeunit::"Job Queue - Enqueue", Job) then
            Error('Не вдалося створити Job Queue очищення для %1: %2', ConnectionCode, GetLastErrorText());
    end;
}
