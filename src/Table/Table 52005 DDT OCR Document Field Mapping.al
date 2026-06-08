table 52005 "DDT OCR Field Mapping"
{
    Caption = 'DDT OCR Field Mapping';
    DataClassification = CustomerContent;
    LookupPageId = "DDT OCR Field Mapping Setup";
    DrillDownPageId = "DDT OCR Field Mapping Setup";

    fields
    {
        field(1; "Vendor No."; Code[20])
        {
            Caption = 'Vendor No.';
            DataClassification = CustomerContent;
            TableRelation = Vendor;
        }
        field(2; "Document Type"; Enum "DDT OCR Document Type")
        {
            Caption = 'Document Type';
            DataClassification = CustomerContent;
            NotBlank = true;
        }
        field(3; "Field Name"; Enum "DDT OCR Field Name")
        {
            Caption = 'Field Name';
            DataClassification = CustomerContent;
            NotBlank = true;
        }
        field(4; "OCR Name"; Text[100])
        {
            Caption = 'OCR Name';
            DataClassification = CustomerContent;
            NotBlank = true;
            ToolTip = 'The exact label as it appears on this vendor''s document (e.g. "Numero DDT", "Nr.", "Documento NO").';
        }
        field(5; "Enabled"; Boolean)
        {
            Caption = 'Enabled';
            DataClassification = CustomerContent;
            InitValue = true;
        }

        field(32; "Global"; Boolean)
        {
            CaptionML = ENU = 'Global (all vendors)', ITA = 'Globale (tutti i fornitori)';
            DataClassification = CustomerContent;
            ToolTip = 'If enabled, this label applies to all vendors, not just the selected one.';
        }
    }

    keys
    {
        key(PK; "Vendor No.", "Document Type", "Field Name", "OCR Name")
        {
            Clustered = true;  // exactly as before — no changes
        }
    }

    // Returns all OCR label names registered for a given vendor + field
    procedure GetOCRNames(VendorNo: Code[20]; DocType: Enum "DDT OCR Document Type"; FieldName: Enum "DDT OCR Field Name"; var Labels: List of [Text])
    var
        Mapping: Record "DDT OCR Field Mapping";
    begin
        // Vendor-specific labels first
        Mapping.SetRange("Vendor No.", VendorNo);
        Mapping.SetRange("Document Type", DocType);
        Mapping.SetRange("Field Name", FieldName);
        Mapping.SetRange(Enabled, true);
        if Mapping.FindSet() then
            repeat
                if not Labels.Contains(Mapping."OCR Name") then
                    Labels.Add(Mapping."OCR Name");
            until Mapping.Next() = 0;

        // Global labels — stored under '*'
        Mapping.Reset();
        Mapping.SetRange("Vendor No.", '*');
        Mapping.SetRange("Document Type", DocType);
        Mapping.SetRange("Field Name", FieldName);
        Mapping.SetRange(Enabled, true);
        if Mapping.FindSet() then
            repeat
                if not Labels.Contains(Mapping."OCR Name") then
                    Labels.Add(Mapping."OCR Name");
            until Mapping.Next() = 0;
    end;

    // Quick lookup: does ANY mapping exist for this vendor+field?
    procedure HasMapping(VendorNo: Code[20]; DocType: Enum "DDT OCR Document Type"; FieldName: Enum "DDT OCR Field Name"): Boolean
    var
        Mapping: Record "DDT OCR Field Mapping";
    begin
        Mapping.SetRange("Vendor No.", VendorNo);
        Mapping.SetRange("Document Type", DocType);
        Mapping.SetRange("Field Name", FieldName);
        Mapping.SetRange(Enabled, true);
        exit(not Mapping.IsEmpty());
    end;
}