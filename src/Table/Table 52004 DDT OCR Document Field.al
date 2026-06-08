table 52004 "DDT OCR Document Field"
{
    Caption = 'DDT OCR Document Field';
    DataClassification = CustomerContent;
    LookupPageId = "DDT OCR Document Field Setup";
    DrillDownPageId = "DDT OCR Document Field Setup";

    fields
    {
        field(1; "Document Type"; Enum "DDT OCR Document Type")
        {
            Caption = 'Document Type';
            DataClassification = CustomerContent;
            NotBlank = true;
        }
        field(2; "Position"; Enum "DDT OCR Field Position")
        {
            Caption = 'Position';
            DataClassification = CustomerContent;
            NotBlank = true;
        }
        field(3; "Field Name"; Enum "DDT OCR Field Name")
        {
            Caption = 'Field Name';
            DataClassification = CustomerContent;
            NotBlank = true;
        }
        field(4; "Mandatory"; Boolean)
        {
            Caption = 'Mandatory';
            DataClassification = CustomerContent;
        }
        field(5; "Enabled"; Boolean)
        {
            Caption = 'Enabled';
            DataClassification = CustomerContent;
            InitValue = true;
        }
    }

    keys
    {
        key(PK; "Document Type", "Position", "Field Name")
        {
            Clustered = true;
        }
    }

    procedure InsertDefaults()
    begin
        // DDT Header fields
        InsertIfNotExists("DDT OCR Document Type"::DDT, "DDT OCR Field Position"::Header, "DDT OCR Field Name"::"Vendor Shipment No.", true, true);
        InsertIfNotExists("DDT OCR Document Type"::DDT, "DDT OCR Field Position"::Header, "DDT OCR Field Name"::"Posting Date", true, true);
        InsertIfNotExists("DDT OCR Document Type"::DDT, "DDT OCR Field Position"::Header, "DDT OCR Field Name"::"Vendor Name", false, true);
        // DDT Body fields
        InsertIfNotExists("DDT OCR Document Type"::DDT, "DDT OCR Field Position"::Body, "DDT OCR Field Name"::"No.", true, true);
        InsertIfNotExists("DDT OCR Document Type"::DDT, "DDT OCR Field Position"::Body, "DDT OCR Field Name"::Quantity, true, true);
        InsertIfNotExists("DDT OCR Document Type"::DDT, "DDT OCR Field Position"::Body, "DDT OCR Field Name"::Description, false, true);
        InsertIfNotExists("DDT OCR Document Type"::DDT, "DDT OCR Field Position"::Body, "DDT OCR Field Name"::"Unit of Measure", false, true);
    end;

    local procedure InsertIfNotExists(DocType: Enum "DDT OCR Document Type"; Pos: Enum "DDT OCR Field Position"; FieldName: Enum "DDT OCR Field Name"; IsMandatory: Boolean; IsEnabled: Boolean)
    var
        OCRField: Record "DDT OCR Document Field";
    begin
        if OCRField.Get(DocType, Pos, FieldName) then
            exit;
        OCRField.Init();
        OCRField."Document Type" := DocType;
        OCRField.Position := Pos;
        OCRField."Field Name" := FieldName;
        OCRField.Mandatory := IsMandatory;
        OCRField.Enabled := IsEnabled;
        OCRField.Insert();
    end;
}