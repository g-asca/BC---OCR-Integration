table 52006 "DDT OCR Import Buffer"
{
    Caption = 'DDT OCR Import Buffer';
    DataClassification = CustomerContent;
    LookupPageId = "DDT OCR Import Buffer";
    DrillDownPageId = "DDT OCR Import Buffer";

    fields
    {
        field(1; "DDT Entry No."; Integer)
        {
            Caption = 'DDT Entry No.';
            DataClassification = CustomerContent;
            TableRelation = "DDT Document Header"."Entry No.";
            NotBlank = true;
        }
        field(2; "Line No."; Integer)
        {
            Caption = 'Line No.';
            DataClassification = CustomerContent;
        }
        field(3; "Field Name"; Enum "DDT OCR Field Name")
        {
            Caption = 'Field Name';
            DataClassification = CustomerContent;
        }
        field(4; "Position"; Enum "DDT OCR Field Position")
        {
            Caption = 'Position';
            DataClassification = CustomerContent;
        }
        field(5; "OCR Field Value"; Text[250])
        {
            Caption = 'OCR Field Value';
            DataClassification = CustomerContent;
            ToolTip = 'The raw value extracted from the document by Azure DI.';
        }
        field(6; "Status"; Enum "DDT OCR Buffer Status")
        {
            Caption = 'Status';
            DataClassification = CustomerContent;
        }
        field(7; "Error Message"; Text[250])
        {
            Caption = 'Error Message';
            DataClassification = CustomerContent;
        }
        field(8; "Validated Value"; Text[250])
        {
            Caption = 'Validated Value';
            DataClassification = CustomerContent;
            ToolTip = 'The value after validation and formatting, ready to be committed to the BC record.';
        }
        field(9; "Manually Overridden"; Boolean)
        {
            Caption = 'Manually Overridden';
            DataClassification = CustomerContent;
            ToolTip = 'Set to true if the user manually corrected the OCR value before committing.';
        }
    }

    keys
    {
        key(PK; "DDT Entry No.", "Line No.", "Field Name")
        {
            Clustered = true;
        }
        key(StatusKey; "DDT Entry No.", "Status") { }
    }

    // Returns true if ALL header fields for this entry are OK
    procedure AllHeaderFieldsOK(DDTEntryNo: Integer): Boolean
    var
        Buffer: Record "DDT OCR Import Buffer";
    begin
        Buffer.SetRange("DDT Entry No.", DDTEntryNo);
        Buffer.SetRange(Position, "DDT OCR Field Position"::Header);
        Buffer.SetRange(Status, "DDT OCR Buffer Status"::Error);
        exit(Buffer.IsEmpty());
    end;

    // Returns true if ALL body fields for a specific line are OK
    procedure AllLineFieldsOK(DDTEntryNo: Integer; LineNo: Integer): Boolean
    var
        Buffer: Record "DDT OCR Import Buffer";
    begin
        Buffer.SetRange("DDT Entry No.", DDTEntryNo);
        Buffer.SetRange("Line No.", LineNo);
        Buffer.SetRange(Position, "DDT OCR Field Position"::Body);
        Buffer.SetRange(Status, "DDT OCR Buffer Status"::Error);
        exit(Buffer.IsEmpty());
    end;

    // Clears the buffer for a given entry so it can be re-extracted
    procedure ClearBuffer(DDTEntryNo: Integer)
    var
        Buffer: Record "DDT OCR Import Buffer";
    begin
        Buffer.SetRange("DDT Entry No.", DDTEntryNo);
        Buffer.DeleteAll();
    end;
}