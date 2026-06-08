table 52002 "DDT Document Line"
{
    Caption = 'DDT Document Line';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "DDT Entry No."; Integer)
        {
            Caption = 'DDT Entry No.';
            DataClassification = SystemMetadata;
            TableRelation = "DDT Document Header"."Entry No.";
        }
        field(2; "Line No."; Integer)
        {
            Caption = 'Line No.';
            DataClassification = SystemMetadata;
            AutoIncrement = true;
        }

        // --- Extracted from bolla ---
        field(10; "Supplier Item No."; Code[50])
        {
            Caption = 'Supplier Item No.';
            DataClassification = CustomerContent;
            ToolTip = 'Item number as printed on the bolla by the supplier.';
        }
        field(11; "Description"; Text[200])
        {
            Caption = 'Description';
            DataClassification = CustomerContent;
            ToolTip = 'Item description extracted from the bolla.';
        }
        field(12; Quantity; Decimal)
        {
            Caption = 'Quantity';
            DataClassification = CustomerContent;
            DecimalPlaces = 0 : 5;
        }
        field(13; "Unit of Measure"; Code[10])
        {
            Caption = 'Unit of Measure';
            DataClassification = CustomerContent;
        }

        // --- Matched to BC ---
        field(20; "Item No."; Code[20])
        {
            Caption = 'BC Item No.';
            DataClassification = CustomerContent;
            TableRelation = Item;
            ToolTip = 'BC Item resolved from supplier item number or description.';
        }
        field(21; "PO Line No."; Integer)
        {
            Caption = 'PO Line No.';
            DataClassification = CustomerContent;
            ToolTip = 'The matched Purchase Order line number.';
        }
        field(22; "Qty. on PO"; Decimal)
        {
            Caption = 'Qty. on PO';
            DataClassification = CustomerContent;
            Editable = false;
            ToolTip = 'Quantity on the matched PO line — for discrepancy detection.';
        }

        // --- Matching status per line ---
        field(30; "Line Matched"; Boolean)
        {
            Caption = 'Line Matched';
            DataClassification = SystemMetadata;
            Editable = false;
        }
        field(31; "Match Warning"; Text[250])
        {
            Caption = 'Match Warning';
            DataClassification = SystemMetadata;
            Editable = false;
            ToolTip = 'Warning if quantity differs from PO or item could not be matched.';
        }

    }

    keys
    {
        key(PK; "DDT Entry No.", "Line No.") { Clustered = true; }
        key(ItemKey; "Item No.") { }
    }

    procedure HasWarning(): Boolean
    begin
        exit((Rec."Match Warning" <> '') or (not Rec."Line Matched"));
    end;
}