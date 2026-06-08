page 50100 "DDT OCR Setup"
{
    Caption = 'DDT OCR Setup';
    PageType = Card;
    SourceTable = "DDT OCR Setup";
    UsageCategory = Administration;
    ApplicationArea = All;
    DeleteAllowed = false;
    InsertAllowed = false;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';

                field(Enabled; Rec.Enabled)
                {
                    ApplicationArea = All;
                    ToolTip = 'Enable or disable the DDT OCR service.';
                }
                field("Azure DI Endpoint"; Rec."Azure DI Endpoint")
                {
                    ApplicationArea = All;
                    ToolTip = 'The full endpoint URL of your Azure Document Intelligence resource.';
                }
                field("API Key Display"; APIKeyDisplay)
                {
                    ApplicationArea = All;
                    Caption = 'API Key';
                    ToolTip = 'Enter your Azure Document Intelligence API key.';
                    ExtendedDatatype = Masked;

                    trigger OnValidate()
                    begin
                        Rec.SetAPIKey(APIKeyDisplay);
                        Rec.Modify();
                    end;
                }
                field("Model ID"; Rec."Model ID")
                {
                    ApplicationArea = All;
                    ToolTip = 'The Model ID to use.';
                }
                field("API Version"; Rec."API Version")
                {
                    ApplicationArea = All;
                    ToolTip = 'Azure Document Intelligence API version.';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(ShowCredentials)
            {
                Caption = 'Show Credentials';
                ApplicationArea = All;
                Image = ViewDetails;
                ToolTip = 'Display the current API Key and Endpoint URL so you can save them before republishing the extension.';

                trigger OnAction()
                var
                    APIKey: Text;
                    Endpoint: Text;
                    MessageText: Text;
                begin
                    APIKey := Rec.GetAPIKey();
                    Endpoint := Rec."Azure DI Endpoint";

                    if (APIKey = '') and (Endpoint = '') then
                        Error('No credentials are currently stored.');

                    MessageText :=
                        'Save these credentials before republishing the extension.' + NewLine() +
                        NewLine() +
                        'Endpoint URL:' + NewLine() +
                        Endpoint + NewLine() +
                        NewLine() +
                        'API Key:' + NewLine() +
                        APIKey;

                    Message(MessageText);
                end;
            }

            action(TestConnection)
            {
                Caption = 'Test Connection';
                ApplicationArea = All;
                Image = TestFile;
                ToolTip = 'Test the actual connection to Azure Document Intelligence.';

                trigger OnAction()
                var
                    DDTOCRManager: Codeunit "DDT OCR Manager";
                    Result: Text;
                begin
                    if Rec."Azure DI Endpoint" = '' then
                        Error('Please enter the Azure DI Endpoint URL first.');
                    if Rec.GetAPIKey() = '' then
                        Error('Please enter the API Key first.');

                    Result := DDTOCRManager.TestConnection(Rec);

                    if Result.StartsWith('OK') then
                        Message(Result)
                    else
                        Error(Result);
                end;
            }
        }
    }

    var
        APIKeyDisplay: Text;

    trigger OnOpenPage()
    begin
        if not Rec.Get('') then begin
            Rec.Init();
            Rec."Primary Key" := '';
            Rec.Insert();
        end;
        if not IsNullGuid(Rec."API Key Key") then
            APIKeyDisplay := '••••••••••••••••';
    end;

    local procedure NewLine(): Text
    begin
        exit('\' + 'n');
    end;
}