table 50100 "DDT OCR Setup"
{
    Caption = 'DDT OCR Setup';
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Primary Key"; Code[10])
        {
            Caption = 'Primary Key';
            DataClassification = SystemMetadata;
        }
        field(2; "Azure DI Endpoint"; Text[250])
        {
            Caption = 'Azure DI Endpoint URL';
            DataClassification = OrganizationIdentifiableInformation;
        }
        field(3; "API Key Key"; Guid)
        {
            Caption = 'API Key Reference';
            DataClassification = SystemMetadata;
        }
        field(4; "Model ID"; Text[100])
        {
            Caption = 'Model ID';
            DataClassification = SystemMetadata;
        }
        field(5; Enabled; Boolean)
        {
            Caption = 'Enabled';
            DataClassification = SystemMetadata;
        }
        field(6; "API Version"; Text[20])
        {
            Caption = 'API Version';
            DataClassification = SystemMetadata;
            InitValue = '2024-11-30';
        }
    }

    keys
    {
        key(PK; "Primary Key") { Clustered = true; }
    }

    // API Key is NEVER stored as plain text — always via Isolated Storage
    procedure SetAPIKey(APIKeyValue: Text)
    begin
        if IsNullGuid(Rec."API Key Key") then
            Rec."API Key Key" := CreateGuid();
        IsolatedStorage.Set(Rec."API Key Key", APIKeyValue, DataScope::Company);
    end;

    procedure GetAPIKey(): Text
    var
        APIKeyValue: Text;
    begin
        if IsNullGuid(Rec."API Key Key") then
            exit('');
        IsolatedStorage.Get(Rec."API Key Key", DataScope::Company, APIKeyValue);
        exit(APIKeyValue);
    end;

    procedure CheckEnabled()
    begin
        if not Rec.Enabled then
            Error('DDT OCR Service is not enabled. Please configure it in DDT OCR Setup.');
    end;

    procedure GetSetup(): Record "DDT OCR Setup"
    var
        DDTOCRSetup: Record "DDT OCR Setup";
    begin
        if not DDTOCRSetup.Get('') then begin
            DDTOCRSetup.Init();
            DDTOCRSetup."Primary Key" := '';
            DDTOCRSetup.Insert();
        end;
        exit(DDTOCRSetup);
    end;
}